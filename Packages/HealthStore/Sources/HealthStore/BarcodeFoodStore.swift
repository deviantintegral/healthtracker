import Foundation
import HealthCore
import HealthCoreReferenceData
import os
import SwiftData

private let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "Barcodes")

/// Finds foods by barcode, and creates them from the bundled barcode files.
/// This is the only way a Food is made from bundled barcode data.
@MainActor
public enum BarcodeFoodStore {
    /// What a scanned barcode found.
    public enum Match {
        /// One of the user's foods already has the barcode.
        case existing(Food)
        /// A bundled file has the product; a new food was made from it.
        case created(Food, BarcodeProduct, source: BarcodeSourceInfo)
    }

    /// The user's food for a scanned barcode: their own food with it, else a
    /// new food made from the bundled files (the region's own file first),
    /// else `nil`, a miss.
    ///
    /// The user's own food wins over bundled data, so their edits stick. If
    /// sync has made several foods with the barcode, the oldest is returned,
    /// so every device picks the same one, untouched. A new food has the
    /// given `name` and `brand` (trimmed), or the product's re-cased by
    /// `ProductNameCasing` when `name` is `nil` or blank and `brand` is
    /// `nil`; a blank `brand` means none. It has the product's values per
    /// 100 g or 100 ml, its serving and package as serving sizes, the
    /// barcode, and `thumbnailData`, the front photo the user added, if any.
    /// After that it is an ordinary food.
    ///
    /// It doesn't save. Wrap it and what follows (logging an entry, queueing
    /// the label scan) in one `ModelContext.edit(undoManager:_:)`, so one
    /// Undo removes both.
    public static func food(
        for gtin: GTIN,
        region: String?,
        name: String? = nil,
        brand: String? = nil,
        thumbnailData: Data? = nil,
        in context: ModelContext,
        catalogues: [BarcodeCatalogue] = BarcodeCatalogue.bundled
    ) -> Match? {
        if let existing = existingFood(for: gtin, in: context) {
            return .existing(existing)
        }
        guard let (product, catalogue) = BarcodeCatalogue.product(for: gtin, region: region, in: catalogues) else { return nil }
        let food = makeFood(from: product, name: name, brand: brand)
        food.thumbnailData = thumbnailData
        context.insert(food)
        return .created(food, product, source: catalogue.source)
    }

    /// The user's oldest food with this barcode, if any.
    public static func existingFood(for gtin: GTIN, in context: ModelContext) -> Food? {
        let code: String? = gtin.digits
        let descriptor = FetchDescriptor<Food>(
            predicate: #Predicate { $0.barcode == code },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        do {
            return try context.fetch(descriptor).first { !$0.isDeleted }
        } catch {
            logger.error("Couldn’t look up a food by barcode: \(error, privacy: .public)")
            return nil
        }
    }

    /// Gives `food` a scanned barcode, unless it already has one or another
    /// food has this one (which then keeps it, so scanning the product
    /// finds one food). For a food saved or chosen from a label scan's
    /// review. It doesn't save.
    ///
    /// - Returns: whether the food has the barcode afterwards.
    @discardableResult
    public static func keep(_ gtin: GTIN, on food: Food, in context: ModelContext) -> Bool {
        if let barcode = food.barcode { return barcode == gtin.digits }
        if let other = existingFood(for: gtin, in: context), other.persistentModelID != food.persistentModelID {
            return false
        }
        food.barcode = gtin.digits
        return true
    }

    /// Use Existing on Product Found: `food` takes the barcode as `keep`
    /// allows, and the front photo the user added when it has no photo of
    /// its own. Its name and values never change. It doesn't save.
    public static func useExisting(_ food: Food, for gtin: GTIN, thumbnailData: Data?, in context: ModelContext) {
        keep(gtin, on: food, in: context)
        if food.thumbnailData == nil, let thumbnailData {
            food.thumbnailData = thumbnailData
        }
    }

    /// The bundled product for a barcode, without touching the user's foods.
    /// With a saved food's `name`, the product it most likely came from
    /// (`BarcodeCatalogue.origin`), for crediting the file that lists it. The
    /// food's values may still be the user's own.
    public static func bundledProduct(
        for gtin: GTIN,
        named name: String? = nil,
        region: String?,
        catalogues: [BarcodeCatalogue] = BarcodeCatalogue.bundled
    ) -> (product: BarcodeProduct, source: BarcodeSourceInfo)? {
        let match = if let name {
            BarcodeCatalogue.origin(of: gtin, named: name, region: region, in: catalogues)
        } else {
            BarcodeCatalogue.product(for: gtin, region: region, in: catalogues)
        }
        return match.map { ($0.product, $0.catalogue.source) }
    }

    static func makeFood(from product: BarcodeProduct, name: String? = nil, brand: String? = nil) -> Food {
        let givenName = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let givenBrand = brand?.trimmingCharacters(in: .whitespacesAndNewlines)
        let food = Food(
            name: givenName.isEmpty ? ProductNameCasing.display(product.name) : givenName,
            brand: brand == nil ? product.brand.map(ProductNameCasing.display) : (givenBrand?.isEmpty == true ? nil : givenBrand),
            labelBasis: product.labelBasis,
            servingSizes: product.servingSizes,
            nutrients: product.nutrients
        )
        food.barcode = product.gtin.digits
        return food
    }
}
