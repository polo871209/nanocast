import Foundation
import Testing

@testable import Nanocast

struct NodeScript {
    let executable: URL
    let node: URL

    /// A test host inherits no shell PATH, so a launch that leads with this folder finds `node`.
    init(_ fixture: String, in scratch: ScratchDirectory, named name: String) throws {
        let bin = scratch.url.appending(path: "bin", directoryHint: .isDirectory)
        executable = bin.appending(path: name)
        node = bin.appending(path: "node")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Fixture.url(fixture), to: executable)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
        let found = try #require(Self.locateNode(), "the stub needs Node")
        try FileManager.default.createSymbolicLink(at: node, withDestinationURL: found)
    }

    private static func locateNode() -> URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let folders =
            (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init)
            + ["/opt/homebrew/bin", "/usr/local/bin", home + "/.local/share/mise/shims"]
        return folders.map { URL(filePath: $0).appending(path: "node") }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }
}
