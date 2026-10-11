import Foundation

struct MenuSearchRanker {
    private struct Entry {
        let item: MenuSearchItem
        let title: FuzzyMatch.Candidate
        let path: FuzzyMatch.Candidate
        let displayPath: String
    }

    private struct Scored {
        let index: Int
        let quality: Int?
        let termScore: Int
    }

    private let entries: [Entry]
    private var previous: (query: String, matches: [Int])?

    init(_ items: [MenuSearchItem]) {
        entries = items.map {
            let path = $0.displayPath
            return Entry(
                item: $0, title: FuzzyMatch.Candidate($0.title), path: FuzzyMatch.Candidate(path),
                displayPath: path)
        }
    }

    mutating func rank(_ query: String) -> [MenuSearchItem] {
        let whole = FuzzyMatch.Query(query)
        guard !whole.isEmpty else { return [] }
        let words = query.split(whereSeparator: \Character.isWhitespace)
        let terms = words.map { FuzzyMatch.Query(String($0)) }
        let folded = FuzzyMatch.normalized(query)

        let pool: [Int]
        if words.count == 1, let previous, folded.hasPrefix(previous.query) {
            pool = previous.matches
        } else {
            pool = Array(entries.indices)
        }

        var scored: [Scored] = []
        for index in pool {
            let entry = entries[index]
            let quality = Self.quality(whole, entry)
            let termScore = terms.compactMap { FuzzyMatch.score($0, candidate: entry.title) }
                .reduce(0, +)
            guard quality != nil || termScore > 0 else { continue }
            scored.append(Scored(index: index, quality: quality, termScore: termScore))
        }
        previous = words.count == 1 ? (folded, scored.map(\.index)) : nil

        let entries = entries
        return
            scored
            .sorted { left, right in
                switch (left.quality, right.quality) {
                case let (leftQuality?, rightQuality?) where leftQuality != rightQuality:
                    return leftQuality > rightQuality
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    if left.termScore != right.termScore { return left.termScore > right.termScore }
                    let (leftEntry, rightEntry) = (entries[left.index], entries[right.index])
                    if leftEntry.displayPath != rightEntry.displayPath {
                        return leftEntry.displayPath.localizedCaseInsensitiveCompare(rightEntry.displayPath)
                            == .orderedAscending
                    }
                    return leftEntry.item.title.localizedCaseInsensitiveCompare(rightEntry.item.title)
                        == .orderedAscending
                }
            }
            .prefix(MenuSearchQuery.resultLimit)
            .map { entries[$0.index].item }
    }

    private static func quality(_ query: FuzzyMatch.Query, _ entry: Entry) -> Int? {
        var best: Int?
        for (candidate, role) in [(entry.title, SearchAlias.Role.name), (entry.path, .owner)] {
            guard let match = FuzzyMatch.match(query, candidate: candidate),
                let cell = SearchRelevance.cell(role, match.tier)
            else { continue }
            best = max(best ?? Int.min, cell + SearchRelevance.shape(match))
        }
        return best
    }
}

enum MenuSearchQuery {
    static let resultLimit = 200

    static func rank(_ items: [MenuSearchItem], for query: String) -> [MenuSearchItem] {
        var ranker = MenuSearchRanker(items)
        return ranker.rank(query)
    }
}
