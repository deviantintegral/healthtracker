import Foundation
import HealthCore

// The bundled reference food and barcode files, and the only code that
// reads them. They live in their own product so that only the iOS and macOS
// app (and HealthStore) carry them; the watch links plain HealthCore.

extension ReferenceCatalogue {
    /// The catalogue shipped in this package's resources, decoded on first
    /// use. `nil` only if the resource is missing or corrupt.
    public static let bundled: ReferenceCatalogue? = loadBundled()

    /// Reads and decodes the bundled catalogue. `bundled` keeps the
    /// result; tests call this to time a fresh load.
    static func loadBundled() -> ReferenceCatalogue? {
        guard let url = Bundle.module.url(forResource: "ReferenceFoods", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? ReferenceCatalogue(data: data)
    }
}

extension BarcodeCatalogue {
    /// Every bundled barcode file, loaded on first use. A missing or
    /// corrupt file is left out.
    public static let bundled: [BarcodeCatalogue] = bundledResources.compactMap { name, pathExtension in
        guard let url = Bundle.module.url(forResource: name, withExtension: pathExtension),
              let data = try? Data(contentsOf: url, options: .alwaysMapped)
        else { return nil }
        return try? BarcodeCatalogue(data: data)
    }

    /// The bundled files' resource names and extensions.
    static let bundledResources = [("Barcodes-CA", "jsonl"), ("Barcodes-US", "bin")]
}
