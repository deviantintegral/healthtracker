import Foundation

/// An error from an iCloud sync event as plain values. HealthCore can't import
/// CloudKit, so the app copies these from the `NSError`.
///
/// It can hold record names and other private text (`message` and
/// `printout` come straight from the system). It is never stored or copied:
/// `ICloudSyncFailure` keeps only what is safe.
public struct ICloudErrorFacts: Sendable {
    public var domain: String
    public var code: Int
    /// The server's message, or else the error's own description.
    public var message: String?
    public var requestID: String?
    public var container: String?
    /// A partial failure's errors, one per record or zone, without the IDs
    /// of the records they belong to.
    public var partialErrors: [ICloudErrorFacts]
    public var underlying: [ICloudErrorFacts]
    /// The whole error as the system prints it. Core Data often passes on a
    /// CloudKit error only as text inside another one's description, so the
    /// cause's codes are read from here when nothing else names it.
    public var printout: String?

    public init(
        domain: String, code: Int, message: String? = nil, requestID: String? = nil, container: String? = nil,
        partialErrors: [ICloudErrorFacts] = [], underlying: [ICloudErrorFacts] = [], printout: String? = nil
    ) {
        self.domain = domain
        self.code = code
        self.message = message
        self.requestID = requestID
        self.container = container
        self.partialErrors = partialErrors
        self.underlying = underlying
        self.printout = printout
    }
}

/// Why a sync event failed, with the technical errors behind it. Kept on the
/// device until a later event of the same kind succeeds.
public struct ICloudSyncFailure: Codable, Equatable, Sendable {
    /// What the failure means to a person.
    public enum Cause: String, Codable, Sendable, CaseIterable {
        /// No internet connection. iCloud retries by itself.
        case offline
        /// iCloud was busy, unreachable or interrupted, and retries by itself.
        case retrying
        /// No usable iCloud account. The account status says the rest.
        case account
        /// iCloud storage is full.
        case iCloudFull
        /// The device has no room left.
        case deviceFull
        /// iCloud refuses the app: its bundle ID, entitlements or container.
        case notAccepted
        /// iCloud needs a newer version of the app.
        case updateNeeded
        /// The Apple Account's organization doesn't allow it.
        case accountRestricted
        case other

        /// Whether to tell the user. The rest clear up without them, or are
        /// told by the account status.
        public var isProblem: Bool {
            switch self {
            case .offline, .retrying, .account: false
            case .iCloudFull, .deviceFull, .notAccepted, .updateNeeded, .accountRestricted, .other: true
            }
        }

        /// When errors have different causes, the lowest one is shown: what
        /// the user can act on, then other problems, then what passes.
        var rank: Int {
            switch self {
            case .iCloudFull: 0
            case .deviceFull: 1
            case .updateNeeded: 2
            case .accountRestricted: 3
            case .notAccepted: 4
            case .other: 5
            case .account: 6
            case .offline: 7
            case .retrying: 8
            }
        }
    }

    /// One error in the copied details, safe to share.
    public struct TechnicalError: Codable, Equatable, Sendable {
        public var domain: String
        public var code: Int
        public var message: String?
        public var requestID: String?
        public var container: String?
        /// How many records or zones failed the same way.
        public var count: Int
    }

    public var cause: Cause
    public var date: Date
    /// The app version and build that saw it, such as "0.3.0 (202612221930)".
    public var appVersion: String
    /// Outermost first, then the causes inside it.
    public var errors: [TechnicalError]

    /// `facts` is `nil` when an event failed without saying why.
    public init(_ facts: ICloudErrorFacts?, at date: Date, appVersion: String) {
        self.date = date
        self.appVersion = appVersion
        guard let facts else {
            cause = .other
            errors = []
            return
        }
        // When the errors themselves only say "partial failure" or
        // "aborted", look for the cause in the printed text.
        let found = Self.causes(of: facts)
        let printed = found.isEmpty ? facts.allPrintouts.flatMap(ICloudErrorPrintout.errors(in:)) : []
        let causes = found.isEmpty ? printed.flatMap(Self.causes(of:)) : found
        cause = causes.min { $0.rank < $1.rank } ?? Self.fallback(for: facts)
        errors = Self.technicalErrors(facts, printed: printed)
    }

    // MARK: Classifying

    private static let cloudKit = "CKErrorDomain"
    private static let cocoa = "NSCocoaErrorDomain"

