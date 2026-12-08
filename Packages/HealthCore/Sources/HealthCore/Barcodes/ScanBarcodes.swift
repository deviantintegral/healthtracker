import Foundation

/// Rules for the barcode a scan of photos keeps.
public enum ScanBarcodes {
    /// The barcode to keep from a skipped scan's photos: the front's when
    /// both photos show one, else whichever exists, else `nil`.
    public static func choose(front: GTIN?, panel: GTIN?) -> GTIN? {
        front ?? panel
    }
}
