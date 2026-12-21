import Foundation
import Testing

@testable import Nanocast

extension PlatformSuite {
    @Suite("Helper Executable")
    struct HelperExecutableTests {
        @Test(arguments: [HelperExecutable.clipboard, HelperExecutable.fileIndex, HelperExecutable.dictation])
        func eachHelperIsExecutable(_ url: URL) {
            #expect(FileManager.default.isExecutableFile(atPath: url.path))
        }
    }
}
