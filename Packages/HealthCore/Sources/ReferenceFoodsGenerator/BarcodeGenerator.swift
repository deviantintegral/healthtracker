// The --barcodes mode: regenerates HealthCore's bundled Barcodes-CA.jsonl
// from the pinned Open Food Facts dump. From Packages/HealthCore:
//
//     swift run ReferenceFoodsGenerator --barcodes [--cache DIR] [--parquet FILE] [--output FILE]
//
// It downloads the pinned food.parquet (about 8 GB) into the cache with
// `curl`, or uses --parquet, and refuses it unless its SHA-256 matches the
// pin. Scripts/extract-openfoodfacts.py then extracts the Canadian rows with
// DuckDB, run through `uv` (generator-time only; needs uv on the PATH), and
// OpenFoodFactsMapper applies the rules. Not part of the app build or CI.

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
        let output = argument("--output").map { URL(fileURLWithPath: $0) }
            ?? packageDirectory.appendingPathComponent("Sources/HealthCore/Resources/Barcodes-CA.jsonl")
        let cache = URL(fileURLWithPath: argument("--cache") ?? NSTemporaryDirectory()).appendingPathComponent("ReferenceFoodsGenerator", isDirectory: true)
        try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)

        let pinned = PinnedSources.openFoodFactsCanada
        let parquet = try argument("--parquet").map { URL(fileURLWithPath: $0) }
            ?? download(pinned, to: cache.appendingPathComponent("openfoodfacts-food-\(pinned.version).parquet"))
        let hash = try sha256(of: parquet)
        guard hash == pinned.sha256 else {
            throw Failure(description: "\(parquet.path): SHA-256 \(hash) doesn't match the pinned \(pinned.sha256). Delete it to download again, or review the update and change the pin.")
        }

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
        print("Per 100 ml: \(products.filter { $0.labelBasis == .per100Milliliters }.count); with a serving: \(products.filter { $0.serving != nil }.count); with a package: \(products.filter { $0.package != nil }.count)")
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
