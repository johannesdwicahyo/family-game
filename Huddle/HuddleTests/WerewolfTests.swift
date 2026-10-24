import XCTest
@testable import Huddle

final class WerewolfTests: XCTestCase {
    /// Seats: 0 wolf, 1 seer, 2 doctor, 3 villager, 4 villager.
    func table(_ roles: [WerewolfRole] = [.werewolf, .seer, .doctor, .villager, .villager],
               options: WerewolfOptions = WerewolfOptions()) -> WerewolfState {
        WerewolfState(names: roles.indices.map { "P\($0)" }, roles: roles, options: options)
    }

    /// Everyone sees their role, then each living player takes their night turn with `picks[seat]`.
    func playNight(_ s: inout WerewolfState, _ picks: [Int: Int], witch: (Bool, Int?)? = nil) {
        if case .reveal = s.phase { for _ in s.names { s.apply(.seenRole) } }
        while case .night = s.phase, let seat = s.currentSeat {
            if s.nightRole(seat) == .witch, let w = witch { s.apply(.witch(heal: w.0, poison: w.1)) }
            else { s.apply(.nightPick(picks[seat])) }
        }
    }

    func testRoleCounts() {
        XCTAssertEqual(WerewolfState.wolfCount(players: 5), 1)
        XCTAssertEqual(WerewolfState.wolfCount(players: 7), 2)
        XCTAssertEqual(WerewolfState.wolfCount(players: 12), 3)
        let r = WerewolfState.roles(players: 8, options: WerewolfOptions(hunter: true, witch: true))
        XCTAssertEqual(r.count, 8)
        XCTAssertEqual(r.filter(\.isWolf).count, 2)
        XCTAssertEqual(Set(r), [.werewolf, .seer, .doctor, .hunter, .witch, .villager])
        XCTAssertEqual(WerewolfState.roles(players: 5, options: WerewolfOptions(hunter: true, witch: true)).filter { $0 == .villager }.count, 0)
    }

    func testWolfTargetMajorityThenFirstPick() {
        XCTAssertEqual(WerewolfState.wolfTarget([3, 4, 4]), 4)
        XCTAssertEqual(WerewolfState.wolfTarget([3, 4]), 3, "a tie goes to the first pick")
        XCTAssertNil(WerewolfState.wolfTarget([]))
    }

    func testNightResolution() {
        XCTAssertEqual(WerewolfState.resolve(WerewolfNight(wolfPicks: [3])), [3])
        XCTAssertEqual(WerewolfState.resolve(WerewolfNight(wolfPicks: [3], protected: 3)), [], "doctor saves")
        XCTAssertEqual(WerewolfState.resolve(WerewolfNight(wolfPicks: [3], healed: true)), [], "witch heals")
        XCTAssertEqual(WerewolfState.resolve(WerewolfNight(wolfPicks: [3], poisoned: 1)), [3, 1])
        XCTAssertEqual(WerewolfState.resolve(WerewolfNight(wolfPicks: [3], protected: 1, poisoned: 1)), [3, 1],
                       "the doctor guards against wolves, not poison")
        XCTAssertEqual(WerewolfState.resolve(WerewolfNight(wolfPicks: [3], poisoned: 3)), [3], "nobody dies twice")
    }

    func testWinConditions() {
        let roles: [WerewolfRole] = [.werewolf, .werewolf, .villager, .villager, .seer]
        XCTAssertNil(WerewolfState.winner(roles: roles, alive: [true, true, true, true, true]))
        XCTAssertEqual(WerewolfState.winner(roles: roles, alive: [true, true, true, true, false]), .wolves, "2 wolves vs 2")
        XCTAssertEqual(WerewolfState.winner(roles: roles, alive: [false, false, true, false, false]), .village)
        XCTAssertNil(WerewolfState.winner(roles: roles, alive: [true, false, true, true, false]))
    }

    func testFullRoundWithDoctorSaveThenVote() {
        var s = table()
        playNight(&s, [0: 3, 1: 0, 2: 3, 3: 1, 4: 1])
        XCTAssertEqual(s.phase, .morning)
        XCTAssertEqual(s.lastDeaths, [], "doctor guarded the wolves' target")
        XCTAssertTrue(s.log.contains(.checked(round: 1, seat: 0, isWolf: true)))
        s.apply(.proceed)
        XCTAssertEqual(s.phase, .discussion)
        s.apply(.startVote)
        for v in [1, 0, 0, 0, 0] { s.apply(.vote(v)) }
        XCTAssertEqual(s.phase, .eliminated(0))
        s.apply(.proceed)
        XCTAssertEqual(s.phase, .over(.village))
    }

