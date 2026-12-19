import Foundation
import Primitives

func test_partial_date_parsing() throws {
    try expect(try PartialDate(parsing: "2025-01-06") == PartialDate(year: 2025, month: 1, day: 6), "full date")
    try expect(try PartialDate(parsing: " 2025-01 ") == PartialDate(year: 2025, month: 1), "month precision, trimmed")
    try expect(try PartialDate(parsing: "2025") == PartialDate(year: 2025), "year precision")
    for bad in ["", "2025-1-6", "25-01-06", "2025-02-30", "2025-13", "2025/01/06", "2025-01-06-01", "２０２５"] {
        do {
            _ = try PartialDate(parsing: bad)
            try expect(false, "'\(bad)' parsed")
        } catch is DateSpecificationError {}
    }
    try expect(try PartialDate(parsing: "0999-03-04").iso == "0999-03-04", "iso pads every part")
    try expect(try PartialDate(year: 2025, month: 7).iso == "2025-07", "iso follows the precision")
    let now = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15T08:00:00Z
    try expect(PartialDate.today(in: TimeZone(identifier: "UTC")!, now: now).iso == "2027-01-15", "today in UTC")
    try expect(PartialDate.today(in: TimeZone(identifier: "Pacific/Kiritimati")!, now: now).iso == "2027-01-15", "today east of UTC")
    try expect(PartialDate.today(in: TimeZone(identifier: "Pacific/Honolulu")!, now: now).iso == "2027-01-14", "today west of UTC")
}

func test_date_distance() throws {
    func date(_ text: String) throws -> PartialDate { try PartialDate(parsing: text) }

    let short = try DateDistance(from: date("2025-01-11"), to: date("2025-01-30"))
    try expect(short.days == 19 && short.weeks == 2 && short.months == 0 && short.years == 0, "19 days, 2 whole weeks")
    try expect(short.breakdown == .init(years: 0, months: 0, days: 19), "breakdown in days")

    let birthday = try DateDistance(from: date("1998-01-06"), to: date("2026-12-19"))
    try expect(birthday.years == 28 && birthday.months == 347, "28 years, 347 months")
    try expect(birthday.breakdown == .init(years: 28, months: 11, days: 13), "28 years, 11 months, 13 days")

    let leap = try DateDistance(from: date("2024-02-28"), to: date("2024-03-01"))
    try expect(leap.days == 2, "leap day counted")

    let back = try DateDistance(from: date("2025-01-30"), to: date("2025-01-11"))
    try expect(back.days == -19 && back.weeks == -2, "backwards is negative, weeks toward zero")

    let same = try DateDistance(from: date("2025-01-01"), to: date("2025-01-01"))
    try expect(same.days == 0, "until the same day is zero")
    let through = try DateDistance(from: date("2025-01-01"), to: date("2025-01-01"), inclusive: true)
    try expect(through.days == 1, "through the same day is one")
    let throughBack = try DateDistance(from: date("2025-01-30"), to: date("2025-01-11"), inclusive: true)
    try expect(throughBack.days == -20, "through, backwards, grows away from the start")

    do {
        _ = try DateDistance(from: date("2025-01"), to: date("2025-02-01"))
        try expect(false, "a month-precision date was accepted")
    } catch is DateSpecificationError {}

    let encoded = try JSONEncoder().encode(short)
    try expect(try JSONDecoder().decode(DateDistance.self, from: encoded) == short, "survives JSON")
}
