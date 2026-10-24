import SwiftUI

struct TruthOrDareCoordinator: View {
    @Bindable var game: TruthOrDareGame
    @EnvironmentObject private var ads: Ads
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var names = PlayerNamesEditor.load(range: GameDefinition.find("truthordare").playerRange)
    private let def = GameDefinition.find("truthordare")
    private var accent: Color { def.accentColor }
    private var m: TruthOrDareModel { game.m }

    var body: some View {
        Group {
            switch m.phase {
            case .setup: setup.phaseTransition(reduceMotion)
            case .choose: choose.phaseTransition(reduceMotion)
            case .card: cardView.phaseTransition(reduceMotion)
            case .result:
                ResultScreen(title: L("BRAVEST PLAYERS", "PALING BERANI"), accent: accent, rows: ranking,
                             extra: AnyView(Text(L("Truth 1 point · Dare 2 points", "Jujur 1 poin · Tantangan 2 poin"))
                                .font(HuddleFont.caption(13)).foregroundColor(HuddleColors.textMuted)),
                             onPlayAgain: { ads.afterGame { game.send(.backToSetup) } },
                             onExit: { ads.afterGame { game.send(.backToSetup); dismiss() } })
                .phaseTransition(reduceMotion)
            }
        }
        .animation(.spring(duration: 0.3), value: m.phase)
        .gameChrome {
            if m.phase == .setup { dismiss() } else { game.send(.backToSetup) }
        }
    }

    private var ranking: [(name: String, points: Int, detail: String?)] {
        m.ranking.map { row in
            let i = m.names.firstIndex(of: row.name) ?? 0
            return (row.name, row.points, L("\(m.truths[i]) truth\(m.truths[i] == 1 ? "" : "s") · \(m.dares[i]) dare\(m.dares[i] == 1 ? "" : "s")", "\(m.truths[i]) jujur · \(m.dares[i]) tantangan"))
        }
    }

    // MARK: Setup

