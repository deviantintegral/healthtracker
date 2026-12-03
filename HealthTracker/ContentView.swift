import SwiftUI
import HealthCore

struct ContentView: View {
    private let summaries: [DailySummary] = {
        let now = Date()
        let yesterday = now.addingTimeInterval(-86_400)
        let samples = [
            HealthSample(date: yesterday, value: 62),
            HealthSample(date: now, value: 70),
            HealthSample(date: now, value: 74),
        ]
        return DailySummarizer.summarize(samples, calendar: .current)
    }()

    var body: some View {
        NavigationStack {
            List(summaries, id: \.day) { summary in
                Text(summary.average.formatted())
            }
            .navigationTitle("HealthTracker")
        }
    }
}

#Preview {
    ContentView()
}
