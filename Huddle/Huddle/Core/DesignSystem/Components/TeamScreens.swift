import SwiftUI

private struct TeamCardFile<Card: TeamCard>: Codable { let cards: [Card] }

/// Screen-side state for a team guessing game: setup choices, the turn clock, sounds and
/// no-repeat card picking. The rules are in `TeamPlay`.
@MainActor @Observable final class TeamGame<Card: TeamCard> {
    let id: String
    var teamCount = 2
    var seconds = 60
    var target = 20
    /// Chosen themes; empty means all.
    var themes: Set<String> = []
    var play: TeamPlay<Card>?
    var deadline: Date?
    private let buzzPenalty: Int

    init(id: String, buzzPenalty: Int = 0) {
        self.id = id
        self.buzzPenalty = buzzPenalty
    }

    static func load(language: String = Lang.code) -> [Card] {
        Bundled.load(TeamCardFile<Card>.self, Card.file, language: language)?.cards ?? []
    }

    /// Themes in the order they first appear in the file.
    static func allThemes(language: String = Lang.code) -> [String] {
        var seen = Set<String>()
        return load(language: language).map(\.theme).filter { seen.insert($0).inserted }
    }

    func start(names: [String]) {
        play = TeamPlay(names: names, teamCount: teamCount, target: target, buzzPenalty: buzzPenalty)
        deadline = nil
        refill()
    }

    func send(_ action: TeamPlay<Card>.Action) {
        guard var p = play else { return }
        p.apply(action)
        play = p
        refill()
        switch action {
        case .begin:
            deadline = Date().addingTimeInterval(Double(seconds))
            Feedback.play(.start)
        case .correct: Feedback.success()
        case .skip: Feedback.play(.wrong)
        case .buzz: Feedback.error()
        case .timeUp:
            deadline = nil
            Feedback.error()
        case .next: if p.phase == .over { Feedback.win() }
        }
    }

    private func refill() {
        guard let p = play, p.needsCards else { return }
        let pool = Self.load().filter { themes.isEmpty || themes.contains($0.theme) }
        play?.add(Recent.pick(30, from: pool, key: "\(id)_\(Lang.code)", id: \.word))
    }

    func teamName(_ t: Int) -> String { L("Team \(t + 1)", "Tim \(t + 1)") }

    func members(_ t: Int) -> String {
        guard let p = play else { return "" }
        return p.teams[t].map { p.names[$0] }.joined(separator: " · ")
    }

    var ranking: [(name: String, points: Int, detail: String?)] {
        guard let p = play else { return [] }
        return p.ranking.map { (teamName($0), p.scores[$0], members($0)) }
    }
}

/// Setup rows shared by the team games: teams, themes, turn length, target score.
struct TeamSetupOptions<Card: TeamCard>: View {
    @Bindable var game: TeamGame<Card>
    let players: Int
    let accent: Color

    var body: some View {
        let maxTeams = max(2, min(4, players / 2))
        VStack(spacing: 20) {
            ChoiceRow(title: L("TEAMS", "JUMLAH TIM"), options: Array(2...maxTeams), label: { "\($0)" },
                      accent: accent, selection: $game.teamCount)
            ThemePicker(themes: TeamGame<Card>.allThemes(), selection: $game.themes, accent: accent)
            ChoiceRow(title: L("TURN LENGTH", "WAKTU PER GILIRAN"), options: [30, 60, 90], label: { L("\($0) sec", "\($0) dtk") },
                      accent: accent, selection: $game.seconds)
            ChoiceRow(title: L("PLAY TO", "SKOR TARGET"), options: [10, 20, 30], label: { L("\($0) pts", "\($0) poin") },
                      accent: accent, selection: $game.target)
        }
        .onChange(of: players) { _, _ in game.teamCount = min(game.teamCount, maxTeams) }
    }
}

/// Wrapping theme chips; none selected means every theme.
struct ThemePicker: View {
    let themes: [String]
    @Binding var selection: Set<String>
    let accent: Color

    var body: some View {
        VStack(spacing: 8) {
            SectionLabel(L("THEMES", "TEMA"))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                chip(L("All", "Semua"), on: selection.isEmpty) { selection = [] }
                ForEach(themes, id: \.self) { t in
                    chip(t, on: selection.contains(t)) {
                        if selection.contains(t) { selection.remove(t) } else { selection.insert(t) }
                        if selection.count == themes.count { selection = [] }
                    }
                }
            }
        }
    }

    private func chip(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.tap()
            action()
        } label: {
            Text(title)
                .font(HuddleFont.heading(14)).lineLimit(1).minimumScaleFactor(0.7)
                .foregroundColor(on ? accent.onFill : HuddleColors.textSecondary)
                .frame(maxWidth: .infinity).padding(.vertical, 11).padding(.horizontal, 6)
                .background(on ? accent.fillTone : HuddleColors.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? accent.fillTone : HuddleColors.cardBorder, lineWidth: 1))
        }
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// "Team 2's turn": who performs, the scores so far, and the start button.
struct TeamReadyView<Card: TeamCard>: View {
    let game: TeamGame<Card>
    let accent: Color
    /// e.g. "Mia describes" / "Mia acts".
    let role: (String) -> String
    let tip: String

