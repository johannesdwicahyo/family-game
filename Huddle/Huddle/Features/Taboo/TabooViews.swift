import SwiftUI

/// Kata Terlarang: describe the word without saying any of the five forbidden ones.
struct TabooCard: TeamCard {
    let word: String
    let taboo: [String]
    let theme: String
    static let file = "taboo"
}

struct TabooCoordinator: View {
    @Bindable var game: TeamGame<TabooCard>
    @EnvironmentObject private var ads: Ads
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var names = PlayerNamesEditor.load(range: GameDefinition.find("taboo").playerRange)
    private let def = GameDefinition.find("taboo")
    private var accent: Color { def.accentColor }

    var body: some View {
        Group {
            switch game.play?.phase {
            case nil: setup.phaseTransition(reduceMotion)
            case .ready:
                TeamReadyView(game: game, accent: accent, role: { L("\($0) describes", "\($0) yang menjelaskan") },
                              tip: L("Only the describer reads the card. Someone from another team peeks over their shoulder, finger on the buzzer.",
                                     "Cuma penjelas yang baca kartunya. Satu orang dari tim lawan ikut mengintip, siap menekan tombol terlarang."))
                    .phaseTransition(reduceMotion)
            case .playing: TabooPlayView(game: game, accent: accent).phaseTransition(reduceMotion)
            case .summary: TeamSummaryView(game: game, accent: accent).phaseTransition(reduceMotion)
            case .over:
                ResultScreen(title: L("FINAL SCORES", "SKOR AKHIR"), accent: accent, rows: game.ranking,
                             onPlayAgain: { ads.afterGame { game.play = nil } },
                             onExit: { ads.afterGame { game.play = nil; dismiss() } })
                .phaseTransition(reduceMotion)
            }
        }
        .animation(.spring(duration: 0.3), value: game.play?.phase)
        .onChange(of: game.play?.phase) { _, p in UIApplication.shared.isIdleTimerDisabled = p == .playing }
        .gameChrome {
            UIApplication.shared.isIdleTimerDisabled = false
            if game.play == nil { dismiss() } else { game.play = nil }
        }
    }

    private var setup: some View {
        ScrollView {
            VStack(spacing: 20) {
                SetupHeader(game: def)
                RulesCard(lines: [
                    L("Split into teams. Each turn, one player describes the word on the card to their team.",
                      "Bagi jadi beberapa tim. Tiap giliran, satu pemain menjelaskan kata di kartu ke timnya."),
                    L("The five words under it are forbidden. Say one and the other team hits the buzzer: minus a point.",
                      "Lima kata di bawahnya terlarang. Keceplosan satu, tim lawan tekan tombol: poin dikurangi satu."),
                    L("No gestures, no rhymes, no “sounds like”. Got it: +1. Stuck: skip, no penalty.",
                      "Tanpa gerakan, tanpa “mirip bunyinya”. Tertebak: +1. Mentok: lewati, tanpa hukuman."),
                ], accent: accent)
                PlayerNamesEditor(range: def.playerRange, accent: accent, names: $names)
                TeamSetupOptions(game: game, players: names.count, accent: accent)
                GlowButton(title: L("START GAME", "MULAI"), color: accent) {
                    game.start(names: PlayerNamesEditor.finalize(names))
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

struct TabooPlayView: View {
    let game: TeamGame<TabooCard>
    let accent: Color

    var body: some View {
        VStack(spacing: 16) {
            TeamTurnBar(game: game, accent: accent)
            Spacer(minLength: 0)
            if let c = game.play?.card {
                VStack(spacing: 14) {
                    Text(c.theme.uppercased()).font(HuddleFont.caption(12)).tracking(3).foregroundColor(accent)
                    Text(c.word)
                        .font(HuddleFont.display(40)).foregroundColor(HuddleColors.textPrimary)
                        .multilineTextAlignment(.center).minimumScaleFactor(0.5).lineLimit(2)
                    Rectangle().fill(HuddleColors.cardBorder).frame(height: 1.5)
                    Text(L("DON'T SAY", "JANGAN SEBUT")).font(HuddleFont.caption(11)).tracking(3).foregroundColor(HuddleColors.danger)
                    ForEach(c.taboo, id: \.self) { w in
                        Text(w).font(HuddleFont.heading(20)).foregroundColor(HuddleColors.textSecondary)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
                .padding(22)
                .frame(maxWidth: .infinity)
                .background(HuddleColors.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(accent.opacity(0.35), lineWidth: 1.5))
                .shadow(color: HuddleColors.shadow, radius: 10, x: 0, y: 4)
                .id(c.word)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                .accessibilityElement(children: .combine)
            }
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                TeamMarkButton(title: L("FORBIDDEN", "TERLARANG"), symbol: "nosign", fill: HuddleColors.danger) { mark(.buzz) }
                TeamMarkButton(title: L("SKIP", "LEWATI"), symbol: "forward.fill", fill: HuddleColors.gold, text: HuddleColors.textPrimary) { mark(.skip) }
                TeamMarkButton(title: L("CORRECT", "BENAR"), symbol: "checkmark", fill: HuddleColors.success) { mark(.correct) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 24)
    }

    private func mark(_ a: TeamPlay<TabooCard>.Action) {
        withAnimation(.spring(duration: 0.25)) { game.send(a) }
    }
}
