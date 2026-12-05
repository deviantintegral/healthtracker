// The --barcodes mode: regenerates one of HealthCore's bundled barcode
// files. From Packages/HealthCore:
//
//     swift run -c release ReferenceFoodsGenerator --barcodes [--region CA|US] [--cache DIR] [--output FILE]
//         [--parquet FILE]   (CA)
//         [--zip FILE]       (US)
//
// CA (the default) regenerates Barcodes-CA.jsonl from the pinned Open Food
// Facts dump. It downloads the pinned food.parquet (about 8 GB) into the
// cache with `curl`, or uses --parquet, and refuses it unless its SHA-256
// matches the pin. Scripts/extract-openfoodfacts.py then extracts the
// Canadian rows with DuckDB, run through `uv` (generator-time only; needs uv
// on the PATH), and OpenFoodFactsMapper applies the rules.
//
// US regenerates Barcodes-US.bin from USDA FoodData Central's pinned Branded
// Foods CSV zip (about 450 MB), downloaded the same way or given with --zip.
// Its CSV files (3 GB unzipped) are streamed out of the zip with `unzip -p`,
// and FDCBrandedMapper applies the rules.
//
// Not part of the app build or CI.

import Foundation
import HealthCore
import ReferenceFoodSources

enum BarcodeGenerator {
    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    static func main(arguments: [String]) throws {
        func argument(_ name: String) -> String? {
            guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
            return arguments[index + 1]
        }
        let packageDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let resources = packageDirectory.appendingPathComponent("Sources/HealthCoreReferenceData/Resources")
        let cache = URL(fileURLWithPath: argument("--cache") ?? NSTemporaryDirectory()).appendingPathComponent("ReferenceFoodsGenerator", isDirectory: true)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
        let output = argument("--output").map { URL(fileURLWithPath: $0) }

        switch argument("--region") ?? "CA" {
        case "CA":
            try canada(
                parquet: argument("--parquet").map { URL(fileURLWithPath: $0) }, cache: cache, packageDirectory: packageDirectory,
                output: output ?? resources.appendingPathComponent("Barcodes-CA.jsonl")
            )
        case "US":
            try unitedStates(
                zip: argument("--zip").map { URL(fileURLWithPath: $0) }, cache: cache,
                output: output ?? resources.appendingPathComponent("Barcodes-US.bin")
            )
        case let region:
            throw Failure(description: "No barcode file for region \(region): use CA or US.")
        }
    }

    static func canada(parquet: URL?, cache: URL, packageDirectory: URL, output: URL) throws {
        let pinned = PinnedSources.openFoodFactsCanada
        let parquet = try parquet ?? download(pinned, to: cache.appendingPathComponent("openfoodfacts-food-\(pinned.version).parquet"))
        try verify(parquet, against: pinned)

        let rows = cache.appendingPathComponent("openfoodfacts-canada-\(pinned.version).jsonl")
        let script = packageDirectory.appendingPathComponent("Scripts/extract-openfoodfacts.py")
        try run("uv", ["run", "-q", "--no-project", "--with", "duckdb==1.4.2", "python", "-I", script.path, parquet.path, rows.path])

        let decoded = try OpenFoodFactsMapper.decode(Data(contentsOf: rows))
        let products = try OpenFoodFactsMapper.products(from: decoded)
        let data = try BarcodeFileWriter.write(region: "CA", source: PinnedSources.openFoodFacts, products: products)
        try data.write(to: output)

        // Counts for reviewing the subset.
        let scans = { (rows: [OpenFoodFactsMapper.Row]) in rows.reduce(0) { $0 + ($1.uniqueScansN ?? 0) } }
        let kept = Set(products.map(\.gtin))
        let keptRows = decoded.filter { row in
            OpenFoodFactsMapper.isEligible(row) && OpenFoodFactsMapper.gtin(of: row).map(kept.contains) == true
        }
        print("Read \(decoded.count) Canadian rows; \(decoded.filter(OpenFoodFactsMapper.isEligible).count) eligible.")
        print("Wrote \(products.count) products, \(data.count) bytes, to \(output.path)")
        print("Their rows have \(scans(keptRows)) of the \(scans(decoded)) unique scans of Canadian rows.")
        printShape(of: products)
    }

