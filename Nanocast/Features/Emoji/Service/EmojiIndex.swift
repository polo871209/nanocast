import Foundation

@MainActor
@Observable
final class EmojiIndex {
    private struct Catalog: Sendable {
        let entries: [EmojiEntry]
        let categorySections: [(category: EmojiCategory, entries: [EmojiEntry])]
        let byGlyph: [String: EmojiEntry]
        let foldedEntries: [FoldedEntry]
    }

    private struct ScoredEntry {
        let entry: EmojiEntry
        let score: Int
        let order: Int
    }

    private struct FoldedEntry: Sendable {
        let name: FuzzyMatch.Candidate
        let keywords: FuzzyMatch.Candidate
        let keywordList: [FuzzyMatch.Candidate]

        init(_ entry: EmojiEntry) {
            name = FuzzyMatch.Candidate(entry.name)
            keywords = FuzzyMatch.Candidate(entry.keywords)
            keywordList = entry.keywords.split(separator: ",").map { FuzzyMatch.Candidate(String($0)) }
        }
    }

    private struct TextMatch {
        let order: Int
        let score: Int
    }

    private struct SearchKey: Equatable {
        let query: String
        let frequentID: ObjectIdentifier
        let frequentRevision: Int
        let limit: Int
    }

    private var catalog: Catalog? {
        didSet {
            searchMemo = Memo()
            textMatches = nil
        }
    }
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var searchMemo = Memo<SearchKey, [EmojiEntry]>()
    @ObservationIgnored private var textMatches: (query: String, matches: [TextMatch])?

    var entries: [EmojiEntry] { catalog?.entries ?? [] }
    var categorySections: [(category: EmojiCategory, entries: [EmojiEntry])] {
        catalog?.categorySections ?? []
    }
    var isLoaded: Bool { !entries.isEmpty }

    func start() {
        guard !isLoaded, loadTask == nil else { return }
        loadTask = Task(priority: .utility) { [weak self] in
            await self?.load()
            if !Task.isCancelled { self?.loadTask = nil }
        }
    }

    func stop() {
        loadTask?.cancel()
        loadTask = nil
        catalog = nil
    }

    func load(_ raw: String = EmojiData.raw) async {
        guard !Task.isCancelled else { return }
        let result = await Self.build(raw)
        guard !Task.isCancelled else { return }
        catalog = result
    }

    @concurrent
    private static func build(_ raw: String) async -> Catalog? {
        let parsed = EmojiCatalog.parse(raw)
        guard !Task.isCancelled else { return nil }
        let grouped = Dictionary(grouping: parsed, by: \.category)
        let sections = EmojiCategory.allCases.compactMap { category in
            grouped[category].map { (category, $0) }
        }
        return Catalog(
            entries: parsed, categorySections: sections,
            byGlyph: Dictionary(parsed.map { ($0.glyph, $0) }, uniquingKeysWith: { first, _ in first }),
            foldedEntries: parsed.map(FoldedEntry.init))
    }

    func entry(for glyph: String) -> EmojiEntry? { catalog?.byGlyph[glyph] }

    func search(_ query: String, frequent: FrequentEmojiStore, limit: Int = 320) -> [EmojiEntry] {
        guard let catalog else { return [] }
        let trimmed = FuzzyMatch.normalized(query).trimmingCharacters(in: .whitespacesAndNewlines)
        let unwrapped =
            trimmed.count > 2 && trimmed.first == ":" && trimmed.last == ":"
            ? String(trimmed.dropFirst().dropLast()) : trimmed
        let words = unwrapped.split(whereSeparator: \.isWhitespace).map(String.init)
        let q = words.joined(separator: " ")
        guard !q.isEmpty, limit > 0 else { return [] }
        let key = SearchKey(
            query: q, frequentID: ObjectIdentifier(frequent),
            frequentRevision: frequent.revision, limit: limit)
        return searchMemo.value(for: key) {
            let query = FuzzyMatch.Query(q)
            let terms = words.count > 1 ? words : []
            let frequentGlyphs = frequent.top(Self.frecencyLimit)
            let frecency = Dictionary(
                frequentGlyphs.enumerated().map {
                    ($0.element, Self.frecencyLimit - $0.offset)
                }, uniquingKeysWith: max)
            let entries = catalog.entries
            let scored = textMatches(for: q, query: query, terms: terms, in: catalog).map {
                ScoredEntry(
                    entry: entries[$0.order], score: $0.score + (frecency[entries[$0.order].glyph] ?? 0),
                    order: $0.order)
            }
            return
                scored
                .sorted { $0.score != $1.score ? $0.score > $1.score : $0.order < $1.order }
                .prefix(limit)
                .map(\.entry)
        }
    }

    private func textMatches(
        for q: String, query: FuzzyMatch.Query, terms: [String], in catalog: Catalog
    ) -> [TextMatch] {
        if let previous = textMatches, previous.query == q { return previous.matches }
        var matches: [TextMatch] = []
        func collect(_ order: Int) {
            if let score = Self.textScore(query, terms: terms, folded: catalog.foldedEntries[order]) {
                matches.append(TextMatch(order: order, score: score))
            }
        }
        if let previous = textMatches, q.hasPrefix(previous.query) {
            for match in previous.matches { collect(match.order) }
        } else {
            for order in catalog.entries.indices { collect(order) }
        }
        textMatches = (q, matches)
        return matches
    }

    private static let keywordPenalty = 500
    private static let frecencyLimit = 100
    private static let leadingWordScore = 95_000
    private static let nameWordsScore = 60_000
    private static let mixedWordsScore = 50_000

    private static func textScore(
        _ query: FuzzyMatch.Query, terms: [String], folded: FoldedEntry
    ) -> Int? {
        var nameOnly = true
        for term in terms where !containsWordStart(term, in: folded.name.text) {
            guard !term.contains(","), containsWordStart(term, in: folded.keywords.text) else { return nil }
            nameOnly = false
        }

        let nameMatch = FuzzyMatch.match(query, candidate: folded.name)
        if nameMatch?.tier == .exact { return nameMatch?.score }
        var best = nameMatch?.score
        if let nameMatch, nameMatch.tier == .prefix,
            let next = folded.name.text.dropFirst(nameMatch.queryLength).first,
            !next.isLetter && !next.isNumber
        {
            best = leadingWordScore - nameMatch.candidateLength
        }
        if !terms.isEmpty {
            let ordered = nameMatch?.tier == .subsequence ? nameMatch?.score ?? 0 : 0
            best = max(best ?? Int.min, (nameOnly ? nameWordsScore : mixedWordsScore) + ordered)
        }
        guard !folded.keywordList.isEmpty, FuzzyMatch.score(query, candidate: folded.keywords) != nil
        else { return best }
        for keyword in folded.keywordList {
            guard let match = FuzzyMatch.match(query, candidate: keyword) else { continue }
            best = max(best ?? Int.min, min(match.score, leadingWordScore) - keywordPenalty)
            if match.tier == .exact { break }
        }
        return best
    }

    private static func containsWordStart(_ term: String, in candidate: String) -> Bool {
        var start = candidate.startIndex
        while let range = candidate.range(of: term, range: start..<candidate.endIndex) {
            if range.lowerBound == candidate.startIndex { return true }
            let previous = candidate[candidate.index(before: range.lowerBound)]
            if !previous.isLetter && !previous.isNumber { return true }
            start = candidate.index(after: range.lowerBound)
        }
        return false
    }
}
