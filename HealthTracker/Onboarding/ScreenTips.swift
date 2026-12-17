import SwiftUI
import TipKit

/// The id of every tip's Turn Off Tips action.
private let turnOffTipsActionID = "turn-off-tips"

private func turnOffTipsAction() -> Tips.Action {
    Tips.Action(id: turnOffTipsActionID, title: String(localized: "Turn Off Tips"))
}

// One tip per screen, on its main control. Each tip's `id` carries the tip
// generation (`Onboarding.tipGeneration`), so Show Welcome and Tips Again,
// which bumps it, makes every tip new to TipKit. Settings, Siri and the scan
// sheet get none.

struct TodayTip: Tip {
    let generation: Int
    var id: String { "today-tip-\(generation)" }
    var title: Text { Text("Your Day at a Glance") }
    var message: Text? {
        Text("Calories Remaining is your daily goal, minus what you’ve eaten, plus any Active Energy from Apple Health.")
    }
    var image: Image? { Image(systemName: "flame") }
    var actions: [Tips.Action] { [turnOffTipsAction()] }
}

struct LogTip: Tip {
    let generation: Int
    var id: String { "log-tip-\(generation)" }
    var title: Text { Text("Log Food") }
    var message: Text? {
        Text("Use + to add food to the meal for this time of day, or to start a new meal. Your recent foods and favourites are at the top of Add Food.")
    }
    var image: Image? { Image(systemName: "fork.knife") }
    var actions: [Tips.Action] { [turnOffTipsAction()] }
}

struct FoodsTip: Tip {
    let generation: Int
    var id: String { "foods-tip-\(generation)" }
    var title: Text { Text("Scan a Food") }
    var message: Text? {
        Text("Scan a barcode, or take photos of a nutrition label, to add a food without typing.")
    }
    var image: Image? { Image(systemName: "barcode.viewfinder") }
    var actions: [Tips.Action] { [turnOffTipsAction()] }
}

struct WeightTip: Tip {
    let generation: Int
    var id: String { "weight-tip-\(generation)" }
    var title: Text { Text("Log Your Weight") }
    var message: Text? {
        Text("Weigh in regularly. Progress is measured from your trend weight, which smooths out daily ups and downs.")
    }
    var image: Image? { Image(systemName: "scalemass") }
    var actions: [Tips.Action] { [turnOffTipsAction()] }
}

struct TrendsTip: Tip {
    let generation: Int
    var id: String { "trends-tip-\(generation)" }
    var title: Text { Text("Choose a Range") }
    var message: Text? {
        Text("See your calories and weight over a week, a month or longer.")
    }
    var image: Image? { Image(systemName: "chart.xyaxis.line") }
    var actions: [Tips.Action] { [turnOffTipsAction()] }
}

/// Attaches a screen's tip as a popover while tips are on. The popover
/// modifier is always applied (with no tip when tips are off), so turning
/// tips on or off never changes the control's identity.
private struct ScreenTipModifier<T: Tip>: ViewModifier {
    /// Optional so previews without an `Onboarding` don't crash.
    @Environment(Onboarding.self) private var onboarding: Onboarding?
    let make: (Int) -> T

    func body(content: Content) -> some View {
        let tip: T? = (onboarding?.showsTips ?? false) ? make(onboarding?.tipGeneration ?? 0) : nil
        content.popoverTip(tip) { action in
            guard action.id == turnOffTipsActionID else { return }
            onboarding?.turnOffTips()
            tip?.invalidate(reason: .tipClosed)
        }
    }
}

extension View {
    /// Shows the screen's tip on this control while screen tips are on,
    /// for example `.screenTip(TodayTip.init)`. Turn Off Tips turns every
    /// tip off on this device.
    func screenTip<T: Tip>(_ make: @escaping (Int) -> T) -> some View {
        modifier(ScreenTipModifier(make: make))
    }
}
