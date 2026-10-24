import XCTest
@testable import Huddle

final class ABCTests: XCTestCase {
    private func game(players: Int = 3, categories: Int = 2) -> ABCModel {
        var m = ABCModel()
        m.categories = (0..<categories).map { "C\($0)" }
        m.apply(.start(names: (0..<players).map { "P\($0)" }))
        return m
    }

    func testCountingSkipsHardLettersAndWraps() {
        let pool = ABCModel.alphabet.filter { !["Q", "X", "Z"].contains($0) }   // 23 letters
        XCTAssertEqual(ABCModel.letter(forTotal: 1, pool: pool), "A")
        XCTAssertEqual(ABCModel.letter(forTotal: 17, pool: pool), "R", "Q is skipped, so the 17th is R")
        XCTAssertEqual(ABCModel.letter(forTotal: 24, pool: pool), "A", "wraps after the last letter")
        XCTAssertEqual(ABCModel.letter(forTotal: 0, pool: pool), "A", "no fingers counts as one")
        XCTAssertNil(ABCModel.letter(forTotal: 3, pool: []))
    }

    func testLettersDontRepeatInAGame() {
        var m = game()
        m.apply(.count(total: 1))
        XCTAssertEqual(m.letter, "A")
        XCTAssertFalse(m.letterPool.contains("A"))
        m.apply(.count(total: 1))
        XCTAssertEqual(m.letter, "A", "a recount puts the drawn letter back first")
        XCTAssertEqual(m.usedLetters, ["A"])
    }

    func testRoundScoring() {
        var m = game(players: 3, categories: 2)
        m.apply(.count(total: 2))
        m.apply(.startWriting(at: Date(timeIntervalSince1970: 0)))
        XCTAssertEqual(m.deadline, Date(timeIntervalSince1970: 90))
        m.apply(.stopWriting)
        XCTAssertEqual(m.phase, .score)
        // Category 0: P0 unique, P1 and P2 the same. Category 1: P0 empty, P1 unique, P2 unique.
        m.apply(.mark(category: 0, player: 0, .unique))
        m.apply(.mark(category: 0, player: 1, .same))
        m.apply(.mark(category: 0, player: 2, .same))
        m.apply(.mark(category: 1, player: 1, .unique))
        m.apply(.mark(category: 1, player: 2, .unique))
        m.apply(.finishScoring)
        XCTAssertEqual(m.history.last, [10, 15, 15])
        XCTAssertEqual(m.totals, [10, 15, 15])
    }

    func testTotalsAcrossRoundsAndEnd() {
        var m = game(players: 2, categories: 1)
        m.rounds = 2
        for r in 0..<2 {
            m.apply(.count(total: 3))
            m.apply(.startWriting(at: Date()))
            m.apply(.stopWriting)
            m.apply(.mark(category: 0, player: r, .unique))
            m.apply(.finishScoring)
            m.apply(.nextRound)
        }
        XCTAssertEqual(m.phase, .result)
        XCTAssertEqual(m.totals, [10, 10])
        XCTAssertEqual(m.usedLetters.count, 2)
        XCTAssertNotEqual(m.usedLetters[0], m.usedLetters[1])
    }

    func testStateRoundTripsThroughJSON() throws {
        var m = game()
        m.apply(.count(total: 4))
        let data = try JSONEncoder().encode(m)
        XCTAssertEqual(try JSONDecoder().decode(ABCModel.self, from: data), m)
        let action = ABCModel.Action.mark(category: 1, player: 2, .same)
        XCTAssertEqual(try JSONDecoder().decode(ABCModel.Action.self, from: JSONEncoder().encode(action)), action)
    }
}
