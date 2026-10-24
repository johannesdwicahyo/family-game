import Foundation

/// Kategori Kilat rules and state, with no UI: a category goes round the table; each player names
/// a new answer before their short clock runs out, or they're out. Last one standing wins the round.
/// Pure and Codable so a later multi-device version can sync it; content and clocks come in through actions.
struct KategoriKilatModel: Codable, Equatable {
    enum Phase: String, Codable { case setup, ready, play, out, roundEnd, result }

    struct Category: Codable, Equatable {
        let text: String
        let examples: [String]
    }

    enum Action: Codable, Equatable {
        case start(names: [String], category: Category)
        /// The current player's clock starts.
        case go(at: Date)
        /// The current player said a new answer in time: on to the next player.
        case answered(at: Date)
        /// A repeat, a blank, or the clock ran out.
        case knockOut
        case nextRound(category: Category)
        case backToSetup
    }

    var phase = Phase.setup
    var names: [String] = []
    var seconds = 8
    var rounds = 5
    var round = 0
    /// Rounds won, per player.
    var scores: [Int] = []
    var inRound: [Bool] = []
    var current = 0
    var category: Category?
    var deadline: Date?
    var answers = 0
    var lastOut: Int?
    var roundWinner: Int?

    var alive: [Int] { names.indices.filter { inRound[$0] } }

    var ranking: [(name: String, points: Int, detail: String?)] {
        names.indices.sorted { scores[$0] > scores[$1] }.map { (names[$0], scores[$0], nil) }
    }

    mutating func apply(_ action: Action) {
        switch action {
        case .start(let names, let category):
            guard names.count >= 2 else { return }
            self.names = names
            scores = Array(repeating: 0, count: names.count)
            round = 0
            beginRound(category)
        case .go(let now):
            guard phase == .ready || phase == .out else { return }
            deadline = now.addingTimeInterval(TimeInterval(seconds))
            phase = .play
        case .answered(let now):
            guard phase == .play else { return }
            answers += 1
            current = Turns.next(after: current, count: names.count) { inRound[$0] }
            deadline = now.addingTimeInterval(TimeInterval(seconds))
        case .knockOut:
            guard phase == .play else { return }
            inRound[current] = false
            lastOut = current
            deadline = nil
            let left = alive
            if left.count == 1 {
                roundWinner = left[0]
                scores[left[0]] += 1
                phase = .roundEnd
            } else {
                current = Turns.next(after: current, count: names.count) { inRound[$0] }
                phase = .out
            }
        case .nextRound(let category):
            guard phase == .roundEnd else { return }
            if round + 1 < rounds {
                round += 1
                beginRound(category)
            } else {
                phase = .result
            }
        case .backToSetup:
            deadline = nil
            phase = .setup
        }
    }

    /// Everyone back in; the first turn moves one seat round each round.
    private mutating func beginRound(_ category: Category) {
        self.category = category
        inRound = Array(repeating: true, count: names.count)
        current = round % names.count
        answers = 0
        lastOut = nil
        roundWinner = nil
        deadline = nil
        phase = .ready
    }
}
