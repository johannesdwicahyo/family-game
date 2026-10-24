import SwiftUI

extension WerewolfRole {
    var title: String {
        switch self {
        case .villager: L("Villager", "Warga")
        case .werewolf: L("Werewolf", "Serigala")
        case .seer: L("Seer", "Peramal")
        case .doctor: L("Doctor", "Dokter")
        case .hunter: L("Hunter", "Pemburu")
        case .witch: L("Witch", "Penyihir")
        }
    }

    var power: String {
        switch self {
        case .villager: L("No powers, just sharp eyes and a loud voice. Sniff out the wolves by day.",
                          "Tanpa kekuatan, cuma modal mata jeli dan suara lantang. Endus serigalanya di siang hari.")
        case .werewolf: L("Each night, the pack picks someone to eat. By day, look innocent.",
                          "Tiap malam, kawanan memilih satu mangsa. Siangnya, pasang muka polos.")
        case .seer: L("Each night, peek at one player: werewolf or not?",
                      "Tiap malam, intip satu pemain: serigala atau bukan?")
        case .doctor: L("Each night, guard one player from the wolves (yourself too), never the same one two nights running.",
                        "Tiap malam, lindungi satu pemain dari serigala (boleh diri sendiri), tapi jangan orang yang sama dua malam berturut-turut.")
        case .hunter: L("If you go down, you take one player down with you.",
                        "Kalau kamu tersingkir, kamu boleh menyeret satu pemain ikut keluar.")
        case .witch: L("Two potions, once each: one saves the wolves' victim, one knocks a player out.",
                       "Dua ramuan, masing-masing sekali pakai: satu menyelamatkan mangsa serigala, satu menyingkirkan pemain.")
        }
    }

    var symbol: String {
        switch self {
        case .villager: "house.fill"
        case .werewolf: "pawprint.fill"
        case .seer: "eye.fill"
        case .doctor: "cross.case.fill"
        case .hunter: "scope"
        case .witch: "testtube.2"
        }
    }

    var color: Color { isWolf ? HuddleColors.danger : HuddleColors.werewolf }
}

struct WerewolfCoordinator: View {
    @Bindable var game: WerewolfGame
    @EnvironmentObject private var ads: Ads
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var names = PlayerNamesEditor.load(range: GameDefinition.find("werewolf").playerRange)
    private let def = GameDefinition.find("werewolf")
    private var accent: Color { def.accentColor }

    var body: some View {
        Group {
            if let s = game.state {
                switch s.phase {
                case .reveal, .night, .vote:
                    if !game.handed {
                        PassScreen(playerName: s.names[s.currentSeat ?? 0], accentColor: accent, subtitle: passLine(s)) {
                            game.handed = true
                        }
                        .phaseTransition(reduceMotion)
                    } else {
                        privateTurn(s).phaseTransition(reduceMotion)
                    }
                case .morning: morning(s).phaseTransition(reduceMotion)
                case .hunter(let h): hunter(s, h).phaseTransition(reduceMotion)
                case .discussion: discussion(s).phaseTransition(reduceMotion)
                case .tally: tally(s).phaseTransition(reduceMotion)
                case .eliminated(let seat): eliminated(s, seat).phaseTransition(reduceMotion)
                case .over(let team): WerewolfResultView(game: game, state: s, team: team, ads: ads) { dismiss() }
                    .phaseTransition(reduceMotion)
                }
            } else {
                setup.phaseTransition(reduceMotion)
            }
        }
        .animation(.spring(duration: 0.3), value: game.state?.phase)
        .animation(.spring(duration: 0.3), value: game.handed)
        .gameChrome {
            if game.state == nil { dismiss() } else { game.state = nil }
        }
    }

    @ViewBuilder private func privateTurn(_ s: WerewolfState) -> some View {
        switch s.phase {
        case .reveal: WerewolfRevealView(game: game, state: s)
        case .night: WerewolfNightView(game: game, state: s)
        default: vote(s)
        }
    }

    private func passLine(_ s: WerewolfState) -> String {
        switch s.phase {
        case .reveal: L("Secret role · hand the phone to", "Peran rahasia · serahkan HP ke")
        case .night: L("Night \(s.round) · hand the phone to", "Malam ke-\(s.round) · serahkan HP ke")
        default: L("Secret vote · hand the phone to", "Voting rahasia · serahkan HP ke")
        }
    }