    var body: some View {
        if let p = game.play {
            ScrollView {
                VStack(spacing: 16) {
                    Text(L("UP NEXT", "GILIRAN")).font(HuddleFont.caption(12)).tracking(4).foregroundColor(HuddleColors.textMuted)
                        .padding(.top, 24)
                    Text(game.teamName(p.team)).font(HuddleFont.display(42)).foregroundColor(accent)
                    Text(role(p.names[p.performer])).font(HuddleFont.heading(22)).foregroundColor(HuddleColors.textPrimary)
                        .multilineTextAlignment(.center)
                    Text(tip).font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary)
                        .multilineTextAlignment(.center).padding(.horizontal, 12)
                    GlowButton(title: L("START TURN", "MULAI GILIRAN"), color: accent) { game.send(.begin) }
                        .padding(.vertical, 8)
                    SectionLabel(L("SCORES · FIRST TO \(p.target)", "SKOR · TARGET \(p.target)"))
                    ScoreBoard(rows: game.ranking, accent: accent)
                }
                .padding(20)
            }
        }
    }
}

/// The clock, team and turn score along the top of a playing screen.
struct TeamTurnBar<Card: TeamCard>: View {
    let game: TeamGame<Card>
    let accent: Color

    var body: some View {
        if let p = game.play {
            HStack {
                if let end = game.deadline {
                    Countdown(end: end, total: Double(game.seconds), color: accent, size: 64) { game.send(.timeUp) }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(game.teamName(p.team) + " · " + p.names[p.performer])
                        .font(HuddleFont.caption(12)).foregroundColor(HuddleColors.textMuted)
                    HStack(spacing: 4) {
                        Text("\(p.turnPoints)").font(HuddleFont.display(28)).foregroundColor(accent)
                        Text(L("this turn", "giliran ini")).font(HuddleFont.caption(11)).foregroundColor(HuddleColors.textMuted)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// A big answer button for the playing screens.
struct TeamMarkButton: View {
    let title: String
    let symbol: String
    let fill: Color
    var text: Color = .white
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 22, weight: .bold)).accessibilityHidden(true)
                Text(title).font(HuddleFont.heading(16)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundColor(text)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(GlowButtonStyle())
    }
}

/// End of a turn: points, the cards that came up, and on to the next team.
struct TeamSummaryView<Card: TeamCard>: View {
    let game: TeamGame<Card>
    let accent: Color

    var body: some View {
        if let p = game.play {
            ScrollView {
                VStack(spacing: 14) {
                    Text(L("TIME'S UP!", "WAKTU HABIS!")).font(HuddleFont.display(34)).foregroundColor(HuddleColors.danger)
                        .padding(.top, 16)
                    Text(L("\(game.teamName(p.team)) scores \(p.turnPoints)", "\(game.teamName(p.team)) dapat \(p.turnPoints) poin"))
                        .font(HuddleFont.heading(20)).foregroundColor(HuddleColors.textPrimary)
                    VStack(spacing: 0) {
                        ForEach(Array(p.turn.enumerated()), id: \.offset) { _, played in
                            HStack {
                                Text(played.card.word).font(HuddleFont.body(16))
                                    .foregroundColor(played.mark == .correct ? HuddleColors.textPrimary : HuddleColors.textMuted)
                                Spacer()
                                Image(systemName: played.mark == .correct ? "checkmark.circle.fill" : played.mark == .skip ? "forward.fill" : "nosign")
                                    .foregroundColor(played.mark == .correct ? HuddleColors.success : played.mark == .skip ? HuddleColors.warning : HuddleColors.danger)
                                    .accessibilityLabel(played.mark == .correct ? L("correct", "benar") : played.mark == .skip ? L("skipped", "dilewati") : L("forbidden word", "kata terlarang"))
                            }
                            .padding(.vertical, 10).padding(.horizontal, 14)
                            Divider()
                        }
                        if p.turn.isEmpty {
                            Text(L("No cards this turn.", "Tidak ada kartu di giliran ini.")).font(HuddleFont.body(15))
                                .foregroundColor(HuddleColors.textMuted).padding(14)
                        }
                    }
                    .background(HuddleColors.cardBackground).clipShape(RoundedRectangle(cornerRadius: 14))
                    SectionLabel(L("SCORES · FIRST TO \(p.target)", "SKOR · TARGET \(p.target)"))
                    ScoreBoard(rows: game.ranking, accent: accent)
                    GlowButton(title: p.endsAfterThisTurn ? L("SEE RESULTS", "LIHAT HASIL") : L("NEXT TEAM", "TIM BERIKUTNYA"), color: accent) {
                        game.send(.next)
                    }
                }
                .padding(20)
            }
        }
    }
}
