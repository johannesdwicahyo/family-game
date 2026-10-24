import SwiftUI

extension HuddleColors {
    static let abc = Color(hex: "#5D6B00")   // olive (5.5:1 on the page)
}

/// ABC Lima Dasar on one phone: holds the pure `ABCModel` and adds sounds.
@MainActor @Observable final class ABCGame {
    var m = ABCModel()

    init() { m.categories = Self.presets[0].categories }

    func send(_ action: ABCModel.Action) {
        m.apply(action)
        switch action {
        case .count: Feedback.play(.reveal)
        case .startWriting: Feedback.play(.start)
        case .stopWriting: Feedback.play(.boom)
        case .finishScoring: Feedback.success()
        default: break
        }
    }

    /// The random-letter button: a random finger total.
    func randomLetter() {
        send(.count(total: Int.random(in: 1...max(1, m.letterPool.count))))
    }

    struct Preset { let name: String; let categories: [String] }

    static var presets: [Preset] {
        [
            Preset(name: L("Classic", "Klasik"), categories: L("Name,Animal,City,Fruit or Food,Thing", "Nama,Hewan,Kota,Buah/Makanan,Benda").components(separatedBy: ",")),
            Preset(name: L("Pop", "Pop"), categories: L("Film or Series,Singer or Band,Brand,Cartoon Character,Famous Person", "Film/Sinetron,Penyanyi/Band,Merek,Tokoh Kartun,Orang Terkenal").components(separatedBy: ",")),
            Preset(name: L("Indonesia", "Indonesia"), categories: L("Regional Dish,Snack,Place in Indonesia,Something at a Warung,Job", "Makanan Daerah,Jajanan,Tempat di Indonesia,Barang di Warung,Profesi").components(separatedBy: ",")),
            Preset(name: L("Daily life", "Sehari-hari"), categories: L("Drink,Thing in the Kitchen,Colour,Hobby,Excuse for Being Late", "Minuman,Barang di Dapur,Warna,Hobi,Alasan Telat").components(separatedBy: ",")),
        ]
    }
}