    // MARK: Setup

    private var setup: some View {
        ScrollView {
            VStack(spacing: 20) {
                SetupHeader(game: def)
                RulesCard(lines: [
                    L("Pass the phone round: everyone secretly sees their role. A few of you are werewolves.",
                      "Oper HP-nya: tiap orang diam-diam melihat perannya. Beberapa dari kalian serigala."),
                    L("At night the phone goes round again. Everyone taps a name, so nobody can tell who did what.",
                      "Malamnya HP diputar lagi. Semua menekan satu nama, jadi tak ada yang tahu siapa berbuat apa."),
                    L("By day, argue, accuse and vote someone out. The village wins when the wolves are gone; the wolves win once they match the village.",
                      "Siangnya, berdebat, menuduh, lalu voting siapa yang keluar. Warga menang kalau serigala habis; serigala menang kalau jumlahnya sudah menyamai warga."),
                ], accent: accent)
                PlayerNamesEditor(range: def.playerRange, accent: accent, names: $names)
                roleSummary
                ChoiceRow(title: L("HUNTER", "PEMBURU"), options: [true, false], label: { $0 ? L("In", "Pakai") : L("Out", "Tanpa") },
                          accent: accent, selection: $game.options.hunter)
                ChoiceRow(title: L("WITCH", "PENYIHIR"), options: [true, false], label: { $0 ? L("In", "Pakai") : L("Out", "Tanpa") },
                          accent: accent, selection: $game.options.witch)
                ChoiceRow(title: L("WHEN SOMEONE'S OUT", "SAAT ADA YANG KELUAR"), options: [true, false],
                          label: { $0 ? L("Show role", "Buka peran") : L("Keep secret", "Rahasiakan") },
                          accent: accent, selection: $game.options.revealRoles)
                ChoiceRow(title: L("DAY VOTE", "VOTING SIANG"), options: [true, false],
                          label: { $0 ? L("Secret", "Rahasia") : L("Out loud", "Terbuka") },
                          accent: accent, selection: $game.options.secretVote)
                ChoiceRow(title: L("TALKING TIME", "WAKTU DEBAT"), options: [2, 3, 5], label: { L("\($0) min", "\($0) mnt") },
                          accent: accent, selection: $game.minutes)
                GlowButton(title: L("START GAME", "MULAI"), color: accent) {
                    game.start(names: PlayerNamesEditor.finalize(names))
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    /// Which roles are in play for the current table, with what each does.
    private var roleSummary: some View {
        let roles = WerewolfState.roles(players: max(names.count, WerewolfState.playerRange.lowerBound), options: game.options)
        let counts = WerewolfRole.allCases.compactMap { r -> (WerewolfRole, Int)? in
            let n = roles.filter { $0 == r }.count
            return n > 0 ? (r, n) : nil
        }
        return VStack(alignment: .leading, spacing: 10) {
            SectionLabel(L("ROLES IN THIS GAME", "PERAN DI GAME INI"))
            ForEach(counts, id: \.0) { role, n in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: role.symbol)
                        .font(.system(size: 16, weight: .bold)).foregroundColor(role.color)
                        .frame(width: 30, height: 30).background(role.color.opacity(0.12)).clipShape(Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(n > 1 ? "\(role.title) ×\(n)" : role.title)
                            .font(HuddleFont.heading(15)).foregroundColor(HuddleColors.textPrimary)
                        Text(role.power).font(HuddleFont.body(13)).foregroundColor(HuddleColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HuddleColors.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: Morning

    private func morning(_ s: WerewolfState) -> some View {
        WerewolfAnnouncement(
            kicker: L("MORNING \(s.round)", "PAGI KE-\(s.round)"),
            title: s.lastDeaths.isEmpty ? L("Everyone woke up.", "Semua bangun dengan selamat.")
                                        : L("The village lost someone.", "Desa kehilangan warga."),
            line: s.lastDeaths.isEmpty
                ? L("The night was quiet. Too quiet. Somebody here is lying.", "Malamnya sepi. Terlalu sepi. Ada yang sedang berbohong di sini.")
                : L("The rooster crows, and not everyone answers.", "Ayam berkokok, tapi tidak semua menyahut."),
            fallen: s.lastDeaths, state: s, accent: accent,
            button: L("CONTINUE", "LANJUT")) { game.send(.proceed) }
    }

    // MARK: Hunter

    private func hunter(_ s: WerewolfState, _ h: Int) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: WerewolfRole.hunter.symbol).font(.system(size: 44, weight: .bold)).foregroundColor(accent)
                    .padding(.top, 20).accessibilityHidden(true)
                Text(L("\(s.names[h]) was the Hunter!", "\(s.names[h]) ternyata Pemburu!"))
                    .font(HuddleFont.display(28)).foregroundColor(HuddleColors.textPrimary).multilineTextAlignment(.center)
                Text(L("One last move: who goes down with you?", "Satu langkah terakhir: siapa yang kamu seret keluar?"))
                    .font(HuddleFont.body(16)).foregroundColor(HuddleColors.textSecondary).multilineTextAlignment(.center)
                WerewolfNameList(names: s.names, seats: s.living, accent: accent) { game.send(.hunterShoot($0)) }
            }
            .padding(20)
        }
    }

    // MARK: Day

    private func discussion(_ s: WerewolfState) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(L("DAY \(s.round)", "SIANG KE-\(s.round)")).font(HuddleFont.caption(12)).tracking(3).foregroundColor(HuddleColors.textMuted)
                if let end = game.deadline {
                    Countdown(end: end, total: Double(game.minutes * 60), color: accent, size: 110, showSeconds: false) {
                        game.send(.startVote)
                    }
                    .overlay {
                        TimelineView(.periodic(from: .now, by: 1)) { ctx in
                            let left = max(0, Int(end.timeIntervalSince(ctx.date).rounded(.up)))
                            Text(String(format: "%d:%02d", left / 60, left % 60))
                                .font(HuddleFont.display(28)).monospacedDigit()
                                .foregroundColor(left <= 30 ? HuddleColors.danger : HuddleColors.textPrimary)
                        }
                    }
                }
                Text(L("Who's been acting strange? Make your case, then vote.", "Siapa yang gelagatnya aneh? Utarakan tuduhanmu, lalu voting."))
                    .font(HuddleFont.body(16)).foregroundColor(HuddleColors.textSecondary).multilineTextAlignment(.center)
                SectionLabel(L("STILL IN · \(s.living.count)", "MASIH HIDUP · \(s.living.count)"))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                    ForEach(s.names.indices, id: \.self) { i in
                        Text(s.names[i])
                            .font(HuddleFont.heading(15))
                            .strikethrough(!s.alive[i])
                            .foregroundColor(s.alive[i] ? HuddleColors.textPrimary : HuddleColors.textMuted)
                            .lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(s.alive[i] ? HuddleColors.cardBackground : HuddleColors.cardBorder.opacity(0.4))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .accessibilityLabel(s.alive[i] ? s.names[i] : L("\(s.names[i]), out", "\(s.names[i]), sudah keluar"))
                    }
                }
                GlowButton(title: L("VOTE NOW", "VOTING SEKARANG"), color: accent) { game.send(.startVote) }
            }
            .padding(20)
        }
    }

