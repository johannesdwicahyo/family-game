import Foundation

// Werewolf rules as plain data and functions: no SwiftUI, no clock, no storage. The pass-and-play
// views drive it with `apply(_:)`; a future multi-device mode can send the same actions over the wire.

enum WerewolfRole: String, Codable, CaseIterable, Sendable {
    case villager, werewolf, seer, doctor, hunter, witch
    var isWolf: Bool { self == .werewolf }
}

enum WerewolfTeam: String, Codable, Hashable, Sendable { case village, wolves }

struct WerewolfOptions: Codable, Equatable, Sendable {
    var hunter = false
    var witch = false
    /// Show an eliminated player's role to everyone.
    var revealRoles = true
    /// Day vote: each player votes in private (true) or the group votes out loud and the host taps (false).
    var secretVote = true
}

/// What happened in the dark, filled in as the phone goes round.
struct WerewolfNight: Codable, Equatable, Sendable {
    /// Each wolf's choice, in the order they chose.
    var wolfPicks: [Int] = []
    var protected: Int?
    var checked: Int?
    var healed = false
    var poisoned: Int?
}

/// One line of the moderator log (rendered into words by the view).
enum WerewolfEvent: Codable, Equatable, Sendable {
    case wolvesChose(round: Int, target: Int?)
    case protected(round: Int, seat: Int)
    case checked(round: Int, seat: Int, isWolf: Bool)
    case healed(round: Int)
    case poisoned(round: Int, seat: Int)
    case diedAtNight(round: Int, seat: Int)
    case quietNight(round: Int)
    case hunterShot(round: Int, hunter: Int, target: Int)
    case votedOut(round: Int, seat: Int)
    case noElimination(round: Int)
}

enum WerewolfAction: Codable, Equatable, Sendable {
    /// The player on `.reveal` has seen their role.
    case seenRole
    /// The player on `.night` made their pick (villagers' "hunch" is recorded nowhere: it only keeps every turn alike).
    case nightPick(Int?)
    /// The witch's turn: use the healing potion on tonight's victim, and/or poison someone.
    case witch(heal: Bool, poison: Int?)
    /// Move on from the morning news or a day elimination.
    case proceed
    case hunterShoot(Int)
    case startVote
    /// Secret vote by the player on `.vote`.
    case vote(Int)
    /// Host tally: who the group voted out (nil = tie, nobody goes).
    case tally(Int?)
}

struct WerewolfState: Codable, Equatable, Sendable {
    enum Phase: Codable, Hashable, Sendable {
        case reveal(Int)          // seat looking at their role
        case night(Int)           // index into `nightOrder`
        case morning              // `lastDeaths` announced
        case hunter(Int)          // a fallen hunter takes someone with them
        case discussion
        case vote(Int)            // index into `voters`
        case tally
        case eliminated(Int?)     // the day's result
        case over(WerewolfTeam)
    }

    var names: [String]
    var roles: [WerewolfRole]
    var alive: [Bool]
    var options: WerewolfOptions
    var phase: Phase = .reveal(0)
    var round = 1
    var night = WerewolfNight()
    var nightOrder: [Int] = []
    var lastProtected: Int?
    var healLeft = true
    var poisonLeft = true
    var lastDeaths: [Int] = []
    var voters: [Int] = []
    var votes: [Int] = []
    /// Fallen hunters still to shoot, and whether that happened by day.
    var pendingHunters: [Int] = []
    var hunterByDay = false
    var log: [WerewolfEvent] = []

    // MARK: Setup

    static let playerRange = 5...12

    /// 5–6 players: 1 wolf, 7–9: 2, 10–12: 3.
    static func wolfCount(players: Int) -> Int { players >= 10 ? 3 : players >= 7 ? 2 : 1 }

    /// The roles for a table of `players`, not yet shuffled.
    static func roles(players: Int, options: WerewolfOptions) -> [WerewolfRole] {
        var r = Array(repeating: WerewolfRole.werewolf, count: wolfCount(players: players)) + [.seer, .doctor]
        if options.hunter { r.append(.hunter) }
        if options.witch { r.append(.witch) }
        return Array((r + Array(repeating: .villager, count: max(0, players - r.count))).prefix(players))
    }

    init(names: [String], roles: [WerewolfRole], options: WerewolfOptions) {
        self.names = names
        self.roles = roles
        self.alive = Array(repeating: true, count: names.count)
        self.options = options
    }

    static func deal(names: [String], options: WerewolfOptions) -> WerewolfState {
        WerewolfState(names: names, roles: roles(players: names.count, options: options).shuffled(), options: options)
    }

    // MARK: Queries

    var living: [Int] { names.indices.filter { alive[$0] } }
    var wolves: [Int] { names.indices.filter { roles[$0].isWolf } }

    /// Whose private turn it is (reveal, night or secret vote).
    var currentSeat: Int? {
        switch phase {
        case .reveal(let i): i
        case .night(let i): nightOrder.indices.contains(i) ? nightOrder[i] : nil
        case .vote(let i): voters.indices.contains(i) ? voters[i] : nil
        case .hunter(let s): s
        default: nil
        }
    }

    /// What `seat` actually does tonight (a witch with no potions left just plays along).
    func nightRole(_ seat: Int) -> WerewolfRole {
        let r = roles[seat]
        if r == .witch && !healLeft && !poisonLeft { return .villager }
        return r
    }

    /// Who `seat` may pick at night.
    func nightTargets(for seat: Int) -> [Int] {
        switch nightRole(seat) {
        case .werewolf: living.filter { !roles[$0].isWolf }
        case .doctor: living.filter { $0 != lastProtected }
        default: living.filter { $0 != seat }
        }
    }

