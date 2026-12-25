#if canImport(HealthKit)
import Foundation
import HealthCore
import HealthKit
import Testing
@testable import HealthSync

/// The mapping between the app's catalogue and HealthKit. Real HealthKit
/// reads and writes need an authorized device and are checked by hand (see
/// the on-device checklist in docs/health-sync.md).
struct HealthKitGatewayMappingTests {
    @Test func everyCatalogueIdentifierIsAHealthKitType() throws {
        for type in HealthDataType.shareTypes {
            let quantityType = try HealthKitGateway.quantityType(type)
            #expect(quantityType.identifier == type.identifier)
        }
        for type in HealthDataType.readTypes {
            let objectType = try HealthKitGateway.objectType(type)
            #expect(objectType.identifier == type.identifier)
            #expect((objectType is HKCharacteristicType) == type.isCharacteristic, "\(type)")
        }
    }

    @Test func profileValuesMapToTheProfile() {
        #expect(HealthKitGateway.bodySex(.female) == .female)
        #expect(HealthKitGateway.bodySex(.male) == .male)
        #expect(HealthKitGateway.bodySex(.other) == .notSet)
        #expect(HealthKitGateway.bodySex(.notSet) == .notSet)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let expected = calendar.date(from: DateComponents(year: 1985, month: 6, day: 15))
        #expect(HealthKitGateway.birthDate(from: DateComponents(year: 1985, month: 6, day: 15)) == expected)
        #expect(HealthKitGateway.birthDate(from: DateComponents(year: 1985, month: 6)) == nil)
    }

    @Test func nutrientUnitsMatchTheirHealthKitTypes() throws {
        for nutrient in Nutrient.allCases {
            guard let identifier = nutrient.healthKitIdentifier else { continue }
            let quantityType = try HealthKitGateway.quantityType(.dietary(identifier))
            #expect(quantityType.is(compatibleWith: HealthKitGateway.unit(for: nutrient.unit)), "\(nutrient)")
        }
    }

    @Test func unknownIdentifiersAreRejected() {
        #expect(throws: HealthGatewayError.unknownType("NotAHealthKitType")) {
            try HealthKitGateway.quantityType(.dietary("NotAHealthKitType"))
        }
    }

    @Test func savesCarrySyncIdentifierAndVersion() {
        let metadata = HealthKitGateway.syncMetadata(identifier: "ca.furrypaws.healthtracker.weight.x", version: 3)
        #expect(metadata[HKMetadataKeySyncIdentifier] as? String == "ca.furrypaws.healthtracker.weight.x")
        #expect((metadata[HKMetadataKeySyncVersion] as? NSNumber)?.intValue == 3)
    }

    @Test func badAnchorsAreRejected() {
        #expect(throws: HealthGatewayError.invalidAnchor) {
            try HealthKitGateway.unarchiveAnchor(Data("nonsense".utf8))
        }
    }
}
#endif
