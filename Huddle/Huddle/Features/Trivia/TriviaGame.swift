import SwiftUI

extension HuddleColors {
    static let trivia = Color(hex: "#26408B")   // sapphire (9:1 on the page)
}

private struct TriviaFile: Codable { let questions: [TriviaModel.Question] }

/// Trivia on one phone: holds the pure model, picks fresh questions and adds sounds.
@MainActor @Observable final class TriviaGame {
    var m = TriviaModel()

    /// Theme ids in the content files, with their names.
    static var themes: [(id: String, name: String)] {
        [("mixed", L("Mixed", "Campur")),
         ("indonesia", "Indonesia"),
         ("history", L("History", "Sejarah")),
         ("science", L("Science & Nature", "Sains & Alam")),
         ("screen", L("Film & Music", "Film & Musik")),
         ("sport", L("Sport", "Olahraga")),
         ("food", L("Food & Drink", "Makanan & Minuman")),
         ("geography", L("World Geography", "Geografi Dunia")),
         ("general", L("General Knowledge", "Pengetahuan Umum"))]
    }

    static func themeName(_ id: String) -> String { themes.first { $0.id == id }?.name ?? id }

    static func load(language: String = Lang.code) -> [TriviaModel.Question] {
        Bundled.load(TriviaFile.self, "trivia", language: language)?.questions ?? []
    }

    func start(names: [String]) {
        let pool = Self.load().filter { m.theme == "mixed" || $0.theme == m.theme }
        let picked = Recent.pick(m.questionCount, from: pool, key: "trivia_\(Lang.code)", id: \.key)
            .map { $0.reordered(Array(0..<4).shuffled()) }
        let contestants = m.teams
            ? TriviaModel.makeTeams(names.shuffled(), count: m.teamCount)
            : names.map { TriviaModel.Contestant(name: $0, members: [$0]) }
        send(.start(contestants: contestants, questions: picked))
    }

    func send(_ action: TriviaModel.Action) {
        m.apply(action)
        switch action {
        case .start, .next where m.phase == .question: Feedback.play(.start)
        case .answer: m.scorer != nil ? Feedback.success() : Feedback.error()
        case .giveUp: Feedback.play(.reveal)
        default: break
        }
    }
}
