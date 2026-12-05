import Foundation

/// A build: which one it is (`identifier`) and how it behaves (`traits`).
/// What a build contains is decided by the content's `Audience` against
/// these traits, and behaviour reads traits (`has(.mocked)`), so a new build
/// is one more preset with no edits to content.
///
/// Identity is the identifier: two values with the same identifier are the
/// same build. Configuration names a build by identifier
/// (`SITE_ENVIRONMENT=test`), resolved through `presets`.
public struct BuildEnvironment:
    Sendable,
    CustomStringConvertible
{
    public struct Identifier:
        StringIdentifier
    {
        public let rawValue: String

        public init(
            rawValue: String
        ) {
            self.rawValue = rawValue
        }
    }

    public enum Trait:
        String,
        Sendable,
        Hashable,
        Codable,
        CaseIterable
    {
        /// Includes content whose audience is `.internal`: test-only pages,
        /// specimens, previews.
        case internal_content
        /// Forms answer from mocks; no live endpoints are called.
        case mocked
        /// Robots and sitemaps allow indexing.
        case indexed
        /// Analytics tags are rendered.
        case analytics
        /// Debug output and build banners.
        case diagnostics
        /// The build inspector: a panel on every page (this page, the site
        /// tree with hidden pages, the diagnostics findings) and `/_build/`
        /// reports. Never in a build that is served publicly.
        case inspection
    }

    public enum ResolutionError:
        Error,
        Sendable,
        Equatable,
        LocalizedError
    {
        case unknown(Identifier, known: [Identifier])

        public var errorDescription: String? {
            switch self {
            case .unknown(let identifier, let known):
                return "Unknown build '\(identifier.rawValue)'; known: \(known.map(\.rawValue).joined(separator: ", "))"
            }
        }
    }

    public let identifier: Identifier
    public let traits: Set<Trait>

    public init(
        identifier: Identifier,
        traits: Set<Trait>
    ) {
        self.identifier = identifier
        self.traits = traits
    }

    /// The preset named `identifier`.
    public init(
        resolving identifier: Identifier,
        in presets: [BuildEnvironment] = BuildEnvironment.presets
    ) throws {
        guard let preset = presets.first(where: { $0.identifier == identifier }) else {
            throw ResolutionError.unknown(identifier, known: presets.map(\.identifier))
        }
        self = preset
    }

    public func has(
        _ trait: Trait
    ) -> Bool {
        traits.contains(trait)
    }

    public var description: String {
        identifier.rawValue
    }

    /// A developer's machine: internal content, mocks, diagnostics, the
    /// inspector.
    public static let local = BuildEnvironment(
        identifier: "local",
        traits: [.internal_content, .mocked, .diagnostics, .inspection]
    )

    /// The test build: internal content, mocks and the inspector.
    public static let test = BuildEnvironment(
        identifier: "test",
        traits: [.internal_content, .mocked, .inspection]
    )

    /// The live build: public content, indexed, with analytics.
    public static let `public` = BuildEnvironment(
        identifier: "public",
        traits: [.indexed, .analytics]
    )

    /// The known builds, by identifier.
    public static let presets: [BuildEnvironment] = [.local, .test, .public]
}

extension BuildEnvironment: Hashable {
    public static func == (
        lhs: BuildEnvironment,
        rhs: BuildEnvironment
    ) -> Bool {
        lhs.identifier == rhs.identifier
    }

    public func hash(
        into hasher: inout Hasher
    ) {
        hasher.combine(identifier)
    }
}

/// Encodes as its identifier (`"test"`), decodes by resolving a preset.
extension BuildEnvironment: Codable {
    public init(
        from decoder: any Decoder
    ) throws {
        let container = try decoder.singleValueContainer()
        try self.init(resolving: Identifier(rawValue: try container.decode(String.self)))
    }

    public func encode(
        to encoder: any Encoder
    ) throws {
        var container = encoder.singleValueContainer()
        try container.encode(identifier.rawValue)
    }
}

/// Who content is for. A build includes it when the audience fits the
/// build's traits: `.internal` needs `.internal_content`.
public enum Audience:
    String,
    Sendable,
    Hashable,
    Codable,
    CaseIterable
{
    case everyone
    case `internal`

    public func included(
        in build: BuildEnvironment
    ) -> Bool {
        switch self {
        case .everyone:
            return true
        case .internal:
            return build.has(.internal_content)
        }
    }
}
