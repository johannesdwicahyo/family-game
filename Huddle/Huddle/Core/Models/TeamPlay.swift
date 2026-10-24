import Foundation

/// A content card for a team guessing game (Kata Terlarang, Tebak Gaya).
protocol TeamCard: Codable, Equatable, Sendable {
    var word: String { get }
    var theme: String { get }
    /// Bundled content file name, `<file>_<lang>.json` with `{"cards": [...]}`.
    static var file: String { get }
}

/// Teams take timed turns: one player describes or acts, their team guesses, the clock decides.
/// Plain data and functions (no SwiftUI, no clock): the views drive it with `apply(_:)` and feed it cards.
struct TeamPlay<Card: TeamCard>: Codable, Equatable, Sendable {
    enum Phase: String, Codable, Sendable { case ready, playing, summary, over }
    enum Mark: String, Codable, Sendable { case correct, skip, buzz }
    struct Played: Codable, Equatable, Sendable {
        let card: Card
        let mark: Mark
    }
    enum Action: String, Codable, Sendable {
        case begin, correct, skip, buzz, timeUp, next
    }

    var names: [String]
    /// Seats in each team.
    var teams: [[Int]]
    var scores: [Int]
    var target: Int
    /// Points lost for saying a forbidden word (Kata Terlarang: 1).
    var buzzPenalty: Int
    var phase: Phase = .ready
    var team = 0
    /// Per team, how many turns it has had (picks who performs next).
    var turnsTaken: [Int]
    var deck: [Card] = []
    var turn: [Played] = []

    init(names: [String], teamCount: Int, target: Int, buzzPenalty: Int = 0) {
        self.names = names
        let count = max(1, min(teamCount, names.count))
        teams = Self.split(names.count, into: count)
        scores = Array(repeating: 0, count: count)
        turnsTaken = scores
        self.target = target
        self.buzzPenalty = buzzPenalty
    }

    /// Seats round-robin into teams, so friends sitting together end up on different teams.
    static func split(_ players: Int, into count: Int) -> [[Int]] {
        (0..<count).map { t in Array(stride(from: t, to: players, by: count)) }
    }

    static func points(_ turn: [Played], buzzPenalty: Int) -> Int {
        turn.reduce(0) { $0 + ($1.mark == .correct ? 1 : $1.mark == .buzz ? -buzzPenalty : 0) }
    }

    var card: Card? { deck.first }
    var needsCards: Bool { deck.count < 5 }
    var turnPoints: Int { Self.points(turn, buzzPenalty: buzzPenalty) }
    /// Who describes or acts this turn.
    var performer: Int { teams[team][turnsTaken[team] % teams[team].count] }

    /// The leader once every team has had the same number of turns and someone reached the target; ties play on.
    static func winner(scores: [Int], target: Int) -> Int? {
        guard let top = scores.max(), top >= target, scores.filter({ $0 == top }).count == 1 else { return nil }
        return scores.firstIndex(of: top)
    }

    /// The game ends when this (summarised) turn is the last one of a full round with a clear winner.
    var endsAfterThisTurn: Bool { team == teams.count - 1 && Self.winner(scores: scores, target: target) != nil }

    var ranking: [Int] { teams.indices.sorted { scores[$0] > scores[$1] } }

    mutating func add(_ cards: [Card]) {
        deck += cards.filter { c in !deck.contains(c) }
    }

    mutating func apply(_ action: Action) {
        switch (phase, action) {
        case (.ready, .begin):
            turn = []
            phase = .playing
        case (.playing, .correct), (.playing, .skip), (.playing, .buzz):
            guard !deck.isEmpty else { return }
            let mark: Mark = action == .correct ? .correct : action == .skip ? .skip : .buzz
            turn.append(Played(card: deck.removeFirst(), mark: mark))
        case (.playing, .timeUp):
            scores[team] += turnPoints
            phase = .summary
        case (.summary, .next):
            let ending = endsAfterThisTurn
            turnsTaken[team] += 1
            if ending {
                phase = .over
            } else {
                team = (team + 1) % teams.count
                phase = .ready
            }
        default:
            break
        }
    }
}
