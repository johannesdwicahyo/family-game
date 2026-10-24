import XCTest
@testable import Huddle

final class TeamPlayTests: XCTestCase {
    func cards(_ n: Int) -> [CharadesCard] { (0..<n).map { CharadesCard(word: "w\($0)", theme: "t") } }

    func testSplitsSeatsRoundRobin() {
        XCTAssertEqual(TeamPlay<CharadesCard>.split(5, into: 2), [[0, 2, 4], [1, 3]])
        XCTAssertEqual(TeamPlay<CharadesCard>.split(6, into: 3), [[0, 3], [1, 4], [2, 5]])
    }

    func testTabooScoring() {
        var p = TeamPlay<TabooCard>(names: ["A", "B", "C", "D"], teamCount: 2, target: 10, buzzPenalty: 1)
        p.add([TabooCard(word: "x", taboo: [], theme: ""), TabooCard(word: "y", taboo: [], theme: ""),
               TabooCard(word: "z", taboo: [], theme: ""), TabooCard(word: "q", taboo: [], theme: "")])
        p.apply(.begin)
        for a: TeamPlay<TabooCard>.Action in [.correct, .correct, .skip, .buzz] { p.apply(a) }
        XCTAssertEqual(p.turnPoints, 1)
        p.apply(.timeUp)
        XCTAssertEqual(p.scores, [1, 0])
    }

    func testPerformersRotateAndTeamsAlternate() {
        var p = TeamPlay<CharadesCard>(names: ["A", "B", "C", "D"], teamCount: 2, target: 99)
        p.add(cards(10))
        var performers: [Int] = []
        for _ in 0..<4 {
            performers.append(p.performer)
            p.apply(.begin); p.apply(.timeUp); p.apply(.next)
        }
        XCTAssertEqual(performers, [0, 1, 2, 3])
    }

    func testEndsOnlyAfterFullRoundWithClearLeader() {
        var p = TeamPlay<CharadesCard>(names: ["A", "B", "C", "D"], teamCount: 2, target: 2)
        p.add(cards(20))
        p.apply(.begin); p.apply(.correct); p.apply(.correct); p.apply(.timeUp)
        XCTAssertFalse(p.endsAfterThisTurn, "team 2 still gets its turn")
        p.apply(.next)
        p.apply(.begin); p.apply(.correct); p.apply(.correct); p.apply(.timeUp)
        XCTAssertFalse(p.endsAfterThisTurn, "tied at the top: play on")
        p.apply(.next)
        XCTAssertEqual(p.phase, .ready)
        p.apply(.begin); p.apply(.correct); p.apply(.timeUp); p.apply(.next)
        p.apply(.begin); p.apply(.timeUp)
        XCTAssertTrue(p.endsAfterThisTurn)
        p.apply(.next)
        XCTAssertEqual(p.phase, .over)
        XCTAssertEqual(p.ranking.first, 0)
    }

    func testMarkingWithEmptyDeckDoesNothing() {
        var p = TeamPlay<CharadesCard>(names: ["A", "B", "C", "D"], teamCount: 2, target: 5)
        p.apply(.begin)
        p.apply(.correct)
        XCTAssertTrue(p.turn.isEmpty)
        XCTAssertTrue(p.needsCards)
    }

    func testCodable() throws {
        var p = TeamPlay<TabooCard>(names: ["A", "B", "C", "D"], teamCount: 2, target: 5, buzzPenalty: 1)
        p.add([TabooCard(word: "x", taboo: ["a"], theme: "t")])
        p.apply(.begin)
        XCTAssertEqual(try JSONDecoder().decode(TeamPlay<TabooCard>.self, from: JSONEncoder().encode(p)), p)
    }

    /// Content: Kata Terlarang ≥ 400 cards with 5 forbidden words each, Tebak Gaya ≥ 300, both languages.
    @MainActor
    func testContent() {
        for lang in ["en", "id"] {
            let taboo = TeamGame<TabooCard>.load(language: lang)
            XCTAssertGreaterThanOrEqual(taboo.count, 400, lang)
            XCTAssertGreaterThanOrEqual(TeamGame<TabooCard>.allThemes(language: lang).count, 6, lang)
            for c in taboo {
                XCTAssertEqual(Set(c.taboo.map { $0.lowercased() }).count, 5, "\(lang) \(c.word)")
                XCTAssertFalse(c.taboo.contains { $0.lowercased() == c.word.lowercased() }, c.word)
            }
            XCTAssertEqual(Set(taboo.map { $0.word.lowercased() }).count, taboo.count, "\(lang) duplicate taboo words")
            let charades = TeamGame<CharadesCard>.load(language: lang)
            XCTAssertGreaterThanOrEqual(charades.count, 300, lang)
            XCTAssertEqual(TeamGame<CharadesCard>.allThemes(language: lang).count, 6, lang)
            XCTAssertEqual(Set(charades.map { $0.word.lowercased() }).count, charades.count, "\(lang) duplicate charades")
        }
    }
}
