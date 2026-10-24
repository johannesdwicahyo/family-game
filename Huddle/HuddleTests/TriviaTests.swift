import XCTest
@testable import Huddle

final class TriviaTests: XCTestCase {
    private func q(_ key: String, answer: Int = 0) -> TriviaModel.Question {
        .init(key: key, theme: "general", q: "Q \(key)", options: ["a", "b", "c", "d"], answer: answer, explain: "because")
    }

    private func game(_ mode: TriviaModel.Mode, players: Int = 3, questions: Int = 3) -> TriviaModel {
        var m = TriviaModel()
        m.mode = mode
        m.apply(.start(contestants: (0..<players).map { .init(name: "P\($0)", members: ["P\($0)"]) },
                       questions: (0..<questions).map { q("\($0)") }))
        return m
    }

    func testBuzzRightAnswerScores() {
        var m = game(.buzz)
        XCTAssertNil(m.answering)
        m.apply(.answer(option: 0))
        XCTAssertEqual(m.phase, .question, "nobody can answer before the host picks who buzzed")
        m.apply(.pick(2))
        m.apply(.answer(option: 0))
        XCTAssertEqual(m.phase, .reveal)
        XCTAssertEqual(m.scorer, 2)
        XCTAssertEqual(m.scores, [0, 0, 1])
    }

    func testBuzzWrongAnswerLocksOutAndOthersCanSteal() {
        var m = game(.buzz)
        m.apply(.pick(0))
        m.apply(.answer(option: 3))
        XCTAssertEqual(m.phase, .question)
        XCTAssertEqual(m.lockedOut, [0])
        m.apply(.pick(0))
        XCTAssertNil(m.answering, "a locked-out player can't buzz again")
        m.apply(.pick(1))
        m.apply(.answer(option: 0))
        XCTAssertEqual(m.scores, [0, 1, 0])
    }

    func testBuzzRevealsWhenEveryoneIsWrong() {
        var m = game(.buzz, players: 2)
        m.apply(.pick(0)); m.apply(.answer(option: 1))
        m.apply(.pick(1)); m.apply(.answer(option: 2))
        XCTAssertEqual(m.phase, .reveal)
        XCTAssertNil(m.scorer)
        XCTAssertEqual(m.scores, [0, 0])
    }

    func testTurnsRotateAndAWrongAnswerEndsTheQuestion() {
        var m = game(.turns, players: 2, questions: 3)
        XCTAssertEqual(m.answering, 0)
        m.apply(.answer(option: 1))
        XCTAssertEqual(m.phase, .reveal, "no steals in turns mode")
        m.apply(.next)
        XCTAssertEqual(m.answering, 1)
        m.apply(.answer(option: 0))
        m.apply(.next)
        XCTAssertEqual(m.answering, 0, "wraps round")
        m.apply(.answer(option: 0))
        m.apply(.next)
        XCTAssertEqual(m.phase, .result)
        XCTAssertEqual(m.scores, [1, 1])
    }

    func testReorderKeepsTheRightAnswer() {
        let r = q("x", answer: 1).reordered([3, 1, 0, 2])
        XCTAssertEqual(r.options, ["d", "b", "a", "c"])
        XCTAssertEqual(r.options[r.answer], "b")
    }

    func testTeamsAreDealtEvenly() {
        let t = TriviaModel.makeTeams(["A", "B", "C", "D", "E"], count: 2)
        XCTAssertEqual(t.map(\.members), [["A", "C", "E"], ["B", "D"]])
        XCTAssertEqual(t[1].name, "B & D")
        XCTAssertEqual(TriviaModel.makeTeams(["A", "B"], count: 4).count, 2, "never more teams than players")
    }

    func testStateRoundTripsThroughJSON() throws {
        var m = game(.buzz)
        m.apply(.pick(1)); m.apply(.answer(option: 2))
        XCTAssertEqual(try JSONDecoder().decode(TriviaModel.self, from: JSONEncoder().encode(m)), m)
    }

    /// Every question: 4 different options, exactly one right answer, an explanation; no duplicates;
    /// at least 60 per theme in both languages, with the same questions and answers in each.
    @MainActor
    func testQuestionBankStructure() {
        let en = TriviaGame.load(language: "en"), id = TriviaGame.load(language: "id")
        for (lang, bank) in [("en", en), ("id", id)] {
            for item in bank {
                XCTAssertEqual(item.options.count, 4, "\(lang) \(item.key)")
                XCTAssertEqual(Set(item.options.map { $0.lowercased() }).count, 4, "\(lang) \(item.key) has a repeated option")
                XCTAssertTrue((0..<4).contains(item.answer), "\(lang) \(item.key)")
                XCTAssertFalse(item.explain.trimmingCharacters(in: .whitespaces).isEmpty, "\(lang) \(item.key)")
                XCTAssertFalse(item.q.trimmingCharacters(in: .whitespaces).isEmpty, "\(lang) \(item.key)")
            }
            XCTAssertEqual(Set(bank.map(\.key)).count, bank.count, "\(lang): duplicate keys")
            XCTAssertEqual(Set(bank.map { $0.q.lowercased() }).count, bank.count, "\(lang): duplicate questions")
            let themes = Dictionary(grouping: bank, by: \.theme)
            XCTAssertEqual(Set(themes.keys), Set(TriviaGame.themes.map(\.id).filter { $0 != "mixed" }), lang)
            for (theme, items) in themes { XCTAssertGreaterThanOrEqual(items.count, 60, "\(lang) \(theme)") }
        }
        XCTAssertEqual(en.map(\.key), id.map(\.key), "both languages ask the same questions")
        XCTAssertEqual(en.map(\.answer), id.map(\.answer), "with the right answer in the same place")
    }
}
