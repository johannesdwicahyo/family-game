import Foundation

/// Trivia rules and state, with no UI. Players (or teams) answer multiple-choice questions, either
/// buzzing in (the host taps who answered first; a wrong answer locks them out of that question)
/// or taking turns. A right answer scores 1.
/// Pure and Codable so a later multi-device version can sync it; questions come in through `start`.
struct TriviaModel: Codable, Equatable {
    enum Phase: String, Codable { case setup, question, reveal, result }
    enum Mode: String, Codable, CaseIterable { case buzz, turns }

    struct Question: Codable, Equatable {
        let key: String
        let theme: String
        let q: String
        let options: [String]
        let answer: Int
        let explain: String

        /// The same question with its options reordered (`order[i]` is the old index shown at position i).
        func reordered(_ order: [Int]) -> Question {
            Question(key: key, theme: theme, q: q, options: order.map { options[$0] },
                     answer: order.firstIndex(of: answer) ?? answer, explain: explain)
        }
    }

    /// A player, or a team of players.
    struct Contestant: Codable, Equatable {
        let name: String
        let members: [String]
    }

    enum Action: Codable, Equatable {
        case start(contestants: [Contestant], questions: [Question])
        /// Buzz mode: the host picks who is answering.
        case pick(Int)
        case answer(option: Int)
        /// Buzz mode: nobody knows, show the answer.
        case giveUp
        case next
        case backToSetup
    }

    var phase = Phase.setup
    var mode = Mode.buzz
    var theme = "mixed"
    var teams = false
    var teamCount = 2
    var questionCount = 10

    var contestants: [Contestant] = []
    var scores: [Int] = []
    var questions: [Question] = []
    var index = 0
    /// Who is answering now (in turns mode, always the contestant whose turn it is).
    var answering: Int?
    var lockedOut: Set<Int> = []
    /// The last option picked and whether it was right.
    var lastPick: Int?
    /// Who scored this question.
    var scorer: Int?

    var question: Question? { questions.indices.contains(index) ? questions[index] : nil }
    var isLastQuestion: Bool { index + 1 >= questions.count }
    var turn: Int { contestants.isEmpty ? 0 : index % contestants.count }

    /// Splits players into `count` teams, dealing them round like cards (shuffle the names first for random teams).
    static func makeTeams(_ names: [String], count: Int) -> [Contestant] {
        let n = max(1, min(count, names.count))
        return (0..<n).map { t in
            let members = names.indices.filter { $0 % n == t }.map { names[$0] }
            return Contestant(name: members.joined(separator: " & "), members: members)
        }
    }

    var ranking: [(name: String, points: Int, detail: String?)] {
        contestants.indices.sorted { scores[$0] > scores[$1] }.map { (contestants[$0].name, scores[$0], nil) }
    }

    mutating func apply(_ action: Action) {
        switch action {
        case .start(let contestants, let questions):
            guard !contestants.isEmpty, !questions.isEmpty else { return }
            self.contestants = contestants
            self.questions = questions
            scores = Array(repeating: 0, count: contestants.count)
            index = 0
            beginQuestion()
        case .pick(let c):
            guard phase == .question, mode == .buzz, contestants.indices.contains(c), !lockedOut.contains(c) else { return }
            answering = c
        case .answer(let option):
            guard phase == .question, let q = question, let who = answering, q.options.indices.contains(option) else { return }
            lastPick = option
            if option == q.answer {
                scores[who] += 1
                scorer = who
                phase = .reveal
            } else if mode == .turns {
                phase = .reveal
            } else {
                // Buzz mode: that contestant is out of this question; the rest may try.
                lockedOut.insert(who)
                answering = nil
                if lockedOut.count >= contestants.count { phase = .reveal }
            }
        case .giveUp:
            guard phase == .question else { return }
            phase = .reveal
        case .next:
            guard phase == .reveal else { return }
            if isLastQuestion {
                phase = .result
            } else {
                index += 1
                beginQuestion()
            }
        case .backToSetup:
            phase = .setup
        }
    }

    private mutating func beginQuestion() {
        answering = mode == .turns ? turn : nil
        lockedOut = []
        lastPick = nil
        scorer = nil
        phase = .question
    }
}
