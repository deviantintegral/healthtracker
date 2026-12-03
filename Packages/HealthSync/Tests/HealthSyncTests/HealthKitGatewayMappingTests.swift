#if canImport(HealthKit)
import Foundation
import HealthCore
import HealthKit
import Testing
@testable import HealthSync

/// The mapping between the app's catalogue and HealthKit. Real HealthKit
/// reads and writes need an authorized device and are checked by hand (see
/// the README's on-device checklist).
struct HealthKitGatewayMappingTests {
    @Test func everyCatalogueIdentifierIsAHealthKitQuantityType() throws {
        for type in HealthDataType.shareTypes.union(HealthDataType.readTypes) {
            let quantityType = try HealthKitGateway.quantityType(type)
            #expect(quantityType.identifier == type.identifier)
        }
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
