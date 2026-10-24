import SwiftUI

struct KategoriKilatCoordinator: View {
    @Bindable var game: KategoriKilatGame
    @EnvironmentObject private var ads: Ads
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var names = PlayerNamesEditor.load(range: GameDefinition.find("kategorikilat").playerRange)
    private let def = GameDefinition.find("kategorikilat")
    private var accent: Color { def.accentColor }

    var body: some View {
        Group {
            switch game.m.phase {
            case .setup: setup.phaseTransition(reduceMotion)
            case .ready: ready.phaseTransition(reduceMotion)
            case .play: KategoriKilatPlayView(game: game).phaseTransition(reduceMotion)
            case .out: outView.phaseTransition(reduceMotion)
            case .roundEnd: roundEnd.phaseTransition(reduceMotion)
            case .result:
                ResultScreen(title: L("ROUNDS WON", "RONDE DIMENANGKAN"), accent: accent, rows: game.m.ranking,
                             onPlayAgain: { ads.afterGame { game.send(.backToSetup) } },
                             onExit: { ads.afterGame { game.send(.backToSetup); dismiss() } })
                .phaseTransition(reduceMotion)
            }
        }
        .animation(.spring(duration: 0.3), value: game.m.phase)
        .gameChrome {
            if game.m.phase == .setup { dismiss() } else { game.send(.backToSetup) }
        }
    }

    private var setup: some View {
        ScrollView {
            VStack(spacing: 20) {
                SetupHeader(game: def)
                RulesCard(lines: [
                    L("A category appears. Sit in a circle and pass the phone round.",
                      "Muncul satu kategori. Duduk melingkar dan oper HP-nya keliling."),
                    L("Say a new answer before your clock runs out, tap ✓ and pass it on.",
                      "Sebutkan jawaban baru sebelum waktumu habis, tap ✓ lalu oper."),
                    L("Repeat, stall or blank? The table taps ✗ and you're out.",
                      "Jawaban sama, kelamaan, atau blank? Tap ✗ dan kamu gugur."),
                    L("Last one standing wins the round.", "Yang bertahan terakhir menang ronde itu."),
                ], accent: accent)
                PlayerNamesEditor(range: def.playerRange, accent: accent, names: $names)
                ChoiceRow(title: L("SECONDS PER ANSWER", "DETIK PER JAWABAN"), options: [5, 8, 12],
                          label: { L("\($0) sec", "\($0) dtk") }, accent: accent, selection: $game.m.seconds)
                ChoiceRow(title: L("ROUNDS", "RONDE"), options: [3, 5, 7], label: { "\($0)" }, accent: accent, selection: $game.m.rounds)
                GlowButton(title: L("START GAME", "MULAI"), color: accent) {
                    game.send(.start(names: PlayerNamesEditor.finalize(names), category: game.nextCategory()))
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var ready: some View {
        VStack(spacing: 18) {
            Text(L("ROUND \(game.m.round + 1)/\(game.m.rounds)", "RONDE \(game.m.round + 1)/\(game.m.rounds)"))
                .font(HuddleFont.caption(12)).tracking(3).foregroundColor(HuddleColors.textMuted)
            Spacer()
            CategoryCard(text: game.m.category?.text ?? "")
            Text(L("\(game.m.names[game.m.current]) goes first", "\(game.m.names[game.m.current]) mulai duluan"))
                .font(HuddleFont.heading(20)).foregroundColor(HuddleColors.textPrimary)
            Text(L("Everyone in a circle. Ready?", "Semua duduk melingkar. Siap?"))
                .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary)
            Spacer()
            GlowButton(title: L("GO!", "MULAI!"), color: accent) { game.send(.go(at: Date())) }
                .padding(.horizontal, 4)
            Spacer().frame(height: 20)
        }
        .padding(20)
    }

    private var outView: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 64, weight: .bold)).foregroundColor(HuddleColors.danger)
                .accessibilityHidden(true)
            Text(L("\(game.m.names[game.m.lastOut ?? 0]) is out!", "\(game.m.names[game.m.lastOut ?? 0]) gugur!"))
                .font(HuddleFont.display(34)).foregroundColor(HuddleColors.danger).multilineTextAlignment(.center)
            Text(L("\(game.m.alive.count) players left · \(game.m.answers) answers so far",
                   "Sisa \(game.m.alive.count) pemain · sudah \(game.m.answers) jawaban"))
                .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary)
            CategoryCard(text: game.m.category?.text ?? "", compact: true)
            Spacer()
            GlowButton(title: L("NEXT: \(game.m.names[game.m.current].uppercased())", "LANJUT: \(game.m.names[game.m.current].uppercased())"),
                       color: accent) { game.send(.go(at: Date())) }
            Spacer().frame(height: 20)
        }
        .padding(20)
    }

    private var roundEnd: some View {
        let isLast = game.m.round + 1 >= game.m.rounds
        return ScrollView {
            VStack(spacing: 16) {
                TrophyArt(size: 90)
                WinnerTitle(text: L("\(game.m.names[game.m.roundWinner ?? 0]) wins the round!",
                                    "\(game.m.names[game.m.roundWinner ?? 0]) menang ronde ini!"))
                Text(L("\(game.m.answers) answers for “\(game.m.category?.text ?? "")”",
                       "\(game.m.answers) jawaban untuk “\(game.m.category?.text ?? "")”"))
                    .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary).multilineTextAlignment(.center)
                if let ex = game.m.category?.examples, !ex.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        SectionLabel(L("MORE IDEAS", "IDE LAIN"))
                        Text(ex.joined(separator: " · "))
                            .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textPrimary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(HuddleColors.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                ScoreBoard(rows: game.m.ranking, accent: accent)
                GlowButton(title: isLast ? L("SEE RESULTS", "LIHAT HASIL") : L("NEXT ROUND", "RONDE BERIKUTNYA"), color: accent) {
                    game.send(.nextRound(category: game.nextCategory()))
                }
            }
            .padding(20)
        }
        .overlay(alignment: .top) { ConfettiView(color: accent) }
    }
}

