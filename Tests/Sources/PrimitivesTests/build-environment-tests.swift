import Foundation
import Primitives

func run_build_environment_tests() throws {
    let identifiers = BuildEnvironment.presets.map(\.identifier)
    try expect(Set(identifiers).count == identifiers.count, "preset identifiers unique")

    try expect(try BuildEnvironment(resolving: "test") == .test, "resolves a preset")
    try expect(try BuildEnvironment(resolving: "test").has(.mocked), "resolved traits")
    try expect(BuildEnvironment.test.has(.inspection) && !BuildEnvironment.public.has(.inspection), "inspection off in public builds")
    do {
        _ = try BuildEnvironment(resolving: "staging")
        try expect(false, "unknown identifier throws")
    } catch let error as BuildEnvironment.ResolutionError {
        try expect(error == .unknown("staging", known: ["local", "test", "public"]), "unknown identifier names the known ones")
    }

    let lookalike = BuildEnvironment(identifier: "test", traits: [])
    try expect(lookalike == .test, "identity is the identifier")
    try expect(Set<BuildEnvironment>([.test, lookalike]).count == 1, "hashing by identifier")

    let data = try JSONEncoder().encode([BuildEnvironment.public])
    try expect(String(decoding: data, as: UTF8.self) == "[\"public\"]", "encodes as its identifier")
    try expect(try JSONDecoder().decode([BuildEnvironment].self, from: data) == [.public], "decodes by resolving")

    try expect(Audience.internal.included(in: .local) && Audience.internal.included(in: .test), "internal in local and test")
    try expect(!Audience.internal.included(in: .public), "internal not in public")
    try expect(BuildEnvironment.presets.allSatisfy { Audience.everyone.included(in: $0) }, "everyone everywhere")
    try expect(BuildEnvironment.public.has(.indexed) && !BuildEnvironment.test.has(.indexed), "only public is indexed")
}
