import Foundation
import Testing

@testable import Nanocast

extension PlatformSuite {
    @Suite("App Name")
    struct AppNameTests {
        @Test(arguments: ["", "   ", "\n\t"])
        func blankDisplayNamesAreAbsent(_ name: String) {
            #expect(AppDisplayName.named(name) == nil)
        }

        @Test func namesRequireATrimmedString() {
            #expect(AppDisplayName.named(nil) == nil)
            #expect(AppDisplayName.named(42) == nil)
            #expect(AppDisplayName.named("  Paw  ") == "Paw")
        }

        @Test(
            arguments: [
                (["CFBundleDisplayName": "", "CFBundleName": "RapidAPI"], "RapidAPI"),
                (["CFBundleDisplayName": "Shown", "CFBundleName": "Internal"], "Shown"),
                (["CFBundleDisplayName": " ", "CFBundleName": ""], nil),
                (
                    [
                        "CFBundleDisplayName-macos": "Image Playground", "CFBundleDisplayName": "Playground",
                        "CFBundleName": "Image Playground"
                    ], "Image Playground"
                ),
                (["CFBundleDisplayName-macos": "", "CFBundleDisplayName": "Playground"], "Playground"),
                (["CFBundleDisplayName": "Shown", "CFBundleName-macos": "Internal"], "Shown")
            ] as [([String: String], String?)])
        func infoLooksForTheBestUsableName(_ info: [String: String], _ expected: String?) {
            #expect(AppDisplayName.inInfo(info) == expected)
        }

        @Test(arguments: [
            (
                "RapidAPI.app",
                [
                    "CFBundleDisplayName": "", "CFBundleName": "RapidAPI",
                    "CFBundleIdentifier": "com.luckymarmot.Paw"
                ], "RapidAPI"
            ),
            ("Mystery.app", ["CFBundleIdentifier": "com.example.mystery"], "Mystery"),
            (
                "Ghost.app",
                [
                    "CFBundleDisplayName": "  ", "CFBundleName": "",
                    "CFBundleIdentifier": "com.example.ghost"
                ], "Ghost"
            )
        ])
        func installedNamesFallBackThroughThePlistToTheFilename(
            _ filename: String, _ info: [String: String], _ expected: String
        ) throws {
            let scratch = try ScratchDirectory("app-name")
            let url = scratch.url.appending(path: filename)
            try writePlist(info, to: url.appending(path: "Contents/Info.plist"))
            let bundle = try #require(Bundle(url: url))
            #expect(bundle.installedAppName == expected)
        }

        @Test(arguments: [
            ("Calculator.app", ["de": ["CFBundleDisplayName": "Rechner"]], ["Calculator"]),
            (
                "Activity Monitor.app",
                ["zh_CN": ["CFBundleName": "活动监视器"], "en": ["CFBundleName": "Activity Monitor"]],
                ["Activity Monitor"]
            ),
            ("Print Center.app", ["en_GB": ["CFBundleName": "Print Centre"]], ["Print Center"]),
            (
                "VoiceMemos.app", ["en": ["CFBundleName": "Voice Memos"], "ru": ["CFBundleName": "Диктофон"]],
                ["Voice Memos"]
            ),
            ("TrackpadExtension.appex", ["en": ["CFBundleDisplayName": "Trackpad"]], ["Trackpad"])
        ])
        func onlyTheEnglishNameIsIndexed(
            _ filename: String, _ table: [String: [String: String]], _ expected: [String]
        ) throws {
            let scratch = try ScratchDirectory("english-name")
            let url = try localizedBundle(filename, in: scratch, table: table)
            #expect(names(of: url) == expected)
        }

        @Test(
            arguments: [
                ("English", ["Voice Memos"]), ("de", ["Voice Memos", "VoiceMemos"]),
                (nil, ["Voice Memos", "VoiceMemos"])
            ] as [(String?, [String])])
        func aNonEnglishBaseNameStaysSearchableAfterItsEnglishName(
            _ region: String?, _ expected: [String]
        )
            throws
        {
            let scratch = try ScratchDirectory("voice-memos")
            let url = try localizedBundle(
                "VoiceMemos.app", in: scratch,
                table: ["en": ["CFBundleName": "Voice Memos"], "ru": ["CFBundleName": "Диктофон"]])
            #expect(names(of: url, region: region) == expected)
        }

        @Test func englishStringsNameTheBundle() throws {
            let scratch = try ScratchDirectory("english-strings")
            let url = scratch.url.appending(path: "EnglishStrings.app")
            try writeDisplayName("English Strings", language: "en", in: url)
            #expect(names(of: url) == ["English Strings"])
        }

        private func localizedBundle(
            _ filename: String, in scratch: ScratchDirectory, table: [String: [String: String]]
        ) throws -> URL {
            let url = scratch.url.appending(path: filename)
            try writePlist(table, to: url.appending(path: "Contents/Resources/InfoPlist.loctable"))
            return url
        }

        private func writeDisplayName(_ name: String, language: String, in app: URL) throws {
            let folder = app.appending(path: "Contents/Resources/\(language).lproj")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data("\"CFBundleDisplayName\" = \"\(name)\";\n".utf8)
                .write(to: folder.appending(path: "InfoPlist.strings"))
        }

        private func writePlist(_ plist: Any, to url: URL) throws {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: url)
        }

        private func names(of url: URL, region: String? = "en") -> [String] {
            BundleEnglishName.names(
                for: url, base: url.deletingPathExtension().lastPathComponent, developmentRegion: region)
        }
    }
}
