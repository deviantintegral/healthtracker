import Foundation

/// Rules for the barcode a scan of photos keeps.
public enum ScanBarcodes {
    /// The barcode to keep from a skipped scan's photos: the front's when
    /// both photos show one, else whichever exists, else `nil`. In-store
    /// codes (price and weight labels, coupons) are never kept, so one on
    /// the front doesn't hide the product's barcode on the panel.
    public static func choose(front: GTIN?, panel: GTIN?) -> GTIN? {
        [front, panel].lazy.compactMap { $0 }.first { !$0.isRestrictedCirculation }
    }
}
