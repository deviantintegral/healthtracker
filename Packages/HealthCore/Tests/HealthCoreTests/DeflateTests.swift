import Foundation
import Testing
@testable import HealthCore

@Suite("DEFLATE")
struct DeflateTests {
    private func bytes(hex: String) -> [UInt8] {
        var result: [UInt8] = []
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            result.append(UInt8(hex[index..<next], radix: 16)!)
            index = next
        }
        return result
    }

    /// Streams made by zlib (Python's `zlib.compressobj(level, DEFLATED,
    /// -15)`), so the decoder reads a standard encoder's output: stored,
    /// fixed-code and dynamic-code blocks.
    @Test func itReadsZlibsBlocks() throws {
        let line = #"{"c":"00016000163621","n":"Fruity Cheerios Cereal","b":"Cheerios","u":"g"}"# + "\n"
        let expected = Array(String(repeating: line, count: 3).utf8)
        let fixed = bytes(hex: "ab564a56b25232303030340313c66646864a3a4a794041b7a2d2cc924a05e78cd4d4a2ccfc6205e7d4a2d4c41ca064125012260ae49602b9e94ab55cd583d22800")
        #expect(try Deflate.decompress(fixed) == expected)
        let stored = [0x01, 0xE1, 0x00, 0x1E, 0xFF] + expected
        #expect(try Deflate.decompress(stored) == expected)

        let numbers = Array((0..<300).map { "\($0):\($0 * $0 % 97)\n" }.joined().utf8)
        let dynamic = bytes(hex: Self.zlibDynamic)
        #expect(dynamic[0] >> 1 & 3 == 2)
        #expect(try Deflate.decompress(dynamic) == numbers)
    }

    @Test(arguments: [0, 1, 2, 3, 100, 70_000, 300_000])
    func compressedDataRoundTrips(size: Int) throws {
        // Text-like data with repeats and noise from a fixed generator.
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        var input: [UInt8] = []
        let words = ["energy", "totalFat", "protein", "\"c\":\"000", "Cheerios", "1 cup (30 g)"].map { Array($0.utf8) }
        while input.count < size {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            if state >> 60 < 10 {
                input += words[Int(state >> 32) % words.count]
            } else {
                input.append(UInt8(truncatingIfNeeded: state >> 40))
            }
        }
        input = Array(input.prefix(size))
        let compressed = Deflate.compress(input)
        #expect(try Deflate.decompress(compressed) == input)
        #expect(Deflate.compress(input) == compressed, "not deterministic")
    }

    @Test func longRunsCompressToLittle() throws {
        let input = [UInt8](repeating: 0x41, count: 100_000) + Array("end".utf8)
        let compressed = Deflate.compress(input)
        #expect(compressed.count < 1_000)
        #expect(try Deflate.decompress(compressed) == input)
    }

    @Test func truncatedOrInvalidDataThrows() {
        let compressed = Deflate.compress(Array(String(repeating: "Fruity Cheerios ", count: 50).utf8))
        #expect(throws: Deflate.DataError.self) { try Deflate.decompress(Array(compressed.prefix(compressed.count / 2))) }
        #expect(throws: Deflate.DataError.self) { try Deflate.decompress([0x07]) }
        #expect(throws: Deflate.DataError.self) { try Deflate.decompress([]) }
    }

    static let zlibDynamic = """
    25d5c981c4300800c1bfa231e826ffc0a65bf3f1da1aa303caec575f8b8a96355aafdb46c56ab372b6557db55de3b6536bb45b275a7cd55b44e56841c46ed16b678b515c6675de58b5b8df75678b539dd76fedafe557912da3666f997557cb5e63b41c75597dd6607cd56564d7e4fd53a7e5ad355bff2a77eb51e7b49e35d968afccd6479ddbfaac15adb35bdedc15dc13ba5a2776b5f1d5386d44f56c232bb8efc530abf636669dd9c6aacdb9776dee4f6dc6afd7f93932c35f67fae6ec46cdc104733ad75cce3bb76bcce37af3baf6fadcc70af7b4d2fdadee5ed770df6b7a86b53ccfda9e6d1dcfb9886dfbf3f43bccc44eb3b2bb19dac36ced69e6f6328b7b9bd17dcceebe66fa7c66fd84153869350e896a6758a333add759d6ee6cca788e153df715f7b3ce372cf94dab7fbb102e796a97c8761748ee46cb3dde5dc6e26341aee1abf1bdb8f8ba93c4379c31bee9f4f1adbf1ed78def3c3fdf7d8020a52051717dbb0e548908562a1296ea96278d78c70e6c4d07af0909740d4986a98a7c790b805d0787190d881daecb4c47beb487c81cbc162474c6cc4263e7fdd52da04611036be1d3b4bc81b6e59f57f8c05b37ee4a2210c74f88834a8ce7263007a240ddf669ca2b74e79ffd1f3cff57ee0bc09ee1e063aef9dc06fa5c067e2e0a40b7804037341ffcc0a09b05a15b47a10781a1c75aefcb092112ae44120045d3a145aeefc30b309a36349a443c9a52409ae0fdbedc80a4c9c7a4a500a58541a565daff4f1f97af0fdc575064f2804c4b7dfe9d439b4c894ea2d0291078cae5bcb613089512448585519981949faefd2a44ca75d8c350eafd7ae3fbbd73fe012f3cb1ca640956a64eb0b250829565f3730f89d5746cb9bdc42a9b4db1727dc748ac2e9b5878c4142b61b640fa558c7f839bafc381d51607567b1c586d72f1529a60b5cdd90b89032b8d0eab1422f39525b5eae0b264295666162b3bcf57dc042ba54eb0864f298304ebf2cf239260054c82357cdae54f4758d91fb3c42ae812acdba714648ad53fe33f38ffafac7fc07ee16065aef1c027565d06ab2e0a56b700563734df67936075b36075eb60f52060f558f37d7c2956c2c54a026c9a048895ebfb8013aba60dabef5fc57e2905ab095eaf0da4cd93dfc06a29c06a61c06a99f66b2609564b2856c2c1eac379a5deaf21a5569912ac446155205895cb794d2dc12a257b293382357c22b35ced8b2955ae81cb44aaf7fd8ddb4e53a904dc7f38569d0cac4e7d5f3bfe01
    """
}
