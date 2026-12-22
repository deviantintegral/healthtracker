import HealthCore

extension ScanRecording {
    /// The report's table of OCR lines that some runs read and others
    /// didn't. Empty when every run read the same text.
    public var ocrDifferenceReport: [String] {
        let photos: [(String, KeyPath<Run, RecognizedPage>)] = [("front", \.front), ("panel", \.panel)]
        let parts: [(String, (RecognizedPage) -> [String])] = [
            ("text", { $0.transcript.split(whereSeparator: \.isNewline).map(String.init) }),
            ("large type", { $0.prominentLines }),
            ("table", { $0.tableRows.map { $0.joined(separator: " | ") } }),
        ]
        var table: [String] = []
        var reordered: [String] = []
        for (photo, page) in photos {
            for (part, read) in parts {
                let perRun = runs.map { read($0[keyPath: page]) }
                guard let first = perRun.first, perRun.contains(where: { $0 != first }) else { continue }
                var seen: Set<String> = []
                let differing = perRun.flatMap { $0 }.filter { line in
                    seen.insert(line).inserted && Set(perRun.map { run in run.filter { $0 == line }.count }).count > 1
                }
                if differing.isEmpty {
                    reordered.append("OCR \(photo), \(part): the same lines in a different order.")
                }
                table += differing.map { line in
                    let found = perRun.indices.filter { perRun[$0].contains(line) }.map { String($0 + 1) }
                    return "| \(photo) | \(part) | \(LabelScoring.cell(line)) | \(found.joined(separator: ", ")) |"
                }
            }
        }
        if !table.isEmpty {
            table = ["OCR lines that differ between runs:", "", "| Photo | Part | Line | Runs |", "| --- | --- | --- | --- |"] + table
        }
        return table + (table.isEmpty || reordered.isEmpty ? [] : [""]) + reordered
    }
}