    /// The cause of every error that isn't only a wrapper around others.
    /// Empty when nothing says more than "partial failure" or "aborted".
    private static func causes(of error: ICloudErrorFacts) -> [Cause] {
        let inner = (error.partialErrors + error.underlying).flatMap(causes(of:))
        switch error.domain {
        case cloudKit:
            // The partial errors are the causes. Otherwise CloudKit's own
            // code says more than what's under it (CKInternalErrorDomain).
            return error.code == 2 ? inner : [cloudKitCause(error.code)]
        case "CKInternalErrorDomain":
            return inner
        case cocoa:
            if let cause = coreDataCause(error.code) { return [cause] }
            // Aborted because setting up the store failed: a consequence.
            if error.code == 134406 { return inner }
            return inner.isEmpty ? [.other] : inner
        case NSURLErrorDomain:
            // Not connected, connection lost, data not allowed (roaming).
            return [[-1009, -1005, -1020, -1018].contains(error.code) ? .offline : .retrying]
        case "NSPOSIXErrorDomain" where error.code == 28:
            return [.deviceFull]
        default:
            return inner.isEmpty ? [.other] : inner
        }
    }

    /// A `CKError.Code`.
    private static func cloudKitCause(_ code: Int) -> Cause {
        switch code {
        case 3: .offline // networkUnavailable
        // networkFailure, serviceUnavailable, requestRateLimited,
        // serverRecordChanged, operationCancelled, changeTokenExpired,
        // batchRequestFailed (another record in the batch is the cause),
        // zoneBusy, zoneNotFound (Core Data makes it again), limitExceeded
        // (Core Data sends less), serverResponseLost.
        case 4, 6, 7, 14, 20, 21, 22, 23, 26, 27, 34: .retrying
        case 9, 36: .account // notAuthenticated, accountTemporarilyUnavailable
        case 25: .iCloudFull // quotaExceeded
        case 5, 8, 10: .notAccepted // badContainer, missingEntitlement, permissionFailure
        case 18: .updateNeeded // incompatibleVersion
        case 32: .accountRestricted // managedAccountRestricted
        default: .other
        }
    }

    /// Core Data's own sync errors. Apple doesn't document them; the
    /// meanings come from their messages.
    private static func coreDataCause(_ code: Int) -> Cause? {
        switch code {
        case 134400: .account // no iCloud account
        // The account changed, the store was removed, the same request was
        // already waiting, or the system put the work off.
        case 134405, 134407, 134417, 134419: .retrying
        case 640: .deviceFull // NSFileWriteOutOfSpaceError
        default: nil
        }
    }

    /// Only a wrapper is known. An aborted request follows a failed setup,
    /// which reports its own error.
    private static func fallback(for error: ICloudErrorFacts) -> Cause {
        error.domain == cocoa && error.code == 134406 ? .retrying : .other
    }

    // MARK: Details

    private static let errorLimit = 12

    private static func technicalErrors(_ facts: ICloudErrorFacts, printed: [ICloudErrorFacts]) -> [TechnicalError] {
        var result: [TechnicalError] = []
        func add(_ error: ICloudErrorFacts) {
            let new = TechnicalError(
                domain: ICloudErrorPrivacy.domain(error.domain),
                code: error.code,
                message: ICloudErrorPrivacy.message(error.message, domain: error.domain, code: error.code),
                requestID: ICloudErrorPrivacy.requestID(error.requestID),
                container: ICloudErrorPrivacy.container(error.container),
                count: 1
            )
            if let index = result.firstIndex(where: {
                $0.domain == new.domain && $0.code == new.code && $0.message == new.message && $0.container == new.container
            }) {
                result[index].count += 1
                result[index].requestID = result[index].requestID ?? new.requestID
            } else if result.count < errorLimit {
                result.append(new)
            }
            // A partial failure's errors come in no order. What matters first,
            // so the limit never drops it.
            let partial = error.partialErrors.sorted { sortKey($0) < sortKey($1) }
            (partial + error.underlying).forEach(add)
        }
        add(facts)
        printed.forEach(add)
        return result
    }

    private static func sortKey(_ error: ICloudErrorFacts) -> (Int, String, Int) {
        (causes(of: error).map(\.rank).min() ?? Int.max, error.domain, error.code)
    }
}

private extension ICloudErrorFacts {
    /// This error's text and that of every error in it.
    var allPrintouts: [String] {
        [printout].compactMap { $0 } + (partialErrors + underlying).flatMap(\.allPrintouts)
    }
}

