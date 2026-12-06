import Foundation

/// The watch's food picker asks the iPhone to search the user's own foods
/// and recipes (never the bundled reference catalogue). It needs the iPhone
/// reachable, so it's a message with a reply rather than a queued request.
public struct WatchSearchRequest: Codable, Hashable, Sendable {
    public static let currentFormatVersion = 1

    public var formatVersion: Int
    /// Matches the reply to the request, so a late reply for older text is
    /// ignored.
    public var id: UUID
    public var text: String

    public init(id: UUID = UUID(), text: String) {
        formatVersion = Self.currentFormatVersion
        self.id = id
        self.text = text
    }

    public func encoded() throws -> Data {
        try WatchCoding.encoder.encode(self)
    }

    /// Decodes a request, rejecting other format versions.
    public static func decode(_ data: Data) throws -> WatchSearchRequest {
        try WatchCoding.checkVersion(of: data, current: currentFormatVersion)
        return try WatchCoding.decoder.decode(WatchSearchRequest.self, from: data)
    }
}

/// The iPhone's answer to a search: matching foods, each with the amount a
/// tap logs, as in the snapshot's list.
public struct WatchSearchReply: Codable, Hashable, Sendable {
    public static let currentFormatVersion = 1

    public var formatVersion: Int
    public var requestID: UUID
    public var foods: [WatchSnapshot.Food]

    public init(requestID: UUID, foods: [WatchSnapshot.Food]) {
        formatVersion = Self.currentFormatVersion
        self.requestID = requestID
        self.foods = Array(foods.prefix(WatchSnapshot.maximumFoods))
    }

    public func encoded() throws -> Data {
        try WatchCoding.encoder.encode(self)
    }

    /// Decodes a reply, rejecting other format versions.
    public static func decode(_ data: Data) throws -> WatchSearchReply {
        try WatchCoding.checkVersion(of: data, current: currentFormatVersion)
        return try WatchCoding.decoder.decode(WatchSearchReply.self, from: data)
    }
}

public enum WatchFoodSearch {
    /// How long the picker waits for the iPhone's reply before it filters
    /// the watch's own list instead.
    public static let replyTimeout: Duration = .seconds(5)

    /// The order of the iPhone's search results: `matches` (by name) with
    /// recently logged foods first, most recent first, then the rest in the
    /// order given.
    public static func ranked<Match>(_ matches: [Match], id: (Match) -> String, recentIDs: [String]) -> [Match] {
        let rank = Dictionary(recentIDs.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return matches.enumerated().sorted { lhs, rhs in
            switch (rank[id(lhs.element)], rank[id(rhs.element)]) {
            case let (left?, right?): left < right
            case (.some, nil): true
            case (nil, .some): false
            case (nil, nil): lhs.offset < rhs.offset
            }
        }.map(\.element)
    }

    /// The search results from candidates already `ranked`: foods with no
    /// amount to log are left out, and the list stops at `limit`. A lazy
    /// sequence is read only as far as the list needs, so the iPhone works
    /// out amounts for at most a few foods past `limit`.
    public static func results(
        ranked: some Sequence<WatchFoodCandidate>,
        favoriteIDs: Set<String>,
        limit: Int = WatchSnapshot.maximumFoods,
        amountText: (EntryAmount) -> String
    ) -> [WatchSnapshot.Food] {
        WatchFoodList.list(ranked, favoriteIDs: favoriteIDs, limit: limit, amountText: amountText)
    }

    /// The watch's own search while the iPhone isn't reachable: the
    /// snapshot's foods whose name or brand match `text`
    /// (`SearchText.matches`), in the list's order.
    public static func filter(_ foods: [WatchSnapshot.Food], text: String) -> [WatchSnapshot.Food] {
        foods.filter { SearchText.matches(text, name: $0.name, brand: $0.brand) }
    }
}