    private func vote(_ s: WerewolfState) -> some View {
        let me = s.currentSeat ?? 0
        return ScrollView {
            VStack(spacing: 14) {
                Text(L("Who's a werewolf?", "Siapa serigalanya?"))
                    .font(HuddleFont.display(28)).foregroundColor(accent).padding(.top, 20)
                Text(L("\(s.names[me]), vote in secret", "\(s.names[me]), pilih diam-diam"))
                    .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textMuted)
                WerewolfNameList(names: s.names, seats: s.living.filter { $0 != me }, accent: accent) { game.send(.vote($0)) }
            }
            .padding(20)
        }
    }

    private func tally(_ s: WerewolfState) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                Text(L("Vote out loud", "Voting terbuka"))
                    .font(HuddleFont.display(28)).foregroundColor(accent).padding(.top, 20)
                Text(L("On three, everyone points at a suspect. Tap whoever got the most fingers.",
                       "Dalam hitungan tiga, semua menunjuk tersangka. Tap yang paling banyak ditunjuk."))
                    .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary).multilineTextAlignment(.center)
                WerewolfNameList(names: s.names, seats: s.living, accent: accent) { game.send(.tally($0)) }
                Button(L("It's a tie — nobody leaves", "Seri — tidak ada yang keluar")) { game.send(.tally(nil)) }
                    .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary).padding(.top, 4)
            }
            .padding(20)
        }
    }

    private func eliminated(_ s: WerewolfState, _ seat: Int?) -> some View {
        WerewolfAnnouncement(
            kicker: L("THE VOTE", "HASIL VOTING"),
            title: seat.map { L("\(s.names[$0]) is out.", "\(s.names[$0]) keluar.") } ?? L("A tie. Nobody leaves.", "Seri. Tidak ada yang keluar."),
            line: seat == nil ? L("The village can't agree. The wolves are thrilled.", "Warga tak sepakat. Serigala senang bukan main.")
                              : L("The village has spoken.", "Warga sudah memutuskan."),
            fallen: seat.map { [$0] } ?? [], state: s, accent: accent,
            button: L("CONTINUE", "LANJUT")) { game.send(.proceed) }
    }
}

