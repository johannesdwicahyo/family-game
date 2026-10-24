import SwiftUI

struct ABCCoordinator: View {
    @Bindable var game: ABCGame
    @EnvironmentObject private var ads: Ads
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var names = PlayerNamesEditor.load(range: GameDefinition.find("abc").playerRange)
    private let def = GameDefinition.find("abc")
    private var accent: Color { def.accentColor }

    var body: some View {
        Group {
            switch game.m.phase {
            case .setup: setup.phaseTransition(reduceMotion)
            case .fingers: ABCFingersView(game: game).phaseTransition(reduceMotion)
            case .write: writeView.phaseTransition(reduceMotion)
            case .score: ABCScoreView(game: game).phaseTransition(reduceMotion)
            case .summary: summary.phaseTransition(reduceMotion)
            case .result:
                ResultScreen(title: L("FINAL SCORES", "SKOR AKHIR"), accent: accent, rows: game.m.ranking,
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

    // MARK: Setup

    private var setup: some View {
        ScrollView {
            VStack(spacing: 20) {
                SetupHeader(game: def)
                RulesCard(lines: [
                    L("Everyone grabs paper and a pen. Shout \"A-B-C-Lima-Dasar!\" and show some fingers.",
                      "Semua siapkan kertas dan pulpen. Teriak \"A-B-C-Lima-Dasar!\" sambil tunjukkan jari."),
                    L("Enter the total: the phone counts the alphabet to your letter.",
                      "Masukkan totalnya: HP menghitung abjad sampai ketemu hurufnya."),
                    L("Write one word per category starting with that letter, before time runs out.",
                      "Tulis satu kata per kategori yang diawali huruf itu, sebelum waktu habis."),
                    L("Unique answer 10, same as someone 5, empty or wrong 0.",
                      "Jawaban beda sendiri 10, sama dengan orang lain 5, kosong atau salah 0."),
                ], accent: accent)
                PlayerNamesEditor(range: def.playerRange, accent: accent, names: $names)
                categoriesEditor
                ChoiceRow(title: L("TIME TO WRITE", "WAKTU MENULIS"), options: [60, 90, 120],
                          label: { L("\($0) sec", "\($0) dtk") }, accent: accent, selection: $game.m.seconds)
                ChoiceRow(title: L("ROUNDS", "RONDE"), options: [3, 5, 8], label: { "\($0)" }, accent: accent, selection: $game.m.rounds)
                skipLetters
                GlowButton(title: L("START GAME", "MULAI"), color: accent) {
                    game.m.categories = game.m.categories.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                    if game.m.categories.isEmpty { game.m.categories = ABCGame.presets[0].categories }
                    game.send(.start(names: PlayerNamesEditor.finalize(names)))
                }
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var categoriesEditor: some View {
        VStack(spacing: 8) {
            SectionLabel(L("CATEGORIES", "KATEGORI"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ABCGame.presets, id: \.name) { p in
                        let on = p.categories == game.m.categories
                        Button {
                            Feedback.tap()
                            game.m.categories = p.categories
                        } label: {
                            Text(p.name)
                                .font(HuddleFont.caption(13))
                                .foregroundColor(on ? accent.onFill : HuddleColors.textSecondary)
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(on ? accent : HuddleColors.cardBackground)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(on ? accent : HuddleColors.cardBorder, lineWidth: 1))
                        }
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
            }
            ForEach(game.m.categories.indices, id: \.self) { i in
                HStack(spacing: 10) {
                    TextField(L("Category", "Kategori"), text: $game.m.categories[i])
                        .font(HuddleFont.body())
                        .padding(12)
                        .background(HuddleColors.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    Button {
                        Feedback.tap()
                        game.m.categories.remove(at: i)
                    } label: {
                        Image(systemName: "minus.circle.fill").font(.system(size: 22))
                            .foregroundColor(HuddleColors.textMuted)
                    }
                    .disabled(game.m.categories.count <= 2)
                    .accessibilityLabel(L("Remove \(game.m.categories[i])", "Hapus \(game.m.categories[i])"))
                }
            }
            if game.m.categories.count < 8 {
                Button {
                    Feedback.tap()
                    game.m.categories.append("")
                } label: {
                    Label(L("Add a category", "Tambah kategori"), systemImage: "plus.circle.fill")
                        .font(HuddleFont.heading(15)).foregroundColor(accent)
                }
            }
        }
    }

    private var skipLetters: some View {
        VStack(spacing: 8) {
            SectionLabel(L("SKIP HARD LETTERS", "LEWATI HURUF SULIT"))
            HStack(spacing: 8) {
                ForEach(ABCModel.hardLetters, id: \.self) { l in
                    let on = game.m.skipped.contains(l)
                    Button {
                        Feedback.tap()
                        if on { game.m.skipped.remove(l) } else { game.m.skipped.insert(l) }
                    } label: {
                        Text(l)
                            .font(HuddleFont.heading(17))
                            .strikethrough(on)
                            .foregroundColor(on ? accent.onFill : HuddleColors.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(on ? accent : HuddleColors.cardBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? accent : HuddleColors.cardBorder, lineWidth: 1))
                    }
                    .accessibilityLabel(on ? L("Skip \(l)", "Lewati \(l)") : L("Play \(l)", "Pakai \(l)"))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    // MARK: Write

    private var writeView: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text(L("ROUND \(game.m.round + 1)/\(game.m.rounds)", "RONDE \(game.m.round + 1)/\(game.m.rounds)"))
                    .font(HuddleFont.caption(12)).tracking(3).foregroundColor(HuddleColors.textMuted)
                HStack(spacing: 20) {
                    LetterTile(letter: game.m.letter ?? "?", size: 110)
                    if let end = game.m.deadline {
                        Countdown(end: end, total: Double(game.m.seconds), color: accent, size: 96) { game.send(.stopWriting) }
                    }
                }
                Text(L("Write a word for each, starting with \(game.m.letter ?? "")", "Tulis satu kata untuk tiap kategori, diawali \(game.m.letter ?? "")"))
                    .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary).multilineTextAlignment(.center)
                VStack(spacing: 8) {
                    ForEach(Array(game.m.categories.enumerated()), id: \.offset) { i, c in
                        HStack {
                            Text("\(i + 1)").font(HuddleFont.heading(14)).foregroundColor(accent).frame(width: 24)
                            Text(c).font(HuddleFont.heading(18)).foregroundColor(HuddleColors.textPrimary)
                            Spacer()
                        }
                        .padding(14)
                        .background(HuddleColors.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                GlowButton(title: L("STOP! PENS DOWN", "STOP! PULPEN TURUN"), color: HuddleColors.danger) { game.send(.stopWriting) }
                Text(L("Tap when someone finishes every category, or wait for the clock.",
                       "Tap kalau ada yang sudah selesai semua, atau tunggu waktunya habis."))
                    .font(HuddleFont.caption(12)).foregroundColor(HuddleColors.textMuted).multilineTextAlignment(.center)
            }
            .padding(20)
        }
    }

    // MARK: Summary

    private var summary: some View {
        let last = game.m.history.last ?? []
        let totals = game.m.totals
        let order = game.m.names.indices.sorted { totals[$0] > totals[$1] }
        let isLast = game.m.round + 1 >= game.m.rounds
        return ScrollView {
            VStack(spacing: 16) {
                LetterTile(letter: game.m.letter ?? "?", size: 72)
                Text(L("Round \(game.m.round + 1) scores", "Skor ronde \(game.m.round + 1)"))
                    .font(HuddleFont.display(28)).foregroundColor(HuddleColors.textPrimary)
                VStack(spacing: 8) {
                    ForEach(order, id: \.self) { p in
                        HStack {
                            Text(game.m.names[p]).font(HuddleFont.heading(17)).foregroundColor(HuddleColors.textPrimary)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Spacer()
                            Text("+\(last.indices.contains(p) ? last[p] : 0)")
                                .font(HuddleFont.heading(17)).foregroundColor(HuddleColors.success)
                            Text("\(totals[p])")
                                .font(HuddleFont.display(24)).foregroundColor(HuddleColors.textPrimary)
                                .frame(minWidth: 56, alignment: .trailing)
                        }
                        .padding(12)
                        .background(HuddleColors.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .accessibilityElement(children: .combine)
                    }
                }
                GlowButton(title: isLast ? L("SEE RESULTS", "LIHAT HASIL") : L("NEXT ROUND", "RONDE BERIKUTNYA"), color: accent) {
                    game.send(.nextRound)
                }
            }
            .padding(20)
        }
    }
}

/// The round's letter on a square tile.
struct LetterTile: View {
    let letter: String
    var size: CGFloat = 110

    var body: some View {
        Text(letter)
            .font(HuddleFont.display(size * 0.62))
            .foregroundColor(.white)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.2).fill(HuddleColors.abc))
            .background(RoundedRectangle(cornerRadius: size * 0.2).fill(.black.opacity(0.22)).offset(y: 4))
            .accessibilityLabel(L("Letter \(letter)", "Huruf \(letter)"))
    }
}

/// "A-B-C-Lima-Dasar!": enter the fingers, watch the alphabet count to the letter.
struct ABCFingersView: View {
    let game: ABCGame
    @State private var total = 5
    @State private var shown: String?
    @State private var counting = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let accent = HuddleColors.abc

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text(L("ROUND \(game.m.round + 1)/\(game.m.rounds)", "RONDE \(game.m.round + 1)/\(game.m.rounds)"))
                    .font(HuddleFont.caption(12)).tracking(3).foregroundColor(HuddleColors.textMuted)
                Text("A · B · C · Lima · Dasar!")
                    .font(HuddleFont.display(30)).foregroundColor(HuddleColors.textPrimary)
                    .multilineTextAlignment(.center).minimumScaleFactor(0.6).lineLimit(1)
                LetterTile(letter: shown ?? "?", size: 130)
                    .scaleEffect(counting ? 0.94 : 1)
                if game.m.letter == nil || counting {
                    Text(L("Everyone shows fingers together. Count them all and enter the total.",
                           "Semua tunjukkan jari bareng. Hitung semuanya, masukkan totalnya."))
                        .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary).multilineTextAlignment(.center)
                    Stepper(value: $total, in: 1...max(10, game.m.names.count * 10)) {
                        HStack {
                            SectionLabel(L("FINGERS", "JARI"))
                            Text("\(total)").font(HuddleFont.display(34)).foregroundColor(accent)
                        }
                    }
                    .accessibilityLabel(L("Fingers", "Jari"))
                    .accessibilityValue("\(total)")
                    GlowButton(title: L("COUNT IT", "HITUNG"), color: accent) { draw { game.send(.count(total: total)) } }
                        .disabled(counting)
                    Button { draw { game.randomLetter() } } label: {
                        Label(L("Just pick a random letter", "Pilih huruf acak saja"), systemImage: "shuffle")
                            .font(HuddleFont.heading(15)).foregroundColor(accent)
                    }
                    .disabled(counting)
                } else {
                    Text(L("Your letter is \(game.m.letter ?? "")!", "Hurufnya \(game.m.letter ?? "")!"))
                        .font(HuddleFont.heading(20)).foregroundColor(HuddleColors.textPrimary)
                    GlowButton(title: L("START · \(game.m.seconds) SEC", "MULAI · \(game.m.seconds) DTK"), color: accent) {
                        game.send(.startWriting(at: Date()))
                    }
                    Button { draw { game.randomLetter() } } label: {
                        Label(L("Draw again", "Ulangi"), systemImage: "arrow.counterclockwise")
                            .font(HuddleFont.heading(15)).foregroundColor(HuddleColors.textSecondary)
                    }
                }
            }
            .padding(20)
        }
        .onAppear { shown = game.m.letter }
    }

    /// Runs the draw, then ticks through the alphabet up to the letter (about two seconds).
    private func draw(_ action: () -> Void) {
        let pool = game.m.letterPool
        action()
        guard let final = game.m.letter else { return }
        if reduceMotion { shown = final; return }
        let steps = (pool.firstIndex(of: final) ?? 0) + pool.count
        counting = true
        Task { @MainActor in
            for s in 0...steps {
                shown = pool[s % pool.count]
                Feedback.play(.tick)
                try? await Task.sleep(for: .milliseconds(Int(1800 / Double(steps + 1))))
            }
            shown = final
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { counting = false }
        }
    }
}

/// The host marks every answer, one category at a time.
struct ABCScoreView: View {
    let game: ABCGame
    private let accent = HuddleColors.abc

    var body: some View {
        let c = game.m.scoringCategory
        let isLast = c + 1 >= game.m.categories.count
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    LetterTile(letter: game.m.letter ?? "?", size: 54)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("CATEGORY \(c + 1)/\(game.m.categories.count)", "KATEGORI \(c + 1)/\(game.m.categories.count)"))
                            .font(HuddleFont.caption(12)).tracking(2).foregroundColor(HuddleColors.textMuted)
                        Text(game.m.categories[c]).font(HuddleFont.display(26)).foregroundColor(HuddleColors.textPrimary)
                            .lineLimit(2).minimumScaleFactor(0.6)
                    }
                    Spacer()
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(game.m.categories.indices, id: \.self) { i in
                            Button { game.send(.scoreCategory(i)) } label: {
                                Text(game.m.categories[i])
                                    .font(HuddleFont.caption(12))
                                    .foregroundColor(i == c ? .white : HuddleColors.textSecondary)
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(i == c ? accent : HuddleColors.cardBackground)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
                Text(L("Read the answers out. Mark each one:", "Bacakan jawabannya. Tandai tiap jawaban:"))
                    .font(HuddleFont.body(15)).foregroundColor(HuddleColors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(game.m.names.indices, id: \.self) { p in
                    HStack(spacing: 6) {
                        Text(game.m.names[p]).font(HuddleFont.heading(16)).foregroundColor(HuddleColors.textPrimary)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        Spacer(minLength: 4)
                        ForEach([ABCModel.Mark.unique, .same, .empty], id: \.self) { mark in
                            markButton(mark, category: c, player: p)
                        }
                    }
                }
                HStack(spacing: 14) {
                    legend("10", L("unique", "beda sendiri"))
                    legend("5", L("same as someone", "ada yang sama"))
                    legend("0", L("empty / wrong", "kosong / salah"))
                }
                GlowButton(title: isLast ? L("DONE SCORING", "SELESAI MENILAI") : L("NEXT CATEGORY", "KATEGORI BERIKUTNYA"), color: accent) {
                    if isLast { game.send(.finishScoring) } else { game.send(.scoreCategory(c + 1)) }
                }
            }
            .padding(20)
        }
        .id(c)
    }

    private func markButton(_ mark: ABCModel.Mark, category c: Int, player p: Int) -> some View {
        let on = game.m.marks[c][p] == mark
        let color = mark == .unique ? HuddleColors.success : (mark == .same ? accent : HuddleColors.textSecondary)
        return Button {
            Feedback.tap()
            game.send(.mark(category: c, player: p, mark))
        } label: {
            Text("\(mark.points)")
                .font(HuddleFont.heading(16))
                .foregroundColor(on ? .white : color)
                .frame(width: 48, height: 40)
                .background(on ? color : HuddleColors.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(on ? color : HuddleColors.cardBorder, lineWidth: 1))
        }
        .accessibilityLabel(L("\(game.m.names[p]) \(mark.points)", "\(game.m.names[p]) \(mark.points)"))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func legend(_ pts: String, _ text: String) -> some View {
        HStack(spacing: 4) {
            Text(pts).font(HuddleFont.caption(11)).foregroundColor(accent)
            Text(text).font(HuddleFont.caption(11)).foregroundColor(HuddleColors.textMuted)
        }
    }
}