/// The round's category on a big card.
struct CategoryCard: View {
    let text: String
    var compact = false

    var body: some View {
        VStack(spacing: 6) {
            Text(L("CATEGORY", "KATEGORI")).font(HuddleFont.caption(12)).tracking(3).foregroundColor(.white.opacity(0.8))
            Text(text)
                .font(HuddleFont.display(compact ? 22 : 32))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
        }
        .padding(.vertical, compact ? 14 : 26).padding(.horizontal, 18)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 22).fill(HuddleColors.kategoriKilat))
        .background(RoundedRectangle(cornerRadius: 22).fill(.black.opacity(0.22)).offset(y: 4))
        .accessibilityElement(children: .combine)
    }
}

struct KategoriKilatPlayView: View {
    let game: KategoriKilatGame
    private let accent = HuddleColors.kategoriKilat

    var body: some View {
        VStack(spacing: 16) {
            CategoryCard(text: game.m.category?.text ?? "", compact: true)
            HStack(spacing: 6) {
                ForEach(game.m.names.indices, id: \.self) { i in
                    Circle()
                        .fill(i == game.m.current ? accent : (game.m.inRound[i] ? accent.opacity(0.3) : HuddleColors.cardBorder))
                        .frame(width: 10, height: 10)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(L("\(game.m.alive.count) players left", "Sisa \(game.m.alive.count) pemain"))
            Spacer()
            Text(L("YOUR TURN", "GILIRANMU")).font(HuddleFont.caption(12)).tracking(4).foregroundColor(HuddleColors.textMuted)
            Text(game.m.names[game.m.current])
                .font(HuddleFont.display(46)).foregroundColor(accent)
                .lineLimit(1).minimumScaleFactor(0.5)
                .id(game.m.answers)
                .transition(.scale.combined(with: .opacity))
            if let end = game.m.deadline {
                Countdown(end: end, total: Double(game.m.seconds), color: accent, size: 110) { game.send(.knockOut) }
            }
            Text(L("\(game.m.answers) answers", "\(game.m.answers) jawaban"))
                .font(HuddleFont.caption(13)).foregroundColor(HuddleColors.textMuted)
            Spacer()
            HStack(spacing: 12) {
                bigButton(symbol: "xmark", title: L("OUT", "GUGUR"), color: HuddleColors.danger) { game.send(.knockOut) }
                    .frame(maxWidth: 130)
                bigButton(symbol: "checkmark", title: L("GOT ONE", "BISA"), color: HuddleColors.success) {
                    withAnimation(.spring(duration: 0.25)) { game.send(.answered(at: Date())) }
                }
            }
            Spacer().frame(height: 10)
        }
        .padding(20)
    }

    private func bigButton(symbol: String, title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 30, weight: .heavy))
                Text(title).font(HuddleFont.display(18))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .background(RoundedRectangle(cornerRadius: 18).fill(color))
            .background(RoundedRectangle(cornerRadius: 18).fill(.black.opacity(0.22)).offset(y: 4))
        }
        .buttonStyle(GlowButtonStyle())
        .accessibilityLabel(title)
    }
}
