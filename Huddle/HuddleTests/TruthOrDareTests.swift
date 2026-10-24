import XCTest
@testable import Huddle

final class TruthOrDareTests: XCTestCase {
    private func game(players: Int = 2, skips: Int? = 2, rounds: Int = 2) -> TruthOrDareModel {
        var m = TruthOrDareModel()
        m.skipLimit = skips
        m.rounds = rounds
        m.apply(.start(names: (0..<players).map { "P\($0)" }))
        return m
    }

    func testScoringTruthOneDareTwo() {
        var m = game()
        m.apply(.choose(.truth, card: "t1")); m.apply(.done)     // P0 +1
        m.apply(.choose(.dare, card: "d1")); m.apply(.done)      // P1 +2
        m.apply(.choose(.dare, card: "d2")); m.apply(.done)      // P0 +2
        XCTAssertEqual(m.points, [3, 2])
        XCTAssertEqual(m.truths, [1, 0])
        XCTAssertEqual(m.dares, [1, 1])
        XCTAssertEqual(m.current, 1)
    }

    func testSkipLimitIsPerPlayer() {
        var m = game(skips: 2)
        m.apply(.choose(.dare, card: "d1"))
        XCTAssertEqual(m.skipsLeft, 2)
        m.apply(.skip(newCard: "d2"))
        m.apply(.skip(newCard: "d3"))
        XCTAssertEqual(m.card, "d3")
        XCTAssertEqual(m.skipsLeft, 0)
        XCTAssertFalse(m.canSkip)
        m.apply(.skip(newCard: "d4"))
        XCTAssertEqual(m.card, "d3", "no skips left, so the card stays")
        m.apply(.done)
        XCTAssertEqual(m.skipsLeft, 2, "the next player has their own skips")
    }

    func testNoSkipsAndUnlimitedSkips() {
        var none = game(skips: 0)
        none.apply(.choose(.truth, card: "t1"))
        none.apply(.skip(newCard: "t2"))
        XCTAssertEqual(none.card, "t1")

        var many = game(skips: nil)
        many.apply(.choose(.truth, card: "t1"))
        for i in 0..<10 { many.apply(.skip(newCard: "t\(i)")) }
        XCTAssertEqual(many.card, "t9")
        XCTAssertTrue(many.canSkip)
        XCTAssertNil(many.skipsLeft)
    }

    func testSkippingScoresNothingAndGameEndsAfterAllTurns() {
        var m = game(players: 2, rounds: 1)
        m.apply(.choose(.dare, card: "d1")); m.apply(.skip(newCard: "d2")); m.apply(.done)
        XCTAssertEqual(m.phase, .choose)
        m.apply(.choose(.truth, card: "t1")); m.apply(.done)
        XCTAssertEqual(m.phase, .result)
        XCTAssertEqual(m.points, [2, 1])
    }

    func testEndGameEarly() {
        var m = game()
        m.apply(.endGame)
        XCTAssertEqual(m.phase, .result)
    }

    func testStateRoundTripsThroughJSON() throws {
        var m = game()
        m.apply(.choose(.dare, card: "d1"))
        XCTAssertEqual(try JSONDecoder().decode(TruthOrDareModel.self, from: JSONEncoder().encode(m)), m)
    }

    @MainActor
    func testContentCounts() {
        for lang in ["en", "id"] {
            for theme in TruthOrDareGame.themes.map(\.id) {
                for kind in [TruthOrDareModel.Kind.truth, .dare] {
                    let cards = TruthOrDareGame.cards(theme: theme, kind: kind, language: lang)
                    XCTAssertGreaterThanOrEqual(cards.count, 120, "\(lang) \(theme) \(kind)")
                    XCTAssertEqual(Set(cards).count, cards.count, "\(lang) \(theme) \(kind) duplicates")
                }
            }
        }
    }
}
