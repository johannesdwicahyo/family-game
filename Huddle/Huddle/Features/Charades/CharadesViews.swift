import SwiftUI

/// Tebak Gaya: act the word out without a sound while your team guesses.
struct CharadesCard: TeamCard {
    let word: String
    let theme: String
    static let file = "charades"
}

struct CharadesCoordinator: View {
    @Bindable var game: TeamGame<CharadesCard>
    @EnvironmentObject private var ads: Ads
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var names = PlayerNamesEditor.load(range: GameDefinition.find("charades").playerRange)
    private let def = GameDefinition.find("charades")
    private var accent: Color { def.accentColor }

    var body: some View {
        Group {
            switch game.play?.phase {
            case nil: setup.phaseTransition(reduceMotion)
            case .ready:
                TeamReadyView(game: game, accent: accent, role: { L("\($0) acts", "\($0) yang beraksi") },
                              tip: L("Only the actor looks at the screen. Tap Correct the moment your team says it.",
                                     "Cuma yang beraksi yang lihat layar. Tekan Benar begitu timmu menebak dengan tepat."))
                    .phaseTransition(reduceMotion)
            case .playing: CharadesPlayView(game: game, accent: accent).phaseTransition(reduceMotion)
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
                    L("Split into teams. Each turn, one player acts out the words on screen for their team.",
                      "Bagi jadi beberapa tim. Tiap giliran, satu pemain memeragakan kata di layar untuk timnya."),
                    L("No talking, no mouthing, no pointing at things in the room. Gestures and faces only!",
                      "Dilarang bicara, komat-kamit, atau menunjuk benda di sekitar. Cuma gerakan dan ekspresi!"),
                    L("Each word guessed is a point. Skip a tough one any time.",
                      "Tiap kata yang tertebak dapat satu poin. Yang susah boleh dilewati kapan saja."),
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

struct CharadesPlayView: View {
    let game: TeamGame<CharadesCard>
    let accent: Color

    var body: some View {
        VStack(spacing: 16) {
            TeamTurnBar(game: game, accent: accent)
            Spacer(minLength: 0)
            if let c = game.play?.card {
                VStack(spacing: 14) {
                    Text(c.theme.uppercased()).font(HuddleFont.caption(13)).tracking(3).foregroundColor(accent)
                    Text(c.word)
                        .font(HuddleFont.display(48)).foregroundColor(HuddleColors.textPrimary)
                        .multilineTextAlignment(.center).minimumScaleFactor(0.4).lineLimit(3)
                    Label(L("Not a sound!", "Tanpa suara!"), systemImage: "speaker.slash.fill")
                        .font(HuddleFont.caption(13)).foregroundColor(HuddleColors.textMuted)
                }
                .padding(.vertical, 40).padding(.horizontal, 22)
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
            HStack(spacing: 12) {
                TeamMarkButton(title: L("SKIP", "LEWATI"), symbol: "forward.fill", fill: HuddleColors.gold, text: HuddleColors.textPrimary) { mark(.skip) }
                TeamMarkButton(title: L("CORRECT", "BENAR"), symbol: "checkmark", fill: HuddleColors.success) { mark(.correct) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 24)
    }

    private func mark(_ a: TeamPlay<CharadesCard>.Action) {
        withAnimation(.spring(duration: 0.25)) { game.send(a) }
    }
}
