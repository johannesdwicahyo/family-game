import XCTest
@testable import Huddle

final class KategoriKilatTests: XCTestCase {
    private let cat = KategoriKilatModel.Category(text: "Hewan", examples: ["Kucing"])
    private let t0 = Date(timeIntervalSince1970: 0)

    private func game(_ n: Int = 4) -> KategoriKilatModel {
        var m = KategoriKilatModel()
        m.seconds = 5
        m.apply(.start(names: (0..<n).map { "P\($0)" }, category: cat))
        m.apply(.go(at: t0))
        return m
    }

    func testAnswersRotateAndResetTheClock() {
        var m = game()
        XCTAssertEqual(m.current, 0)
        XCTAssertEqual(m.deadline, t0.addingTimeInterval(5))
        m.apply(.answered(at: t0.addingTimeInterval(3)))
        XCTAssertEqual(m.current, 1)
        XCTAssertEqual(m.deadline, t0.addingTimeInterval(8))
        XCTAssertEqual(m.answers, 1)
    }

    func testEliminationSkipsPlayersWhoAreOut() {
        var m = game(4)
        m.apply(.answered(at: t0))            // P0 → P1
        m.apply(.knockOut)                    // P1 out
        XCTAssertEqual(m.phase, .out)
        XCTAssertEqual(m.lastOut, 1)
        XCTAssertEqual(m.current, 2)
        m.apply(.go(at: t0))
        m.apply(.answered(at: t0))            // P2 → P3
        m.apply(.answered(at: t0))            // P3 → P0
        m.apply(.answered(at: t0))            // P0 → P2, skipping P1
        XCTAssertEqual(m.current, 2)
    }

    func testLastOneStandingWinsTheRound() {
        var m = game(3)
        m.apply(.knockOut)                    // P0 out
        m.apply(.go(at: t0))
        m.apply(.answered(at: t0))            // P1 → P2
        m.apply(.knockOut)                    // P2 out: P1 wins
        XCTAssertEqual(m.phase, .roundEnd)
        XCTAssertEqual(m.roundWinner, 1)
        XCTAssertEqual(m.scores, [0, 1, 0])
        XCTAssertNil(m.deadline)
    }

    func testRoundsRotateTheStarterAndEnd() {
        var m = game(3)
        m.rounds = 2
        m.apply(.knockOut); m.apply(.go(at: t0)); m.apply(.knockOut)
        m.apply(.nextRound(category: cat))
        XCTAssertEqual(m.phase, .ready)
        XCTAssertEqual(m.current, 1, "round two starts one seat round")
        XCTAssertEqual(m.alive, [0, 1, 2], "everyone is back in")
        m.apply(.go(at: t0)); m.apply(.knockOut); m.apply(.go(at: t0)); m.apply(.knockOut)
        m.apply(.nextRound(category: cat))
        XCTAssertEqual(m.phase, .result)
        XCTAssertEqual(m.ranking.first?.points, 1)
    }

    func testIgnoresActionsOutOfPhase() {
        var m = game(2)
        m.apply(.knockOut)
        let before = m
        m.apply(.answered(at: t0))
        m.apply(.knockOut)
        XCTAssertEqual(m, before)
    }

    func testStateRoundTripsThroughJSON() throws {
        let m = game()
        XCTAssertEqual(try JSONDecoder().decode(KategoriKilatModel.self, from: JSONEncoder().encode(m)), m)
    }

    @MainActor
    func testContent() {
        for lang in ["en", "id"] {
            let all = KategoriKilatGame.load(language: lang)
            XCTAssertGreaterThanOrEqual(all.count, 250, lang)
            XCTAssertEqual(Set(all.map { $0.text.lowercased() }).count, all.count, "no duplicate categories (\(lang))")
            XCTAssertTrue(all.allSatisfy { $0.examples.count >= 4 }, lang)
        }
    }
}
