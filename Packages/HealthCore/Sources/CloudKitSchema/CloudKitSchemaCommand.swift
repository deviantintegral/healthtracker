import Foundation

/// CloudKitSchemaTool's commands, here so they are tested.
///
/// CI treats 3 and 4 from `compare` as answers about Production and every other
/// non-zero status as "can't check", so nothing else may return them.
public enum CloudKitSchemaCommand {
    public struct Result: Equatable, Sendable {
        public var status: Int32
        /// For standard output.
        public var output: String
        /// For standard error.
        public var errorOutput: String

        init(status: Int32, output: String = "", errorOutput: String = "") {
            self.status = status
            self.output = output
            self.errorOutput = errorOutput
        }
    }

    private static let usage = """
        usage: CloudKitSchemaTool check FILE
               CloudKitSchemaTool compare FILE EXPORT [--report PATH]

        """

    private struct Failure: Error {
        var message: String
    }

    /// Runs the command in `arguments`, which don't include the program's name.
    public static func run(_ arguments: [String]) -> Result {
        do {
            switch arguments.first {
            case "check" where arguments.count == 2:
                return try check(arguments[1])
            case "compare" where arguments.count == 3:
                return try compare(arguments[1], arguments[2], report: nil)
            case "compare" where arguments.count == 5 && arguments[3] == "--report":
                return try compare(arguments[1], arguments[2], report: arguments[4])
            default:
                return Result(status: 2, errorOutput: usage)
            }
        } catch let failure as Failure {
            return Result(status: 2, errorOutput: failure.message + "\n")
        } catch {
            return Result(status: 2, errorOutput: "\(error.localizedDescription)\n")
        }
    }

    private static func check(_ path: String) throws -> Result {
        let fields = try read(path).unencryptedFields()
        if fields.isEmpty { return Result(status: 0, output: "Every field is encrypted or allowed.\n") }
        return Result(status: 1, output: fields.map { "\($0)\n" }.joined())
    }

    private static func compare(_ expected: String, _ export: String, report: String?) throws -> Result {
        let comparison = try CloudKitSchemaComparison(expected: read(expected), export: read(export))
        let status = comparison.exitStatus
        if status != 0, let report {
            try comparison.markdown.write(toFile: report, atomically: true, encoding: .utf8)
        }
        return Result(status: status, output: comparison.text)
    }

    private static func read(_ path: String) throws -> CloudKitSchemaFile {
        do {
            return try CloudKitSchemaFile(parsing: String(contentsOfFile: path, encoding: .utf8))
        } catch let error as CloudKitSchemaParseError {
            throw Failure(message: "\(path): \(error)")
        } catch {
            throw Failure(message: "\(path): \(error.localizedDescription)")
        }
    }
}