    static func unitedStates(zip: URL?, cache: URL, output: URL) throws {
        let pinned = PinnedSources.fdcBrandedFile
        let zip = try zip ?? download(pinned, to: cache.appendingPathComponent(URL(string: pinned.url)!.lastPathComponent))
        try verify(zip, against: pinned)

        let (products, counts) = try FDCBrandedMapper.products { name in try unzipped(name, from: zip) }
        let data = try BarcodeFileWriter.writeBlocks(region: "US", source: PinnedSources.fdcBranded, products: products)
        try data.write(to: output)

        // Read it back as the app does.
        let catalogue = try BarcodeCatalogue(data: data)
        guard try catalogue.allProducts() == products else { throw Failure(description: "\(output.path) doesn't read back as written") }

        print("Read \(counts.rows) Branded Foods rows; \(counts.rowsWithGTIN) with a valid barcode, \(counts.gtins) distinct GTINs.")
        print("Left out \(counts.withoutName) without a name and \(counts.withoutEnergy) without energy.")
        print("Wrote \(products.count) products in \(catalogue.header.blocks ?? 0) blocks, \(data.count) bytes, to \(output.path)")
        printShape(of: products)
    }

    static func printShape(of products: [BarcodeProduct]) {
        print("Per 100 ml: \(products.filter { $0.labelBasis == .per100Milliliters }.count); with a serving: \(products.filter { $0.serving != nil }.count); with a package: \(products.filter { $0.package != nil }.count)")
    }

    /// A member of `zip` inside a folder (FDC packs its CSVs in one),
    /// matched by file name and streamed through `unzip -p`. The last chunk
    /// is followed by a check that `unzip` succeeded.
    static func unzipped(_ name: String, from zip: URL) throws -> CSVStream.Chunks {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["unzip", "-p", zip.path, "*/\(name)"]
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let handle = pipe.fileHandleForReading
        var finished = false
        return {
            guard !finished else { return nil }
            if let chunk = try handle.read(upToCount: 1 << 22), !chunk.isEmpty { return chunk }
            finished = true
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { throw Failure(description: "unzip -p \(zip.path) \(name) failed") }
            return nil
        }
    }

    /// Refuses a file whose SHA-256 isn't the pinned one.
    static func verify(_ file: URL, against pinned: BarcodeSourceInfo.File) throws {
        let hash = try sha256(of: file)
        guard hash == pinned.sha256 else {
            throw Failure(description: "\(file.path): SHA-256 \(hash) doesn't match the pinned \(pinned.sha256). Delete it to download again, or review the update and change the pin.")
        }
    }

    /// The pinned file, downloaded once with `curl` (it's too big to hold in
    /// memory).
    static func download(_ pinned: BarcodeSourceInfo.File, to file: URL) throws -> URL {
        if !FileManager.default.fileExists(atPath: file.path) {
            print("Downloading \(pinned.url)")
            let partial = file.appendingPathExtension("partial")
            try run("curl", ["--fail", "--location", "--silent", "--show-error", "--output", partial.path, pinned.url])
            try FileManager.default.moveItem(at: partial, to: file)
        }
        return file
    }

    /// SHA-256 with the system tool: `sha256sum` on Linux, `shasum` on macOS.
    static func sha256(of file: URL) throws -> String {
        let text = try (try? run("sha256sum", [file.path])) ?? run("shasum", ["-a", "256", file.path])
        return String(text.prefix { !$0.isWhitespace })
    }

    @discardableResult
    static func run(_ executable: String, _ arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [executable] + arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw Failure(description: "\(executable) \(arguments.joined(separator: " ")) failed") }
        return String(decoding: data, as: UTF8.self)
    }
}
