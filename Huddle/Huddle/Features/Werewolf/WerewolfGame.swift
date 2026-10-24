import SwiftUI

/// Werewolf, pass-and-play: the phone is the narrator. The rules live in `WerewolfState`;
/// this class only adds the screen-by-screen bits (pass screens, the talking clock, sounds).
@MainActor @Observable final class WerewolfGame {
    var options = WerewolfOptions()
    var minutes = 3
    /// nil = on the setup screen.
    var state: WerewolfState?
    /// The current private turn's pass screen has been dismissed.
    var handed = false
    /// The second step of a private turn (role shown, or the night choice confirmed).
    var shown = false
    /// Tonight's pick on the current private screen, before it's confirmed.
    var pick: Int?
    var heal = false
    var deadline: Date?

    func start(names: [String]) {
        state = .deal(names: names, options: options)
        resetTurn()
    }

    func send(_ action: WerewolfAction) {
        guard var s = state else { return }
        s.apply(action)
        state = s
        resetTurn()
        switch s.phase {
        case .morning, .eliminated: Feedback.play(.reveal)
        case .discussion:
            deadline = Date().addingTimeInterval(Double(minutes * 60))
            Feedback.play(.start)
        case .over: Feedback.win()
        default: break
        }
    }

    private func resetTurn() {
        handed = false
        shown = false
        pick = nil
        heal = false
        if state?.phase != .discussion { deadline = nil }
    }
}
