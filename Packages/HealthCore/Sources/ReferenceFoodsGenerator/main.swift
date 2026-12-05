// Regenerates HealthCore's bundled ReferenceFoods.json from the pinned
// source files. Run by hand when a source updates, from Packages/HealthCore:
//
//     swift run ReferenceFoodsGenerator [--cache DIR] [--output FILE]
//
// It downloads each pinned file (or reuses it from --cache), refuses any
// whose SHA-256 doesn't match, unzips it with the system `unzip`, maps it
// with ReferenceFoodSources and writes the catalogue. Not part of the app
// build or CI; the app never downloads anything.

import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import HealthCore
import ReferenceFoodSources

struct GeneratorError: Error, CustomStringConvertible {
    let description: String
}

func argument(_ name: String) -> String? {
    let arguments = CommandLine.arguments
    guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
    return arguments[index + 1]
}

let packageDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
let output = argument("--output").map { URL(fileURLWithPath: $0) }
    ?? packageDirectory.appendingPathComponent("Sources/HealthCore/Resources/ReferenceFoods.json")
let cache = URL(fileURLWithPath: argument("--cache") ?? NSTemporaryDirectory()).appendingPathComponent("ReferenceFoodsGenerator", isDirectory: true)
try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)

@discardableResult
func run(_ executable: String, _ arguments: [String]) throws -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = [executable] + arguments
    let pipe = Pipe()
    process.standardOutput = pipe
    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw GeneratorError(description: "\(executable) \(arguments.joined(separator: " ")) failed") }
    return String(decoding: data, as: UTF8.self)
}

/// SHA-256 with the system tool: `sha256sum` on Linux, `shasum` on macOS.
func sha256(of file: URL) throws -> String {
    let text = try (try? run("sha256sum", [file.path])) ?? run("shasum", ["-a", "256", file.path])
    return String(text.prefix { !$0.isWhitespace })
}

/// The pinned file, downloaded once into the cache and checked.
func fetch(_ pinned: ReferenceSourceInfo.File) async throws -> URL {
    let file = cache.appendingPathComponent(URL(string: pinned.url)!.lastPathComponent)
    if !FileManager.default.fileExists(atPath: file.path) {
        print("Downloading \(pinned.url)")
        let (data, response) = try await URLSession.shared.data(from: URL(string: pinned.url)!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw GeneratorError(description: "Download failed: \(pinned.url)") }
        try data.write(to: file)
    }
    let hash = try sha256(of: file)
    guard hash == pinned.sha256 else {
        throw GeneratorError(description: "\(file.lastPathComponent): SHA-256 \(hash) doesn't match the pinned \(pinned.sha256). Delete it to download again, or review the update and change the pin.")
    }
    return file
}

/// Unzips into a fresh directory next to the archive.
func unzip(_ archive: URL) throws -> URL {
    let directory = cache.appendingPathComponent(archive.deletingPathExtension().lastPathComponent + "-unzipped", isDirectory: true)
    try? FileManager.default.removeItem(at: directory)
    try run("unzip", ["-q", "-o", archive.path, "-d", directory.path])
    return directory
}

/// The first file in `directory` (searched recursively) with the extension.
func firstFile(in directory: URL, withExtension pathExtension: String) throws -> URL {
    let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: nil)
    while let url = enumerator?.nextObject() as? URL {
        if url.pathExtension == pathExtension { return url }
    }
    throw GeneratorError(description: "No .\(pathExtension) file in \(directory.path)")
}

var foods: [ReferenceFood] = []
/// Rows in each dataset's source file, to report the rows that couldn't
/// be mapped (no energy value, no name or a duplicate code).
var sourceRows: [ReferenceDataset: Int] = [:]

for pinned in [PinnedSources.fdcFoundation, PinnedSources.fdcSRLegacy] {
    let json = try await firstFile(in: unzip(fetch(pinned)), withExtension: "json")
    let rows = try FDCMapper.decode(Data(contentsOf: json))
    sourceRows[pinned.dataset] = rows.count
    for food in rows {
        if let mapped = try FDCMapper.map(food, dataset: pinned.dataset) { foods.append(mapped) }
    }
}

let cnfTables = try await CNFMapper.Tables(directory: unzip(fetch(PinnedSources.cnf)))
sourceRows[.cnf] = cnfTables.foodName.rows.count
foods += try CNFMapper.map(cnfTables)

let workbook = try await Workbook(directory: unzip(fetch(PinnedSources.cofid)))
let proximates = try workbook.rows(ofSheet: CoFIDMapper.proximatesSheet)
sourceRows[.cofid] = CoFIDMapper.foodRows(in: proximates)
foods += try CoFIDMapper.map(
    proximates: proximates,
    inorganics: workbook.rows(ofSheet: CoFIDMapper.inorganicsSheet),
    vitamins: workbook.rows(ofSheet: CoFIDMapper.vitaminsSheet)
)

let data = try CatalogueWriter.write(ReferenceCatalogueFile(sources: PinnedSources.sources, foods: foods))
try data.write(to: output)

// Counts for reviewing the catalogue.
print("Wrote \(foods.count) foods, \(data.count) bytes, to \(output.path)")
for dataset in ReferenceDataset.allCases {
    let inDataset = foods.filter { $0.dataset == dataset }
    let rows = sourceRows[dataset] ?? 0
    print("\n\(dataset.tag): \(inDataset.count) of \(rows) rows (\(rows - inDataset.count) skipped: no energy, no name or a duplicate code)")
    for (group, count) in Dictionary(grouping: inDataset, by: \.group).mapValues(\.count).sorted(by: { $0.key < $1.key }) {
        print("  \(group): \(count)")
    }
}
