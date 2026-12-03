import Foundation
import Testing
import HealthCore
@testable import HealthTracker

struct HealthTrackerTests {
    @Test func summarizerIsReachableFromApp() {
        let samples = [HealthSample(date: Date(), value: 70)]
        let summaries = DailySummarizer.summarize(samples, calendar: .current)
        #expect(summaries.count == 1)
    }
}