/// Reads CloudKit errors printed inside another error's text, such as
/// `<CKError 0x1: "Permission Failure" (10/2007); server message = "Invalid
/// bundle ID for container"; op = 1A; uuid = …; container ID = "iCloud.x">`.
enum ICloudErrorPrintout {
    static func errors(in text: String) -> [ICloudErrorFacts] {
        var seen: Set<String> = []
        // Each error's text runs to where the next one starts.
        return text.components(separatedBy: "<CKError ").dropFirst().compactMap { part in
            guard seen.insert(part).inserted,
                  let codes = groups(#"\((\d+)(?:/(?:([A-Za-z]+):)?(-?\d+))?\)"#, in: part),
                  let code = codes[0].flatMap({ Int($0) })
            else { return nil }
            let underlying = codes[2].flatMap { Int($0) }.map {
                ICloudErrorFacts(domain: codes[1] ?? "CKInternalErrorDomain", code: $0)
            }
            return ICloudErrorFacts(
                domain: "CKErrorDomain",
                code: code,
                message: groups(#"server message = "([^"]*)""#, in: part)?[0],
                requestID: groups(#"uuid = ([0-9A-Fa-f-]{36})"#, in: part)?[0],
                container: groups(#"container ID = "([^"]*)""#, in: part)?[0],
                underlying: [underlying].compactMap { $0 }
            )
        }
    }

    /// The first match's capture groups, or `nil` without a match.
    private static func groups(_ pattern: String, in text: String) -> [String?]? {
        guard let expression = try? NSRegularExpression(pattern: pattern),
              let match = expression.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
        else { return nil }
        return (1..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: text).map { String(text[$0]) }
        }
    }
}

/// Keeps health data, record names and the account out of the copied details.
/// It keeps what is known to be safe rather than looking for what isn't.
enum ICloudErrorPrivacy {
    private static let messageLimit = 300

    static func domain(_ domain: String) -> String {
        matches(#"^[A-Za-z0-9_.-]{1,80}$"#, domain) ? domain : "Unknown domain"
    }

    static func requestID(_ id: String?) -> String? {
        id.flatMap { matches(#"^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$"#, $0) ? $0 : nil }
    }

    static func container(_ id: String?) -> String? {
        id.flatMap { matches(#"^iCloud\.[A-Za-z0-9.-]{1,120}$"#, $0) ? $0 : nil }
    }

    /// The message of a CloudKit or Core Data sync error, without anything
    /// that may name a record, its values, a file or a person. Other errors
    /// (a failed validation names a field's value) keep only their code.
    static func message(_ message: String?, domain: String, code: Int) -> String? {
        let isSync = domain == "CKErrorDomain" || domain == "CKInternalErrorDomain"
            || (domain == "NSCocoaErrorDomain" && (134400..<134500).contains(code))
        guard isSync, let message else { return nil }
        var text = withoutObjects(message)
        for (pattern, replacement) in [
            // Quoted text, unless it names a record type, field or container.
            (#""(?!(?:CD_\w+|iCloud\.[\w.-]+)")[^"]*("|$)"#, "…"),
            (#"“(?!(?:CD_\w+|iCloud\.[\w.-]+)”)[^”]*(”|$)"#, "…"),
            (#"«[^»]*(»|$)"#, "…"),
            (#"‘(?!(?:CD_\w+|iCloud\.[\w.-]+)’)[^’]*(’|$)"#, "…"),
            // \x27 is a straight single quote; inside a word, an apostrophe.
            (#"(?<!\w)\x27(?!(?:CD_\w+|iCloud\.[\w.-]+)\x27)[^\x27]*(\x27|$)"#, "…"),
            (#"(?i)\b(record ?name|zone ?name|zoneid|owner ?name|recordid)\s*[=:]\s*[^\s,;)]+"#, "…"),
            (#"\S+@\S+"#, "…"),
            (#"\b[a-zA-Z][a-zA-Z0-9+.-]*://\S+"#, "…"),
            (#"(?<![\w.])~?/[A-Za-z]\S*"#, "…"),
            // Record names and user IDs.
            (#"\b[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}\b"#, "…"),
            (#"\b_?[0-9A-Fa-f]{16,}\b"#, "…"),
            // Any number could be a measurement; the codes are kept apart.
            (#"(?<![\w])[-+]?\d+([.,]\d+)*(?![\w])"#, "…"),
            (#"\s+"#, " "),
        ] {
            text = text.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
        }
        text = text.trimmingCharacters(in: .whitespaces)
        guard text.contains(where: \.isLetter) else { return nil }
        return text.count > messageLimit ? text.prefix(messageLimit) + "…" : text
    }

    /// Replaces every printed object (`<CKRecordID: 0x1; recordName=…>`),
    /// nested ones included, and an unclosed one to the end.
    private static func withoutObjects(_ text: String) -> String {
        var result = ""
        var depth = 0
        for character in text {
            switch character {
            case "<":
                if depth == 0 { result.append("…") }
                depth += 1
            case ">" where depth > 0:
                depth -= 1
            default:
                if depth == 0 { result.append(character) }
            }
        }
        return result
    }

    private static func matches(_ pattern: String, _ text: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }
}