    func testDoctorCannotGuardSamePlayerTwice() {
        var s = table()
        playNight(&s, [0: 4, 2: 3])
        XCTAssertEqual(s.lastDeaths, [4])
        s.apply(.proceed)
        s.apply(.startVote)
        for v in [1, 0, 1, 1] { s.apply(.vote(v)) } // P1 out (4 living: 0,1,2,3)
        s.apply(.proceed)
        XCTAssertEqual(s.round, 2)
        XCTAssertFalse(s.nightTargets(for: 2).contains(3))
        // Wolf goes for P3; doctor's repeat pick of P3 is ignored, so P3 dies and wolves reach parity.
        playNight(&s, [0: 3, 2: 3])
        XCTAssertEqual(s.lastDeaths, [3])
        s.apply(.proceed)
        XCTAssertEqual(s.phase, .over(.wolves))
    }

    func testTieVoteEliminatesNobody() {
        var s = table()
        playNight(&s, [0: 3, 2: 4])
        s.apply(.proceed)
        s.apply(.startVote)
        for v in [1, 0, 0, 1] { s.apply(.vote(v)) } // living 0,1,2,4
        XCTAssertEqual(s.phase, .eliminated(nil))
        s.apply(.proceed)
        XCTAssertEqual(s.phase, .night(0))
    }

    func testHostTally() {
        var s = table(options: WerewolfOptions(secretVote: false))
        playNight(&s, [0: 3, 2: 4])
        s.apply(.proceed)
        s.apply(.startVote)
        XCTAssertEqual(s.phase, .tally)
        s.apply(.tally(3)) // dead player: treated as nobody
        XCTAssertEqual(s.phase, .eliminated(nil))
    }

    func testHunterShootsWhenVotedOut() {
        var s = table([.werewolf, .seer, .doctor, .hunter, .villager, .villager], options: WerewolfOptions(hunter: true))
        playNight(&s, [0: 5, 2: 1])
        s.apply(.proceed)
        s.apply(.startVote)
        for v in [3, 3, 3, 0, 3] { s.apply(.vote(v)) } // living 0,1,2,3,4
        XCTAssertEqual(s.phase, .eliminated(3))
        s.apply(.proceed)
        XCTAssertEqual(s.phase, .hunter(3))
        s.apply(.hunterShoot(0))
        XCTAssertEqual(s.phase, .over(.village))
    }

    func testHunterKilledAtNightShootsBeforeWinCheck() {
        // 2 wolves vs 3: killing the hunter would give parity, but the hunter takes a wolf.
        var s = table([.werewolf, .werewolf, .hunter, .seer, .villager], options: WerewolfOptions(hunter: true))
        playNight(&s, [0: 2, 1: 2])
        XCTAssertEqual(s.lastDeaths, [2])
        s.apply(.proceed)
        XCTAssertEqual(s.phase, .hunter(2))
        s.apply(.hunterShoot(1))
        XCTAssertEqual(s.phase, .discussion)
    }

    func testWitchPotionsWorkOnce() {
        var s = table([.werewolf, .witch, .seer, .villager, .villager, .doctor], options: WerewolfOptions(witch: true))
        playNight(&s, [0: 3], witch: (true, 0))
        XCTAssertEqual(s.lastDeaths, [0], "victim healed, wolf poisoned")
        XCTAssertFalse(s.healLeft)
        XCTAssertFalse(s.poisonLeft)
        XCTAssertEqual(s.nightRole(1), .villager, "an empty-handed witch plays along like a villager")
        s.apply(.proceed)
        XCTAssertEqual(s.phase, .over(.village))
    }

    func testIgnoresActionsOutOfPhase() {
        var s = table()
        let before = s
        s.apply(.startVote)
        s.apply(.vote(1))
        XCTAssertEqual(s, before)
    }

    func testStateIsCodable() throws {
        var s = table()
        playNight(&s, [0: 3])
        let back = try JSONDecoder().decode(WerewolfState.self, from: JSONEncoder().encode(s))
        XCTAssertEqual(back, s)
    }
}
