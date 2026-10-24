import SwiftUI

extension HuddleColors {
    static let truthOrDare = Color(hex: "#A3214B")   // wine (6.8:1 on the page)
}

private struct TruthOrDareFile: Codable {
    struct Card: Codable { let theme: String; let kind: TruthOrDareModel.Kind; let text: String }
    let cards: [Card]
}

/// Jujur atau Tantangan on one phone: holds the pure model, deals fresh cards and adds sounds.
@MainActor @Observable final class TruthOrDareGame {
    var m = TruthOrDareModel()

    static var themes: [(id: String, name: String)] {
        [("friends", L("Friends", "Teman")),
         ("family", L("Family", "Keluarga")),
         ("work", L("Office & Campus", "Kantor/Kampus")),
         ("couple", L("Couples", "Pasangan")),
         ("wild", L("Extra Silly", "Seru Banget"))]
    }

    /// Card texts for a theme and kind.
    static func cards(theme: String, kind: TruthOrDareModel.Kind, language: String = Lang.code) -> [String] {
        (Bundled.load(TruthOrDareFile.self, "truthordare", language: language)?.cards ?? [])
            .filter { $0.theme == theme && $0.kind == kind }.map(\.text)
    }

    func deal(_ kind: TruthOrDareModel.Kind) -> String {
        Recent.pickOne(from: Self.cards(theme: m.theme, kind: kind), key: "truthordare_\(Lang.code)_\(m.theme)_\(kind.rawValue)", id: { $0 }) ?? ""
    }

    func choose(_ kind: TruthOrDareModel.Kind) {
        send(.choose(kind, card: deal(kind)))
    }

    func skip() {
        guard let k = m.kind else { return }
        send(.skip(newCard: deal(k)))
    }

    func send(_ action: TruthOrDareModel.Action) {
        m.apply(action)
        switch action {
        case .choose: Feedback.play(.reveal)
        case .done: Feedback.success()
        case .skip: Feedback.tap()
        default: break
        }
    }
}