    private var setup: some View {
        ScrollView {
            VStack(spacing: 20) {
                SetupHeader(game: def)
                RulesCard(lines: [
                    L("On your turn, pick Truth or Dare. Answer honestly, or do the dare.",
                      "Di giliranmu, pilih Jujur atau Tantangan. Jawab jujur, atau lakukan tantangannya."),
                    L("Don't like the card? Swap it, if you have skips left.",
                      "Nggak cocok sama kartunya? Ganti, selama jatah lewatimu masih ada."),
                    L("Truth 1 point, dare 2. Everything is safe to do right where you are.",
                      "Jujur 1 poin, tantangan 2. Semua aman dilakukan di tempat."),
                ], accent: accent)
                PlayerNamesEditor(range: def.playerRange, accent: accent, names: $names)
                VStack(spacing: 8) {
                    SectionLabel(L("THEME", "TEMA"))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                        ForEach(TruthOrDareGame.themes, id: \.id) { t in
                            let on = m.theme == t.id
                            Button {
                                Feedback.tap()
                                game.m.theme = t.id
                            } label: {
                                Text(t.name)
                                    .font(HuddleFont.heading(14)).lineLimit(1).minimumScaleFactor(0.7)
                                    .foregroundColor(on ? accent.onFill : HuddleColors.textSecondary)
                                    .frame(maxWidth: .infinity).padding(.vertical, 11)
                                    .background(on ? accent : HuddleColors.cardBackground)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? accent : HuddleColors.cardBorder, lineWidth: 1))
                            }
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
                ChoiceRow(title: L("TURNS EACH", "GILIRAN PER ORANG"), options: [2, 3, 5], label: { "\($0)" },
                          accent: accent, selection: $game.m.rounds)
                ChoiceRow(title: L("SKIPS EACH", "JATAH LEWATI"), options: [0, 1, 2, 3, nil] as [Int?],
                          label: { $0.map { $0 == 0 ? L("None", "Tidak ada") : "\($0)" } ?? "∞" },
                          accent: accent, selection: $game.m.skipLimit)
                GlowButton(title: L("START GAME", "MULAI"), color: accent) {
                    game.send(.start(names: PlayerNamesEditor.finalize(names)))
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: Choose

    private var choose: some View {
        VStack(spacing: 18) {
            Text(L("ROUND \(m.round + 1)/\(m.rounds)", "RONDE \(m.round + 1)/\(m.rounds)"))
                .font(HuddleFont.caption(12)).tracking(3).foregroundColor(HuddleColors.textMuted)
            Spacer()
            Text(L("YOUR TURN", "GILIRANMU")).font(HuddleFont.caption(12)).tracking(4).foregroundColor(HuddleColors.textMuted)
            Text(m.names[m.current])
                .font(HuddleFont.display(44)).foregroundColor(HuddleColors.textPrimary)
                .lineLimit(1).minimumScaleFactor(0.5)
            Text(L("Truth or dare?", "Jujur atau tantangan?"))
                .font(HuddleFont.heading(20)).foregroundColor(HuddleColors.textSecondary)
            HStack(spacing: 12) {
                pickButton(.truth)
                pickButton(.dare)
            }
            .padding(.top, 8)
            Spacer()
            Button(L("End the game", "Selesaikan permainan")) { game.send(.endGame) }
                .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary)
            Spacer().frame(height: 10)
        }
        .padding(20)
    }

    private func pickButton(_ kind: TruthOrDareModel.Kind) -> some View {
        Button { game.choose(kind) } label: {
            VStack(spacing: 8) {
                Image(systemName: kind == .truth ? "bubble.left.and.text.bubble.right.fill" : "flame.fill")
                    .font(.system(size: 34, weight: .bold))
                Text(kind == .truth ? L("TRUTH", "JUJUR") : L("DARE", "TANTANGAN"))
                    .font(HuddleFont.display(20)).lineLimit(1).minimumScaleFactor(0.7)
                Text(kind == .truth ? L("+1 point", "+1 poin") : L("+2 points", "+2 poin"))
                    .font(HuddleFont.caption(12)).opacity(0.85)
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .background(RoundedRectangle(cornerRadius: 20).fill(kindColor(kind)))
            .background(RoundedRectangle(cornerRadius: 20).fill(.black.opacity(0.22)).offset(y: 4))
        }
        .buttonStyle(GlowButtonStyle())
        .accessibilityLabel(kind == .truth ? L("Truth", "Jujur") : L("Dare", "Tantangan"))
    }

    private func kindColor(_ kind: TruthOrDareModel.Kind) -> Color {
        kind == .truth ? HuddleColors.wordBomb : accent
    }

    // MARK: Card

    private var cardView: some View {
        let kind = m.kind ?? .truth
        let color = kindColor(kind)
        return VStack(spacing: 18) {
            Text(m.names[m.current])
                .font(HuddleFont.heading(20)).foregroundColor(HuddleColors.textSecondary)
            Spacer()
            VStack(spacing: 14) {
                Text(kind == .truth ? L("TRUTH", "JUJUR") : L("DARE", "TANTANGAN"))
                    .font(HuddleFont.caption(13)).tracking(4).foregroundColor(.white.opacity(0.85))
                Text(m.card)
                    .font(HuddleFont.display(27)).foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 34).padding(.horizontal, 22)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 26).fill(color))
            .background(RoundedRectangle(cornerRadius: 26).fill(.black.opacity(0.22)).offset(y: 5))
            .id(m.card)
            .transition(.scale(scale: 0.9).combined(with: .opacity))
            .accessibilityElement(children: .combine)
            Spacer()
            GlowButton(title: kind == .truth ? L("ANSWERED · +1", "SUDAH JAWAB · +1") : L("DONE IT · +2", "SUDAH · +2"),
                       color: HuddleColors.success) { game.send(.done) }
            Button {
                withAnimation(.spring(duration: 0.3)) { game.skip() }
            } label: {
                Label(skipLabel, systemImage: "arrow.triangle.2.circlepath")
                    .font(HuddleFont.heading(15))
                    .foregroundColor(m.canSkip ? HuddleColors.textSecondary : HuddleColors.textMuted.opacity(0.6))
            }
            .disabled(!m.canSkip)
            Spacer().frame(height: 10)
        }
        .padding(20)
    }

    private var skipLabel: String {
        switch m.skipsLeft {
        case nil: L("Swap card", "Ganti kartu")
        case 0?: L("No skips left", "Jatah lewati habis")
        case let n?: L("Swap card (\(n) left)", "Ganti kartu (sisa \(n))")
        }
    }
}
