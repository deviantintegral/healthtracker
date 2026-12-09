import Foundation

extension BodyProfile {
    private static let centimetresPerInch = 2.54
    private static let inchesPerFoot = 12

    /// A height in feet and inches as centimetres. The inputs may be
    /// fractional.
    public static func centimetres(feet: Double, inches: Double) -> Double {
        (feet * Double(inchesPerFoot) + inches) * centimetresPerInch
    }

    /// A height in centimetres as whole feet and whole inches (rounded to the
    /// nearest inch, carrying 12 inches into the next foot).
    public static func feetAndInches(centimetres: Double) -> (feet: Int, inches: Int) {
        let totalInches = Int((centimetres / centimetresPerInch).rounded())
        return (totalInches / inchesPerFoot, totalInches % inchesPerFoot)
    }

    /// This profile with each empty field (no birth date, sex not set, no
    /// height) taken from `other`. A field that already has a value is never
    /// replaced.
    public func filling(from other: BodyProfile) -> BodyProfile {
        BodyProfile(
            birthDate: birthDate ?? other.birthDate,
            sex: sex == .notSet ? other.sex : sex,
            heightCentimetres: heightCentimetres ?? other.heightCentimetres
        )
    }
}
