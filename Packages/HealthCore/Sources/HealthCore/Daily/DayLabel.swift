import Foundation

/// How the Log's day bar names the day it shows, relative to today: the
/// app turns `today`, `yesterday` and `tomorrow` into words and formats a
/// `date` with its weekday ("Tue, Dec 15"), adding the year only when it
/// isn't today's.
public enum DayLabel: Equatable, Sendable {
    case today
    case yesterday
    case tomorrow
    /// Any other day: its weekday and date, with the year when
    /// `includesYear`.
    case date(includesYear: Bool)

    public init(_ day: LoggedDay, today: LoggedDay) {
        switch day {
        case today: self = .today
        case today.adding(days: -1): self = .yesterday
        case today.adding(days: 1): self = .tomorrow
        default: self = .date(includesYear: day.year != today.year)
        }
    }
}