/// Morning news and day results: who fell, with their role when the table chose to show it.
struct WerewolfAnnouncement: View {
    let kicker: String
    let title: String
    let line: String
    let fallen: [Int]
    let state: WerewolfState
    let accent: Color
    let button: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: fallen.isEmpty ? "sun.max.fill" : "moon.zzz.fill")
                .font(.system(size: 48, weight: .bold)).foregroundColor(fallen.isEmpty ? HuddleColors.gold : accent)
                .accessibilityHidden(true)
            Text(kicker).font(HuddleFont.caption(12)).tracking(3).foregroundColor(HuddleColors.textMuted)
            Text(title).font(HuddleFont.display(32)).foregroundColor(HuddleColors.textPrimary)
                .multilineTextAlignment(.center).minimumScaleFactor(0.6).padding(.horizontal, 20)
            Text(line).font(HuddleFont.body(16)).foregroundColor(HuddleColors.textSecondary)
                .multilineTextAlignment(.center).padding(.horizontal, 28)
            ForEach(fallen, id: \.self) { d in
                HStack(spacing: 12) {
                    Text(state.names[d]).font(HuddleFont.heading(20)).foregroundColor(HuddleColors.textPrimary)
                    Spacer()
                    if state.options.revealRoles {
                        Label(state.roles[d].title, systemImage: state.roles[d].symbol)
                            .font(HuddleFont.heading(15)).foregroundColor(state.roles[d].color)
                    }
                }
                .padding(14).background(HuddleColors.cardBackground).clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 24)
            }
            Spacer()
            GlowButton(title: button, color: accent, action: action).padding(.horizontal, 24)
            Spacer().frame(height: 30)
        }
    }
}

/// A column of tappable names.
struct WerewolfNameList: View {
    let names: [String]
    let seats: [Int]
    let accent: Color
    var selected: Int? = nil
    let onPick: (Int) -> Void

