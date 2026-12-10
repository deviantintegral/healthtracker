import SwiftUI

/// The medical disclaimer, in one place so the welcome and Settings > About
/// show the same words. Callers add their own accessibility identifier.
struct MedicalDisclaimer: View {
    var body: some View {
        Text("HealthTracker isn’t a doctor and doesn’t give medical advice. Its numbers, including calorie and weight goal recommendations, are estimates. Talk to a health professional before you change how you eat, especially before you set a weight goal.")
    }
}

#Preview {
    MedicalDisclaimer()
        .padding()
}