    /// The pack's choice so far: most picks, ties going to whoever was picked first.
    static func wolfTarget(_ picks: [Int]) -> Int? {
        let tally = Dictionary(picks.map { ($0, 1) }, uniquingKeysWith: +)
        guard let top = tally.values.max() else { return nil }
        return picks.first { tally[$0] == top }
    }

    /// Who dies tonight: the wolves' victim unless the doctor guarded them or the witch healed, plus the witch's poison.
    static func resolve(_ n: WerewolfNight) -> [Int] {
        var deaths: [Int] = []
        if let v = wolfTarget(n.wolfPicks), v != n.protected, !n.healed { deaths.append(v) }
        if let p = n.poisoned, !deaths.contains(p) { deaths.append(p) }
        return deaths
    }

    /// Village wins when no wolf is left; wolves win once they're at least as many as everyone else.
    static func winner(roles: [WerewolfRole], alive: [Bool]) -> WerewolfTeam? {
        let wolves = roles.indices.filter { alive[$0] && roles[$0].isWolf }.count
        let others = roles.indices.filter { alive[$0] && !roles[$0].isWolf }.count
        if wolves == 0 { return .village }
        if wolves >= others { return .wolves }
        return nil
    }

    var winner: WerewolfTeam? { Self.winner(roles: roles, alive: alive) }

    // MARK: Actions

    mutating func apply(_ action: WerewolfAction) {
        switch (phase, action) {
        case (.reveal(let i), .seenRole):
            if i + 1 < names.count { phase = .reveal(i + 1) } else { startNight() }

        case (.night, .nightPick(let target)):
            guard let seat = currentSeat else { return }
            if let t = target, nightTargets(for: seat).contains(t) {
                switch nightRole(seat) {
                case .werewolf: night.wolfPicks.append(t)
                case .doctor: night.protected = t
                case .seer: night.checked = t
                default: break
                }
            }
            nextNightTurn()

        case (.night, .witch(let heal, let poison)):
            guard let seat = currentSeat, roles[seat] == .witch else { return }
            if heal && healLeft { night.healed = true; healLeft = false }
            if let p = poison, poisonLeft, nightTargets(for: seat).contains(p) { night.poisoned = p; poisonLeft = false }
            nextNightTurn()

        case (.morning, .proceed):
            afterDeaths(byDay: false)

        case (.hunter(let h), .hunterShoot(let t)):
            guard alive.indices.contains(t), alive[t], t != h else { return }
            alive[t] = false
            log.append(.hunterShot(round: round, hunter: h, target: t))
            if roles[t] == .hunter { pendingHunters.append(t) }
            nextHunterOrMoveOn()

        case (.discussion, .startVote):
            if options.secretVote {
                voters = living
                votes = []
                phase = .vote(0)
            } else {
                phase = .tally
            }

        case (.vote(let i), .vote(let suspect)):
            guard let seat = currentSeat, suspect != seat, living.contains(suspect) else { return }
            votes.append(suspect)
            if i + 1 < voters.count { phase = .vote(i + 1) } else { eliminate(Turns.mostVoted(votes)) }

        case (.tally, .tally(let seat)):
            eliminate(seat.flatMap { living.contains($0) ? $0 : nil })

        case (.eliminated, .proceed):
            afterDeaths(byDay: true)

        default:
            break // not allowed in this phase
        }
    }

    // MARK: Flow

    private mutating func startNight() {
        night = WerewolfNight()
        nightOrder = living
        phase = .night(0)
    }

    private mutating func nextNightTurn() {
        guard case .night(let i) = phase else { return }
        if i + 1 < nightOrder.count { phase = .night(i + 1); return }
        // Dawn.
        log.append(.wolvesChose(round: round, target: Self.wolfTarget(night.wolfPicks)))
        if let p = night.protected { log.append(.protected(round: round, seat: p)) }
        if let c = night.checked { log.append(.checked(round: round, seat: c, isWolf: roles[c].isWolf)) }
        if night.healed { log.append(.healed(round: round)) }
        if let p = night.poisoned { log.append(.poisoned(round: round, seat: p)) }
        lastProtected = night.protected
        lastDeaths = Self.resolve(night)
        for d in lastDeaths { alive[d] = false; log.append(.diedAtNight(round: round, seat: d)) }
        if lastDeaths.isEmpty { log.append(.quietNight(round: round)) }
        pendingHunters = lastDeaths.filter { roles[$0] == .hunter }
        phase = .morning
    }

    private mutating func eliminate(_ seat: Int?) {
        if let s = seat {
            alive[s] = false
            log.append(.votedOut(round: round, seat: s))
            pendingHunters = roles[s] == .hunter ? [s] : []
        } else {
            log.append(.noElimination(round: round))
            pendingHunters = []
        }
        phase = .eliminated(seat)
    }

    private mutating func afterDeaths(byDay: Bool) {
        hunterByDay = byDay
        nextHunterOrMoveOn()
    }

    private mutating func nextHunterOrMoveOn() {
        // A fallen hunter shoots before the win check (it can still turn the game), unless the village has already won.
        while !pendingHunters.isEmpty {
            let h = pendingHunters.removeFirst()
            if winner != .village && !living.isEmpty { phase = .hunter(h); return }
        }
        if let w = winner { phase = .over(w); return }
        if hunterByDay {
            round += 1
            startNight()
        } else {
            phase = .discussion
        }
    }
}