    var body: some View {
        VStack(spacing: 10) {
            ForEach(seats, id: \.self) { i in
                let on = selected == i
                Button {
                    Feedback.tap()
                    onPick(i)
                } label: {
                    Text(names[i])
                        .font(HuddleFont.heading(18)).foregroundColor(on ? accent.onFill : HuddleColors.textPrimary)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(on ? accent : HuddleColors.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(accent.opacity(0.4), lineWidth: 1))
                }
                .buttonStyle(GlowButtonStyle())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

struct WerewolfRevealView: View {
    let game: WerewolfGame
    let state: WerewolfState
    private let accent = HuddleColors.werewolf

    var body: some View {
        let me = state.currentSeat ?? 0
        let role = state.roles[me]
        VStack(spacing: 18) {
            Spacer()
            Text(state.names[me]).font(HuddleFont.display(30)).foregroundColor(HuddleColors.textPrimary)
            if game.shown {
                Image(systemName: role.symbol).font(.system(size: 56, weight: .bold)).foregroundColor(role.color)
                    .frame(width: 110, height: 110).background(role.color.opacity(0.12)).clipShape(Circle())
                    .accessibilityHidden(true)
                Text(L("YOU ARE", "KAMU ADALAH")).font(HuddleFont.caption(12)).tracking(3).foregroundColor(HuddleColors.textMuted)
                Text(role.title.uppercased()).font(HuddleFont.display(36)).foregroundColor(role.color)
                Text(role.power).font(HuddleFont.body(16)).foregroundColor(HuddleColors.textSecondary)
                    .multilineTextAlignment(.center).padding(.horizontal, 28)
                if role.isWolf {
                    let pack = state.wolves.filter { $0 != me }.map { state.names[$0] }
                    Text(pack.isEmpty ? L("You hunt alone.", "Kamu berburu sendirian.")
                                      : L("Your pack: ", "Kawananmu: ") + pack.joined(separator: ", "))
                        .font(HuddleFont.heading(16)).foregroundColor(HuddleColors.danger)
                }
                Spacer()
                GlowButton(title: L("HIDE & PASS ON", "TUTUP & OPER"), color: accent) { game.send(.seenRole) }
                    .padding(.horizontal, 24)
            } else {
                Text(L("Only you should look!", "Cuma kamu yang boleh lihat!"))
                    .font(HuddleFont.body(16)).foregroundColor(HuddleColors.textMuted)
                Spacer()
                GlowButton(title: L("SHOW MY ROLE", "LIHAT PERANKU"), color: accent) {
                    Feedback.play(.reveal)
                    withAnimation(.spring(duration: 0.3)) { game.shown = true }
                }
                .padding(.horizontal, 24)
            }
            Spacer().frame(height: 30)
        }
    }
}

/// Everyone's night turn has the same shape: tap a name, confirm, see a short note, pass on.
/// That way nobody can tell the wolves from the villagers by how long they took.
struct WerewolfNightView: View {
    @Bindable var game: WerewolfGame
    let state: WerewolfState
    private let accent = HuddleColors.werewolf

    var body: some View {
        let me = state.currentSeat ?? 0
        let role = state.nightRole(me)
        ScrollView {
            VStack(spacing: 14) {
                Text(L("NIGHT \(state.round) · \(state.names[me].uppercased())", "MALAM KE-\(state.round) · \(state.names[me].uppercased())"))
                    .font(HuddleFont.caption(12)).tracking(3).foregroundColor(HuddleColors.textMuted).padding(.top, 12)
                Label(role.title, systemImage: role.symbol)
                    .font(HuddleFont.heading(17)).foregroundColor(role.color)
                if game.shown { afterPick(role, me) } else { choose(role, me) }
            }
            .padding(20)
        }
    }

    @ViewBuilder private func choose(_ role: WerewolfRole, _ me: Int) -> some View {
        Text(prompt(role)).font(HuddleFont.display(26)).foregroundColor(HuddleColors.textPrimary).multilineTextAlignment(.center)
        Text(hint(role, me)).font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary).multilineTextAlignment(.center)
        if role == .witch {
            if state.healLeft {
                ChoiceRow(title: L("HEALING POTION", "RAMUAN PENYEMBUH"), options: [false, true],
                          label: { $0 ? L("Save the victim", "Selamatkan mangsa") : L("Keep it", "Simpan") },
                          accent: accent, selection: $game.heal)
            }
            if state.poisonLeft { SectionLabel(L("POISON SOMEONE?", "RACUNI SESEORANG?")) }
        }
        if role != .witch || state.poisonLeft {
            WerewolfNameList(names: state.names, seats: state.nightTargets(for: me), accent: accent, selected: game.pick) { game.pick = $0 }
        }
        if role == .witch {
            Button(state.poisonLeft ? L("Poison nobody", "Tidak meracuni siapa pun") : L("Done", "Selesai")) { game.pick = nil; confirm() }
                .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary)
        }
        if game.pick != nil {
            GlowButton(title: L("CONFIRM", "YAKIN"), color: accent) { confirm() }
        }
    }

    private func confirm() {
        Feedback.play(.reveal)
        withAnimation(.spring(duration: 0.3)) { game.shown = true }
    }

    @ViewBuilder private func afterPick(_ role: WerewolfRole, _ me: Int) -> some View {
        Spacer().frame(height: 30)
        if role == .seer, let t = game.pick {
            let wolf = state.roles[t].isWolf
            Image(systemName: wolf ? "pawprint.fill" : "checkmark.seal.fill")
                .font(.system(size: 56, weight: .bold)).foregroundColor(wolf ? HuddleColors.danger : HuddleColors.success)
                .accessibilityHidden(true)
            Text(wolf ? L("\(state.names[t]) IS a werewolf.", "\(state.names[t]) ADALAH serigala.")
                      : L("\(state.names[t]) is not a werewolf.", "\(state.names[t]) bukan serigala."))
                .font(HuddleFont.display(28)).foregroundColor(wolf ? HuddleColors.danger : HuddleColors.success)
                .multilineTextAlignment(.center)
            Text(L("Use it wisely. Seers who shout too early don't last.", "Gunakan dengan bijak. Peramal yang terlalu cepat buka mulut biasanya tak bertahan lama."))
                .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary).multilineTextAlignment(.center)
        } else {
            Image(systemName: "moon.stars.fill").font(.system(size: 56, weight: .bold)).foregroundColor(accent).accessibilityHidden(true)
            Text(L("Done.", "Beres.")).font(HuddleFont.display(30)).foregroundColor(HuddleColors.textPrimary)
            Text(note(role)).font(HuddleFont.body(16)).foregroundColor(HuddleColors.textSecondary).multilineTextAlignment(.center)
        }
        Spacer().frame(height: 30)
        GlowButton(title: L("HIDE & PASS ON", "TUTUP & OPER"), color: accent) {
            game.send(role == .witch ? .witch(heal: game.heal, poison: game.pick) : .nightPick(game.pick))
        }
    }

    private func prompt(_ role: WerewolfRole) -> String {
        switch role {
        case .werewolf: L("Who's for dinner?", "Siapa santapan malam ini?")
        case .seer: L("Whose secret do you peek at?", "Rahasia siapa yang mau kamu intip?")
        case .doctor: L("Who do you guard tonight?", "Siapa yang kamu jaga malam ini?")
        case .witch: L("Stir your potions.", "Racik ramuanmu.")
        case .villager, .hunter: L("Who do you suspect?", "Siapa yang kamu curigai?")
        }
    }

    private func hint(_ role: WerewolfRole, _ me: Int) -> String {
        switch role {
        case .werewolf:
            let pack = state.wolves.filter { $0 != me && state.alive[$0] }
            let picks = state.night.wolfPicks.map { state.names[$0] }
            if pack.isEmpty { return L("You hunt alone tonight.", "Malam ini kamu berburu sendirian.") }
            return picks.isEmpty ? L("Your pack picks after you. Most picks wins.", "Kawananmu memilih setelah kamu. Pilihan terbanyak yang jadi.")
                                 : L("Pack's picks so far: ", "Pilihan kawanan sejauh ini: ") + picks.joined(separator: ", ")
        case .seer: return L("You'll see if they're a werewolf.", "Kamu akan tahu apakah dia serigala.")
        case .doctor:
            return state.lastProtected.map { L("Not \(state.names[$0]) again: you guarded them last night.", "Bukan \(state.names[$0]) lagi: semalam sudah kamu jaga.") }
                ?? L("You may pick yourself.", "Boleh pilih diri sendiri.")
        case .witch:
            return L("You won't know who the wolves chose. Each potion works once.", "Kamu tidak tahu siapa mangsa serigala. Tiap ramuan cuma sekali pakai.")
        case .villager, .hunter:
            return L("Just a hunch: it keeps everyone's turn the same, so nobody can tell roles apart.",
                     "Cuma firasat: biar giliran semua orang sama, jadi tak ada yang bisa menebak peran.")
        }
    }

    private func note(_ role: WerewolfRole) -> String {
        switch role {
        case .werewolf: L("Wipe that grin off your face before you pass the phone.", "Hapus senyum liciknya sebelum oper HP.")
        case .doctor: L("Your patient doesn't know. Keep it that way.", "Pasienmu tidak tahu. Biarkan begitu.")
        case .witch: L("The cauldron bubbles quietly.", "Kualinya berbuih pelan-pelan.")
        default: L("Noted. Now act natural.", "Dicatat. Sekarang bersikap biasa saja.")
        }
    }
}

struct WerewolfResultView: View {
    let game: WerewolfGame
    let state: WerewolfState
    let team: WerewolfTeam
    let ads: Ads
    let onExit: () -> Void
    @State private var showLog = false

