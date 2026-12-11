import Foundation
import Testing
@testable import GitMorningCore

struct InterestsTests {
    private let now = ISO8601DateFormatter().date(from: "2026-11-06T00:00:00Z")!

    @Test func storedInterestsNormalizeAndRoundTrip() {
        #expect(interests.languages == ["Swift", "rust"])
        #expect(interests.keywords == ["agent", "ai", "데이터"])
        #expect(Interests(storedLanguages: interests.storedLanguages, storedKeywords: interests.storedKeywords) == interests)
    }

    @Test func languageMatchingIgnoresCase() {
        #expect(interests.match(language: "Rust", texts: []) == "rust")
    }

    @Test func latinKeywordsMatchWholeWordsAndHyphenatedText() {
        #expect(interests.match(language: "Go", texts: ["Coding Agent for teams"]) == "agent")
        #expect(interests.match(language: "Go", texts: ["maintain the domain"]) == nil)
        #expect(interests.match(language: nil, texts: ["AI-powered"]) == "ai")
    }

    @Test func nonLatinKeywordsMatchSubstrings() {
        #expect(interests.match(language: nil, texts: ["데이터베이스 도구"]) == "데이터")
    }

    @Test func emptyInterestsMatchNothing() {
        #expect(Interests().isEmpty)
        #expect(Interests().match(language: "Swift", texts: ["agent"]) == nil)
    }

    @Test func briefWithoutInterestsKeepsTheTopTenInRankOrder() throws {
        let plain = try brief()
        #expect(plain.items.map(\.rank) == Array(1...10))
        #expect(plain.items.allSatisfy { $0.interest == nil })
    }

    @Test func briefPromotesMatchesWithoutLosingTheLimitOrOtherRanks() throws {
        let mine = try brief(interests: interests)
        #expect(mine.items.prefix(2).map(\.id) == ["o/swifty", "o/agentic"])
        #expect(mine.items.prefix(2).map(\.interest) == ["Swift", "agent"])
        #expect(mine.items.count == 10)
        #expect(mine.items[2].rank == 1)
    }

    @Test func briefSignatureRecordsTheInterestsUsed() throws {
        let plain = try brief()
        let mine = try brief(interests: interests)
        #expect(mine.interestSignature == interests.signature)
        #expect(plain.interestSignature != mine.interestSignature)
    }

    @Test func briefsSavedBeforeInterestsStillDecode() throws {
        let plain = try brief()
        let encoded = try JSONEncoder().encode(plain)
        let object = try JSONSerialization.jsonObject(with: encoded)
        var old = try #require(object as? [String: Any])
        old.removeValue(forKey: "interestSignature")
        let decoded = try JSONDecoder().decode(MorningBrief.self, from: JSONSerialization.data(withJSONObject: old))
        #expect(decoded.interestSignature == nil)
    }

    private var interests: Interests {
        Interests(storedLanguages: "Swift, rust,Swift", storedKeywords: "agent, ai,  데이터 , x, agent")
    }

    private func brief(interests: Interests = Interests()) throws -> MorningBrief {
        func repo(_ rank: Int, _ id: String, _ language: String, _ description: String) -> [String: Any] {
            let parts = id.split(separator: "/").map(String.init)
            return ["id": id, "owner": parts[0], "name": parts[1], "url": "https://github.com/" + id,
                    "rank": rank, "description": description, "language": language, "stars": 1, "periodStars": 1, "summaryStatus": "pending"]
        }
        var repositories = (1...12).map { repo($0, "o/r\($0)", "Go", "Tool \($0)") }
        repositories[10] = repo(11, "o/swifty", "Swift", "A Swift thing")
        repositories[11] = repo(12, "o/agentic", "Python", "Runs an agent loop")
        let payload: [String: Any] = ["schemaVersion": 1, "period": "daily", "languageFilter": "all",
                                      "sourceURL": "https://github.com/trending?since=daily", "collectedAt": "2026-11-06T00:00:00Z",
                                      "status": "complete", "repositories": repositories]
        let snapshot = try TrendSnapshot.decode(JSONSerialization.data(withJSONObject: payload))
        return MorningBrief.build(from: snapshot, day: "2026-11-06", now: now, earlier: nil, interests: interests)
    }
}
