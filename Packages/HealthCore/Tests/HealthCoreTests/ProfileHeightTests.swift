import Foundation
import Testing

import HealthCore

struct ProfileHeightTests {
    @Test func feetAndInchesConvertToCentimetres() {
        #expect(abs(BodyProfile.centimetres(feet: 5, inches: 10) - 177.8) < 0.001)
        #expect(abs(BodyProfile.centimetres(feet: 6, inches: 0) - 182.88) < 0.001)
    }

    @Test func centimetresSplitIntoWholeFeetAndInches() {
        let split = BodyProfile.feetAndInches(centimetres: 177.8)
        #expect(split.feet == 5)
        #expect(split.inches == 10)
    }

    @Test func inchesRoundUpIntoTheNextFoot() {
        // 182.0 cm is 71.65 in, which is 5 ft 12 in before carrying.
        let split = BodyProfile.feetAndInches(centimetres: 182.0)
        #expect(split.feet == 6)
        #expect(split.inches == 0)
    }

    @Test func fillingOnlyFillsEmptyFields() {
        let date = Date(timeIntervalSince1970: 0)
        let mine = BodyProfile(birthDate: date, sex: .notSet, heightCentimetres: nil)
        let health = BodyProfile(birthDate: Date(timeIntervalSince1970: 99), sex: .female, heightCentimetres: 170)
        let filled = mine.filling(from: health)
        #expect(filled.birthDate == date)
        #expect(filled.sex == .female)
        #expect(filled.heightCentimetres == 170)
        let typed = BodyProfile(birthDate: date, sex: .male, heightCentimetres: 180)
        #expect(typed.filling(from: health) == typed)
    }
}
