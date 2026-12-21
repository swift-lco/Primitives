import Foundation
import Primitives

private struct Amount: CodableInvariant, Equatable {
    enum Error: Swift.Error, Equatable { case negative }
    let raw: Decimal

    init(_ raw: Decimal) throws(Error) {
        guard raw >= 0 else { throw .negative }
        self.raw = raw
    }
}

private struct Moment: CodableInvariant, Equatable {
    let raw: Date
    init(_ raw: Date) { self.raw = raw }
}

private struct Link: CodableInvariant, Equatable {
    let raw: URL
    init(_ raw: URL) { self.raw = raw }
}

private struct Payload: CodableInvariant, Equatable {
    let raw: Data
    init(_ raw: Data) { self.raw = raw }
}

private struct Label: CodableInvariant, Equatable {
    let raw: String
    init(_ raw: String) { self.raw = raw }
}

private struct Tags: CodableInvariant, Equatable {
    let raw: [String]
    init(_ raw: [String]) { self.raw = raw }
}

private struct Limit: CodableInvariant, Equatable {
    let raw: Int?
    init(_ raw: Int?) { self.raw = raw }
}

private struct Span: CodableInvariant, Equatable {
    struct Raw: Codable, Equatable {
        var from: Int
        var to: Int
        var note: String?
    }

    let raw: Raw
    init(_ raw: Raw) { self.raw = raw }
}

private struct Box<Value: Codable>: Codable {
    let value: Value
}

private func coders() -> (encoder: JSONEncoder, decoder: JSONDecoder) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    encoder.dateEncodingStrategy = .iso8601
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return (encoder, decoder)
}

/// The invariant is written exactly like its raw value, in a field and on its own, and read back.
private func expect_wire<Value: CodableInvariant & Equatable>(
    _ value: Value,
    _ json: String,
    _ name: String
) throws {
    let (encoder, decoder) = coders()
    let field = #"{"value":\#(json)}"#

    try expect(try String(decoding: encoder.encode(value), as: UTF8.self) == json, "\(name): on its own")
    try expect(try String(decoding: encoder.encode(Box(value: value)), as: UTF8.self) == field, "\(name): in a field")
    try expect(
        try String(decoding: encoder.encode(Box(value: value.raw)), as: UTF8.self) == field,
        "\(name): the same as its raw value"
    )
    try expect(try decoder.decode(Value.self, from: Data(json.utf8)) == value, "\(name): read on its own")
    try expect(
        try decoder.decode(Box<Value>.self, from: Data(field.utf8)).value == value,
        "\(name): read from a field"
    )
}

/// These four are only written in their usual form when the coder itself sees their type.
func test_codable_invariant_special_raws() throws {
    try expect_wire(Amount(Decimal(string: "12.5")!), "12.5", "decimal")
    try expect_wire(Moment(Date(timeIntervalSince1970: 0)), #""1970-01-01T00:00:00Z""#, "date")
    try expect_wire(Link(URL(string: "https://example.com/a")!), #""https://example.com/a""#, "url")
    try expect_wire(Payload(Data([1, 2, 3])), #""AQID""#, "data")
}

func test_codable_invariant_plain_raws() throws {
    try expect_wire(Label("a b"), #""a b""#, "string")
    try expect_wire(Tags(["a", "b"]), #"["a","b"]"#, "array")
    try expect_wire(Limit(3), "3", "optional")
    try expect_wire(Span(.init(from: 1, to: 2)), #"{"from":1,"to":2}"#, "struct")
    try expect_wire(YearQuarter(year: 2026, quarter: 2), #"{"quarter":2,"year":2026}"#, "year quarter")
}

func test_codable_invariant_null() throws {
    let (encoder, decoder) = coders()
    let json = #"{"value":null}"#

    try expect(try String(decoding: encoder.encode(Box(value: Limit(nil))), as: UTF8.self) == json, "nil is written as null")
    try expect(try decoder.decode(Box<Limit>.self, from: Data(json.utf8)).value == Limit(nil), "null is read as nil")
}

func test_codable_invariant_refusal() throws {
    do {
        _ = try JSONDecoder().decode(Box<Amount>.self, from: Data(#"{"value":-1}"#.utf8))
        try expect(false, "a raw value that breaks the invariant must be refused")
    } catch DecodingError.dataCorrupted(let context) {
        try expect(context.codingPath.map(\.stringValue) == ["value"], "the refusal names the field")
        try expect(context.underlyingError as? Amount.Error == .negative, "the refusal keeps the typed error")
    }
}