    private let accent = HuddleColors.werewolf

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if team == .village { TrophyArt(size: 110) } else {
                    Image(systemName: "pawprint.fill").font(.system(size: 64, weight: .bold)).foregroundColor(HuddleColors.danger)
                        .frame(width: 110, height: 110).accessibilityHidden(true)
                }
                WinnerTitle(text: team == .village ? L("The village wins!", "Warga menang!") : L("The werewolves win!", "Serigala menang!"))
                Text(team == .village ? L("Every last wolf has been found. Sleep tight.", "Semua serigala sudah ketahuan. Selamat tidur nyenyak.")
                                      : L("The pack now rules the village. Nobody sleeps tonight.", "Kawanan serigala kini menguasai desa. Malam ini tak ada yang bisa tidur."))
                    .font(HuddleFont.body(16)).foregroundColor(HuddleColors.textSecondary).multilineTextAlignment(.center)
                SectionLabel(L("WHO WAS WHO", "SIAPA SEBENARNYA"))
                VStack(spacing: 8) {
                    ForEach(state.names.indices, id: \.self) { i in
                        HStack(spacing: 12) {
                            Image(systemName: state.roles[i].symbol).foregroundColor(state.roles[i].color).frame(width: 24)
                                .accessibilityHidden(true)
                            Text(state.names[i]).font(HuddleFont.heading(16))
                                .foregroundColor(state.alive[i] ? HuddleColors.textPrimary : HuddleColors.textMuted)
                            Spacer()
                            Text(state.roles[i].title).font(HuddleFont.caption(13)).foregroundColor(state.roles[i].color)
                        }
                        .padding(12).background(HuddleColors.cardBackground).clipShape(RoundedRectangle(cornerRadius: 12))
                        .accessibilityElement(children: .combine)
                    }
                }
                DisclosureGroup(isExpanded: $showLog) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(state.log.enumerated()), id: \.offset) { _, e in
                            Text(Self.describe(e, state))
                                .font(HuddleFont.body(14)).foregroundColor(HuddleColors.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 8)
                } label: {
                    Text(L("MODERATOR LOG", "CATATAN MODERATOR")).font(HuddleFont.caption(12)).tracking(3).foregroundColor(HuddleColors.textMuted)
                }
                .tint(accent)
                .padding(14).background(HuddleColors.cardBackground).clipShape(RoundedRectangle(cornerRadius: 12))
                GlowButton(title: L("PLAY AGAIN", "MAIN LAGI"), color: accent) {
                    ads.afterGame { game.start(names: state.names) }
                }
                Button(L("Back to games", "Kembali ke daftar game")) {
                    ads.afterGame { game.state = nil; onExit() }
                }
                .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary)
            }
            .padding(20)
        }
        .overlay(alignment: .top) { if team == .village { ConfettiView(color: HuddleColors.success) } }
    }

    static func describe(_ e: WerewolfEvent, _ s: WerewolfState) -> String {
        let n = { (i: Int) in s.names[i] }
        switch e {
        case .wolvesChose(let r, let t):
            return t.map { L("Night \(r): the wolves went for \(n($0)).", "Malam \(r): serigala mengincar \(n($0)).") }
                ?? L("Night \(r): the wolves couldn't choose.", "Malam \(r): serigala tak memilih siapa pun.")
        case .protected(let r, let p): return L("Night \(r): the doctor guarded \(n(p)).", "Malam \(r): dokter menjaga \(n(p)).")
        case .checked(let r, let p, let w):
            return w ? L("Night \(r): the seer caught \(n(p)), a werewolf.", "Malam \(r): peramal memergoki \(n(p)), serigala.")
                     : L("Night \(r): the seer checked \(n(p)): innocent.", "Malam \(r): peramal mengintip \(n(p)): bukan serigala.")
        case .healed(let r): return L("Night \(r): the witch used her healing potion.", "Malam \(r): penyihir memakai ramuan penyembuh.")
        case .poisoned(let r, let p): return L("Night \(r): the witch poisoned \(n(p)).", "Malam \(r): penyihir meracuni \(n(p)).")
        case .diedAtNight(let r, let p): return L("Morning \(r): \(n(p)) didn't wake up (\(s.roles[p].title)).", "Pagi \(r): \(n(p)) tidak bangun lagi (\(s.roles[p].title)).")
        case .quietNight(let r): return L("Morning \(r): nobody died.", "Pagi \(r): tidak ada korban.")
        case .hunterShot(let r, let h, let t): return L("Round \(r): hunter \(n(h)) took \(n(t)) down (\(s.roles[t].title)).", "Ronde \(r): pemburu \(n(h)) menyeret \(n(t)) (\(s.roles[t].title)).")
        case .votedOut(let r, let p): return L("Day \(r): the village voted out \(n(p)) (\(s.roles[p].title)).", "Siang \(r): warga mengeluarkan \(n(p)) (\(s.roles[p].title)).")
        case .noElimination(let r): return L("Day \(r): a tie, nobody left.", "Siang \(r): seri, tidak ada yang keluar.")
        }
    }
}
