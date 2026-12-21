import Foundation
import Testing

/// The packed `hello` from `nanocast-extensions`, a private repo, so what runs it is opt-in.
enum HelloBundle {
    static let requirement: Comment = "NANOCAST_TEST_HELLO_BUNDLE names a packed hello.tcext"

    private static let path = ProcessInfo.processInfo.environment["NANOCAST_TEST_HELLO_BUNDLE"]

    static var isAvailable: Bool { path != nil }

    static func url() throws -> URL { URL(filePath: try #require(path)) }

    static func executable() throws -> URL { try url().appending(path: "Contents/MacOS/hello") }
}
