import Foundation

/// ABC Lima Dasar rules and state, with no UI: everyone shows fingers, the total counts the alphabet
/// to a letter, everyone writes one word per category on paper, then the host marks each answer.
/// Pure and Codable so a later multi-device version can sync it; randomness comes in through actions.
struct ABCModel: Codable, Equatable {
    enum Phase: String, Codable { case setup, fingers, write, score, summary, result }

    /// The host's verdict on one answer.
    enum Mark: Int, Codable, CaseIterable {
        case empty = 0, same = 5, unique = 10
        var points: Int { rawValue }
    }

    enum Action: Codable, Equatable {
        case start(names: [String])
        /// The fingers shown add up to `total` (the random button sends a random total).
        case count(total: Int)
        case startWriting(at: Date)
        /// Someone shouted stop, or the time ran out.
        case stopWriting
        case mark(category: Int, player: Int, Mark)
        case scoreCategory(Int)
        case finishScoring
        case nextRound
        case backToSetup
    }

    static let alphabet = (65...90).map { String(UnicodeScalar($0)!) }
    static let hardLetters = ["Q", "V", "X", "Y", "Z"]

    var phase = Phase.setup
    var names: [String] = []
    var categories: [String] = []
    var skipped: Set<String> = ["Q", "X", "Z"]
    var seconds = 90
    var rounds = 5
    var round = 0
    var letter: String?
    var usedLetters: [String] = []
    var deadline: Date?
    /// marks[category][player] for this round.
    var marks: [[Mark]] = []
    var scoringCategory = 0
    /// Points per round, per player.
    var history: [[Int]] = []

    var totals: [Int] { names.indices.map { p in history.reduce(0) { $0 + $1[p] } } }

    /// Letters still in play: not skipped and not used yet this game (all unskipped ones once every letter is used).
    var letterPool: [String] {
        let open = Self.alphabet.filter { !skipped.contains($0) }
        let fresh = open.filter { !usedLetters.contains($0) }
        return fresh.isEmpty ? open : fresh
    }

    /// Counting "A, B, C…" round the pool, one letter per finger: 1 finger is the first letter.
    static func letter(forTotal total: Int, pool: [String]) -> String? {
        guard !pool.isEmpty else { return nil }
        return pool[(max(total, 1) - 1) % pool.count]
    }

    /// One player's points this round.
    static func roundPoints(_ marks: [[Mark]], player: Int) -> Int {
        marks.reduce(0) { $0 + $1[player].points }
    }

    var ranking: [(name: String, points: Int, detail: String?)] {
        let t = totals
        return names.indices.sorted { t[$0] > t[$1] }.map { (names[$0], t[$0], nil) }
    }

    mutating func apply(_ action: Action) {
        switch action {
        case .start(let names):
            guard !names.isEmpty, !categories.isEmpty else { return }
            self.names = names
            round = 0
            history = []
            usedLetters = []
            letter = nil
            phase = .fingers
        case .count(let total):
            guard phase == .fingers else { return }
            // A recount replaces the letter just drawn.
            if let old = letter, let i = usedLetters.lastIndex(of: old) { usedLetters.remove(at: i) }
            guard let l = Self.letter(forTotal: total, pool: letterPool) else { return }
            letter = l
            usedLetters.append(l)
        case .startWriting(let now):
            guard phase == .fingers, letter != nil else { return }
            deadline = now.addingTimeInterval(TimeInterval(seconds))
            phase = .write
        case .stopWriting:
            guard phase == .write else { return }
            deadline = nil
            marks = Array(repeating: Array(repeating: .empty, count: names.count), count: categories.count)
            scoringCategory = 0
            phase = .score
        case .mark(let c, let p, let m):
            guard phase == .score, marks.indices.contains(c), marks[c].indices.contains(p) else { return }
            marks[c][p] = m
        case .scoreCategory(let c):
            guard phase == .score, categories.indices.contains(c) else { return }
            scoringCategory = c
        case .finishScoring:
            guard phase == .score else { return }
            history.append(names.indices.map { Self.roundPoints(marks, player: $0) })
            phase = .summary
        case .nextRound:
            guard phase == .summary else { return }
            if round + 1 < rounds {
                round += 1
                letter = nil
                phase = .fingers
            } else {
                phase = .result
            }
        case .backToSetup:
            phase = .setup
            deadline = nil
        }
    }
}
