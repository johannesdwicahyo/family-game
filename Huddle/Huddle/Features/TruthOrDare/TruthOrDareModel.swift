import Foundation

/// Jujur atau Tantangan rules and state, with no UI. Players take turns choosing a truth or a dare;
/// a done truth scores 1 and a done dare 2. Each player may swap a card for another a limited number of times.
/// Pure and Codable so a later multi-device version can sync it; cards come in through actions.
struct TruthOrDareModel: Codable, Equatable {
    enum Phase: String, Codable { case setup, choose, card, result }
    enum Kind: String, Codable { case truth, dare }

    enum Action: Codable, Equatable {
        case start(names: [String])
        case choose(Kind, card: String)
        /// The player answered or did it.
        case done
        /// Swap for another card of the same kind (uses one of the player's skips).
        case skip(newCard: String)
        case endGame
        case backToSetup
    }

    var phase = Phase.setup
    var theme = "friends"
    /// Skips per player per game; nil = unlimited, 0 = none.
    var skipLimit: Int? = 2
    /// Turns each player gets.
    var rounds = 3

    var names: [String] = []
    var current = 0
    var turnsTaken = 0
    var kind: Kind?
    var card = ""
    var skipsUsed: [Int] = []
    var points: [Int] = []
    var truths: [Int] = []
    var dares: [Int] = []

    static func points(for kind: Kind) -> Int { kind == .truth ? 1 : 2 }

    /// Skips the current player has left (nil = unlimited).
    var skipsLeft: Int? {
        guard let limit = skipLimit, skipsUsed.indices.contains(current) else { return nil }
        return max(0, limit - skipsUsed[current])
    }
    var canSkip: Bool { skipsLeft.map { $0 > 0 } ?? true }
    var round: Int { names.isEmpty ? 0 : turnsTaken / names.count }

    var ranking: [(name: String, points: Int, detail: String?)] {
        names.indices.sorted { points[$0] > points[$1] }.map { (names[$0], points[$0], nil) }
    }

    mutating func apply(_ action: Action) {
        switch action {
        case .start(let names):
            guard names.count >= 2 else { return }
            self.names = names
            let zeros = Array(repeating: 0, count: names.count)
            skipsUsed = zeros; points = zeros; truths = zeros; dares = zeros
            current = 0
            turnsTaken = 0
            kind = nil
            phase = .choose
        case .choose(let k, let c):
            guard phase == .choose else { return }
            kind = k
            card = c
            phase = .card
        case .done:
            guard phase == .card, let k = kind else { return }
            points[current] += Self.points(for: k)
            if k == .truth { truths[current] += 1 } else { dares[current] += 1 }
            endTurn()
        case .skip(let newCard):
            guard phase == .card, canSkip else { return }
            skipsUsed[current] += 1
            card = newCard
        case .endGame:
            guard phase == .choose || phase == .card else { return }
            phase = .result
        case .backToSetup:
            phase = .setup
        }
    }

    private mutating func endTurn() {
        turnsTaken += 1
        kind = nil
        if turnsTaken >= rounds * names.count {
            phase = .result
        } else {
            current = (current + 1) % names.count
            phase = .choose
        }
    }
}
