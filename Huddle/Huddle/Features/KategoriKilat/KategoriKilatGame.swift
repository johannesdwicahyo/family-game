import SwiftUI

extension HuddleColors {
    static let kategoriKilat = Color(hex: "#00728F")   // deep cyan (5.2:1 on the page)
}

private struct KategoriKilatFile: Codable { let categories: [KategoriKilatModel.Category] }

/// Kategori Kilat on one phone: holds the pure model, picks categories and adds sounds.
@MainActor @Observable final class KategoriKilatGame {
    var m = KategoriKilatModel()

    static func load(language: String = Lang.code) -> [KategoriKilatModel.Category] {
        Bundled.load(KategoriKilatFile.self, "kategorikilat", language: language)?.categories ?? []
    }

    func nextCategory() -> KategoriKilatModel.Category {
        Recent.pickOne(from: Self.load(), key: "kategorikilat_\(Lang.code)", id: \.text)
            ?? .init(text: L("Animals", "Hewan"), examples: [])
    }

    func send(_ action: KategoriKilatModel.Action) {
        m.apply(action)
        switch action {
        case .go: Feedback.play(.start)
        case .answered: Feedback.success()
        case .knockOut: m.phase == .roundEnd ? Feedback.win() : Feedback.explosion()
        default: break
        }
    }
}
