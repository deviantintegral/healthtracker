// Writes Packages/HealthStore/CloudKitSchema.ckdb from the newest schema's
// models. It needs a Mac, but no iCloud account. From the repository's root:
//
//   swift run --package-path Packages/HealthStore CloudKitSchemaGenerator
//
// With --print it writes the file to standard output between two marker lines
// instead, because run.sh copies files to a Mac VM but not back. From Linux:
//
//   (set -o pipefail
//    scripts/mac-vm/run.sh sh swift run --package-path Packages/HealthStore CloudKitSchemaGenerator --print |
//      sed -n '/^BEGIN CloudKitSchema.ckdb$/,/^END CloudKitSchema.ckdb$/{//!p;}' > /tmp/CloudKitSchema.ckdb) &&
//    mv /tmp/CloudKitSchema.ckdb Packages/HealthStore/CloudKitSchema.ckdb

import CloudKitSchemaRendering
import Foundation

func fail(_ message: String, status: Int32) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(status)
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.isEmpty || arguments == ["--print"] else {
    fail("usage: CloudKitSchemaGenerator [--print]", status: 2)
}

do {
    let text = try CloudKitSchemaRendering.render()
    if arguments.isEmpty {
        try text.write(to: CloudKitSchemaRendering.fileURL, atomically: true, encoding: .utf8)
        print("Wrote \(CloudKitSchemaRendering.fileURL.path(percentEncoded: false))")
    } else {
        print("BEGIN CloudKitSchema.ckdb\n\(text)END CloudKitSchema.ckdb")
    }
} catch {
    fail("CloudKitSchemaGenerator: \(error)", status: 1)
}
