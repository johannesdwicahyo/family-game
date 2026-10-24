import SwiftUI

struct TriviaCoordinator: View {
    @Bindable var game: TriviaGame
    @EnvironmentObject private var ads: Ads
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var names = PlayerNamesEditor.load(range: GameDefinition.find("trivia").playerRange)
    private let def = GameDefinition.find("trivia")
    private var accent: Color { def.accentColor }

    var body: some View {
        Group {
            switch game.m.phase {
            case .setup: setup.phaseTransition(reduceMotion)
            case .question, .reveal: TriviaQuestionView(game: game).phaseTransition(reduceMotion)
            case .result:
                ResultScreen(title: L("FINAL SCORES", "SKOR AKHIR"), accent: accent, rows: game.m.ranking,
                             extra: AnyView(Text(L("\(game.m.questions.count) questions · \(TriviaGame.themeName(game.m.theme))",
                                                   "\(game.m.questions.count) soal · \(TriviaGame.themeName(game.m.theme))"))
                                .font(HuddleFont.caption(13)).foregroundColor(HuddleColors.textMuted)),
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
                    L("The host reads each question and its four answers out loud.",
                      "Yang pegang HP membacakan soal dan keempat pilihannya."),
                    game.m.mode == .buzz
                        ? L("Buzz in: first to shout gets to answer. Wrong? You sit out that question and others can try.",
                            "Rebutan: yang duluan teriak boleh jawab. Salah? Kamu absen di soal itu, yang lain boleh coba.")
                        : L("Take turns: each question goes to the next player in line.",
                            "Gantian: tiap soal jatah pemain berikutnya."),
                    L("A right answer scores 1. After each question, a short explanation.",
                      "Jawaban benar dapat 1 poin. Tiap soal ada penjelasan singkat."),
                ], accent: accent)
                PlayerNamesEditor(range: def.playerRange, accent: accent, names: $names)
                themePicker
                ChoiceRow(title: L("HOW TO ANSWER", "CARA MENJAWAB"), options: TriviaModel.Mode.allCases,
                          label: { $0 == .buzz ? L("Buzz in", "Rebutan") : L("Take turns", "Gantian") },
                          accent: accent, selection: $game.m.mode)
                ChoiceRow(title: L("PLAY AS", "MAIN SEBAGAI"), options: [false, true],
                          label: { $0 ? L("Teams", "Tim") : L("Solo", "Sendiri-sendiri") },
                          accent: accent, selection: $game.m.teams)
                if game.m.teams {
                    ChoiceRow(title: L("TEAMS", "JUMLAH TIM"), options: [2, 3, 4], label: { "\($0)" },
                              accent: accent, selection: $game.m.teamCount)
                    Text(L("Players are split into random teams.", "Pemain dibagi ke tim secara acak."))
                        .font(HuddleFont.caption(12)).foregroundColor(HuddleColors.textMuted)
                }
                ChoiceRow(title: L("QUESTIONS", "JUMLAH SOAL"), options: [10, 15, 20], label: { "\($0)" },
                          accent: accent, selection: $game.m.questionCount)
                GlowButton(title: L("START GAME", "MULAI"), color: accent) {
                    let final = PlayerNamesEditor.finalize(names)
                    if game.m.teams && final.count < game.m.teamCount * 2 { game.m.teamCount = max(2, final.count / 2) }
                    game.start(names: final)
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var themePicker: some View {
        VStack(spacing: 8) {
            SectionLabel(L("THEME", "TEMA"))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                ForEach(TriviaGame.themes, id: \.id) { t in
                    let on = game.m.theme == t.id
                    Button {
                        Feedback.tap()
                        game.m.theme = t.id
                    } label: {
                        Text(t.name)
                            .font(HuddleFont.heading(14))
                            .lineLimit(1).minimumScaleFactor(0.7)
                            .foregroundColor(on ? accent.onFill : HuddleColors.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(on ? accent : HuddleColors.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? accent : HuddleColors.cardBorder, lineWidth: 1))
                    }
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }
}

/// One question: who answers, the four options, then the reveal with its explanation.
struct TriviaQuestionView: View {
    let game: TriviaGame
    private let accent = HuddleColors.trivia
    private var m: TriviaModel { game.m }
    private var revealed: Bool { m.phase == .reveal }

    var body: some View {
        if let q = m.question {
            ScrollView {
                VStack(spacing: 16) {
                    HStack {
                        Text(L("QUESTION \(m.index + 1)/\(m.questions.count)", "SOAL \(m.index + 1)/\(m.questions.count)"))
                            .font(HuddleFont.caption(12)).tracking(2).foregroundColor(HuddleColors.textMuted)
                        Spacer()
                        Text(TriviaGame.themeName(q.theme).uppercased())
                            .font(HuddleFont.caption(11)).foregroundColor(accent)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(accent.opacity(0.1)).clipShape(Capsule())
                    }
                    Text(q.q)
                        .font(HuddleFont.heading(22)).foregroundColor(HuddleColors.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .padding(18)
                        .background(HuddleColors.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                    if !revealed { whoAnswers }
                    VStack(spacing: 10) {
                        ForEach(q.options.indices, id: \.self) { i in option(i, q) }
                    }
                    if revealed { reveal(q) }
                }
                .padding(20)
            }
            .id(m.index)
            .overlay(alignment: .top) { if revealed && m.scorer != nil { ConfettiView(color: accent) } }
        }
    }

    @ViewBuilder private var whoAnswers: some View {
        if let who = m.answering {
            Text(L("\(m.contestants[who].name), pick your answer", "\(m.contestants[who].name), pilih jawabanmu"))
                .font(HuddleFont.heading(17)).foregroundColor(accent).multilineTextAlignment(.center)
        } else {
            VStack(spacing: 8) {
                SectionLabel(L("WHO BUZZED FIRST?", "SIAPA YANG DULUAN?"))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)], spacing: 8) {
                    ForEach(m.contestants.indices, id: \.self) { c in
                        let out = m.lockedOut.contains(c)
                        Button { game.send(.pick(c)) } label: {
                            Text(m.contestants[c].name)
                                .font(HuddleFont.heading(15)).lineLimit(1).minimumScaleFactor(0.6)
                                .foregroundColor(out ? HuddleColors.textMuted : .white)
                                .strikethrough(out)
                                .frame(maxWidth: .infinity).padding(.vertical, 12)
                                .background(out ? HuddleColors.cardBorder : accent)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(GlowButtonStyle())
                        .disabled(out)
                    }
                }
                Button(L("Nobody knows — show the answer", "Nggak ada yang tahu — lihat jawaban")) { game.send(.giveUp) }
                    .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary)
            }
        }
    }

    private func option(_ i: Int, _ q: TriviaModel.Question) -> some View {
        let isAnswer = i == q.answer
        let picked = i == m.lastPick
        let color: Color = revealed
            ? (isAnswer ? HuddleColors.success : (picked ? HuddleColors.danger : HuddleColors.textMuted))
            : accent
        let enabled = !revealed && m.answering != nil
        return Button { game.send(.answer(option: i)) } label: {
            HStack(spacing: 12) {
                Text(["A", "B", "C", "D"][i])
                    .font(HuddleFont.heading(16)).foregroundColor(.white)
                    .frame(width: 32, height: 32).background(Circle().fill(color))
                Text(q.options[i])
                    .font(HuddleFont.body(17)).foregroundColor(HuddleColors.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if revealed && (isAnswer || picked) {
                    Image(systemName: isAnswer ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundColor(color)
                }
            }
            .padding(12)
            .background(revealed && isAnswer ? HuddleColors.success.opacity(0.12) : HuddleColors.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(revealed && isAnswer ? HuddleColors.success : HuddleColors.cardBorder, lineWidth: 1.5))
            .opacity(revealed && !isAnswer && !picked ? 0.55 : 1)
        }
        .buttonStyle(GlowButtonStyle())
        .disabled(!enabled)
        .accessibilityLabel("\(["A", "B", "C", "D"][i]): \(q.options[i])")
        .accessibilityHint(revealed && isAnswer ? L("Correct answer", "Jawaban benar") : "")
    }

    private func reveal(_ q: TriviaModel.Question) -> some View {
        VStack(spacing: 14) {
            if let s = m.scorer {
                Text(L("\(m.contestants[s].name) +1", "\(m.contestants[s].name) +1"))
                    .font(HuddleFont.display(26)).foregroundColor(HuddleColors.success)
            } else {
                Text(L("Nobody got it", "Nggak ada yang benar"))
                    .font(HuddleFont.display(24)).foregroundColor(HuddleColors.textSecondary)
            }
            Label(q.explain, systemImage: "lightbulb.fill")
                .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(HuddleColors.gold.opacity(0.15))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            HStack(spacing: 8) {
                ForEach(m.contestants.indices, id: \.self) { c in
                    VStack(spacing: 2) {
                        Text("\(m.scores[c])").font(HuddleFont.display(20)).foregroundColor(HuddleColors.textPrimary)
                        Text(m.contestants[c].name).font(HuddleFont.caption(11)).foregroundColor(HuddleColors.textMuted)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .combine)
            GlowButton(title: m.isLastQuestion ? L("SEE RESULTS", "LIHAT HASIL") : L("NEXT QUESTION", "SOAL BERIKUTNYA"), color: accent) {
                game.send(.next)
            }
        }
    }
}
