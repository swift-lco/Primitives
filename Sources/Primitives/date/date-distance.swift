import Foundation

public extension PartialDate {
    /// Parses `yyyy`, `yyyy-MM` or `yyyy-MM-dd` (ASCII digits, zero-padded month and day),
    /// validated like the other initializers: `2025-02-30` is refused.
    init(parsing text: String) throws(DateSpecificationError) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let parts = trimmed.split(separator: "-", omittingEmptySubsequences: false)
        let widths = [4, 2, 2]
        guard (1...3).contains(parts.count),
              parts.enumerated().allSatisfy({ index, part in
                  part.count == widths[index] && part.allSatisfy { $0.isASCII && $0.isNumber }
              })
        else { throw .unparsableDate(text) }
        let numbers = parts.compactMap { Int($0) }
        switch numbers.count {
        case 1: self.init(year: numbers[0])
        case 2: try self.init(year: numbers[0], month: numbers[1])
        default: try self.init(year: numbers[0], month: numbers[1], day: numbers[2])
        }
    }

    /// Today as a calendar date in `timezone`.
    static func today(
        in timezone: TimeZone = .current,
        now: Date = Date()
    ) -> PartialDate {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timezone
        let parts = calendar.dateComponents([.year, .month, .day], from: now)
        // A calendar's own components are always a valid date.
        return try! PartialDate(year: parts.year!, month: parts.month!, day: parts.day!)
    }

    /// `yyyy`, `yyyy-MM` or `yyyy-MM-dd`, as precise as the date; empty for an empty date.
    var iso: String {
        func pad(_ value: Int, _ width: Int) -> String {
            let text = String(value)
            return String(repeating: "0", count: max(0, width - text.count)) + text
        }
        switch (year, month, day) {
        case let (year?, month?, day?): return "\(pad(year, 4))-\(pad(month, 2))-\(pad(day, 2))"
        case let (year?, month?, nil): return "\(pad(year, 4))-\(pad(month, 2))"
        case let (year?, nil, nil): return pad(year, 4)
        default: return ""
        }
    }
}

/// The distance between two calendar dates, counted on the Gregorian calendar (no time of day,
/// no timezone: both are whole days). Negative when `end` is before `start`.
///
/// `inclusive` counts the end day too ("through" instead of "until"): 2025-01-01 through
/// 2025-01-01 is one day, until it is zero. It moves the end one day further from the start,
/// so a backwards distance grows by one day as well.
public struct DateDistance: Sendable, Equatable, Codable {
    public let start: PartialDate
    public let end: PartialDate
    public let inclusive: Bool
    /// Whole days.
    public let days: Int
    /// Whole weeks (`days / 7`, toward zero).
    public let weeks: Int
    /// Whole calendar months.
    public let months: Int
    /// Whole calendar years.
    public let years: Int
    /// Years, then months, then days.
    public let breakdown: Breakdown

    public struct Breakdown: Sendable, Equatable, Codable {
        public let years: Int
        public let months: Int
        public let days: Int

        public init(years: Int, months: Int, days: Int) {
            self.years = years
            self.months = months
            self.days = days
        }
    }

    /// Both dates must be complete (day precision).
    public init(
        from start: PartialDate,
        to end: PartialDate,
        inclusive: Bool = false
    ) throws(DateSpecificationError) {
        let utc = TimeZone(identifier: "UTC")!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let from = try start.resolve(in: utc)
        var to = try end.resolve(in: utc)
        if inclusive {
            to = calendar.date(byAdding: .day, value: to < from ? -1 : 1, to: to)!
        }
        let single = { (component: Calendar.Component) -> Int in
            calendar.dateComponents([component], from: from, to: to).value(for: component) ?? 0
        }
        let parts = calendar.dateComponents([.year, .month, .day], from: from, to: to)

        self.start = start
        self.end = end
        self.inclusive = inclusive
        days = single(.day)
        weeks = days / 7
        months = single(.month)
        years = single(.year)
        breakdown = Breakdown(years: parts.year ?? 0, months: parts.month ?? 0, days: parts.day ?? 0)
    }
}
