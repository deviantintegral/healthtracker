import Testing
import HealthCore

struct BuildVersionTests {
    @Test func appendsAShortHash() {
        #expect(BuildVersion.display(marketingVersion: "0.1.0", build: nil, commit: "a1b2c3d") == "0.1.0 (a1b2c3d)")
    }

    @Test func appendsADirtyHash() {
        #expect(BuildVersion.display(marketingVersion: "0.1.0", build: nil, commit: "a1b2c3d-dirty") == "0.1.0 (a1b2c3d-dirty)")
    }

    @Test func commitWinsOverTheBuildNumber() {
        #expect(BuildVersion.display(marketingVersion: "0.1.0", build: "1", commit: "a1b2c3d") == "0.1.0 (a1b2c3d)")
    }

    @Test(arguments: [nil, "", "not-a-hash"])
    func appendsTheBuildNumberWithoutACommit(commit: String?) {
        #expect(BuildVersion.display(marketingVersion: "0.1.0", build: "202612221930", commit: commit) == "0.1.0 (202612221930)")
    }

    @Test func emptyBuildGivesTheVersionAlone() {
        #expect(BuildVersion.display(marketingVersion: "0.1.0", build: "", commit: nil) == "0.1.0")
    }

    @Test func missingOrEmptyGivesTheVersionAlone() {
        #expect(BuildVersion.display(marketingVersion: "0.1.0", build: nil, commit: nil) == "0.1.0")
        #expect(BuildVersion.display(marketingVersion: "0.1.0", build: nil, commit: "") == "0.1.0")
    }

    @Test(arguments: [
        "abc", "A1B2C3D", "a1b2c3", "a1b2c3d4", "a1b2c3d-dirtyx", "a1b2c3d-DIRTY", "a1b2c3d-",
        "g1b2c3d", " a1b2c3d", "a1b2c3d\n", " ",
        "0123456789abcdef0123456789abcdef01234567",
    ])
    func malformedGivesTheVersionAlone(commit: String) {
        #expect(BuildVersion.display(marketingVersion: "0.1.0", build: nil, commit: commit) == "0.1.0")
    }
}
