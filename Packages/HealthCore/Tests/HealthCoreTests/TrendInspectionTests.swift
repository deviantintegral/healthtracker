import Foundation
import Testing
import HealthCore

/// Thursday 3 December 2026.
private let today = LoggedDay(year: 2026, month: 12, day: 3)

private func report(_ range: TrendRange) -> TrendReport {
    TrendReport.make(
        range: range,
        today: today,
        firstWeekday: 1,
        days: [],
        weighIns: [],
        timeZone: TimeZone(identifier: "UTC")!
    )
}

struct TrendInspectionTests {
    @Test func inspectsTheLatestBucketUnlessOneInRangeIsSelected() {
        let month = report(.month)
        #expect(month.inspectedBucket(nil)?.end == today)
        #expect(month.inspectedBucket(nil) == month.buckets.last)

        let sixMonths = report(.sixMonths)
        let latest = sixMonths.inspectedBucket(nil)
        #expect(latest == sixMonths.buckets.last)
        #expect(latest?.isWeek == true)
        #expect(latest?.contains(today) == true)

        let earlier = sixMonths.buckets[5]
        #expect(sixMonths.inspectedBucket(earlier) == earlier)

        // A day bucket from the month range isn't one of the weekly buckets.
        let stale = month.buckets[3]
        #expect(sixMonths.inspectedBucket(stale) == sixMonths.buckets.last)
    }

    @Test func stepsThroughBucketsAndStopsAtTheEnds() {
        let report = report(.sixMonths)
        let buckets = report.buckets
        #expect(buckets.count > 3)

        #expect(report.bucket(before: buckets[2]) == buckets[1])
        #expect(report.bucket(after: buckets[2]) == buckets[3])
        #expect(report.bucket(before: buckets[0]) == nil)
        #expect(report.bucket(after: buckets[buckets.count - 1]) == nil)
        #expect(report.bucket(before: buckets[buckets.count - 1]) == buckets[buckets.count - 2])
        #expect(report.bucket(after: buckets[0]) == buckets[1])
    }

    @Test func bucketsOutsideTheRangeHaveNoNeighbours() {
        let weekly = report(.sixMonths)
        let outside = report(.month).buckets[3]
        #expect(weekly.bucket(before: outside) == nil)
        #expect(weekly.bucket(after: outside) == nil)
    }
}
