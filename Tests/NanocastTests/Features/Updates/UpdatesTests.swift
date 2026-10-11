import Foundation
import Testing

@testable import Nanocast

extension UpdatesSuite {
    @Suite("Releases")
    struct UpdatesTests {
        @Test(arguments: [
            ("0.2.1", "0.2.1"), ("v0.2.1", "0.2.1"), (" 0.2.1 ", "0.2.1"),
            ("v0.11.21-3", "0.11.21-3")
        ])
        func parsesAndNormalizesReleaseTags(_ text: String, _ description: String) throws {
            let version = try #require(AppVersion(text))
            #expect(version.description == description)
        }

        @Test(arguments: [
            "0.2", "0.2.1.3", "0.2.x", "0.2.-1", "0.2.0-beta.1", "0.2.0-rc", "0.2.0-", "0.2.0-1-2",
            "", "nightly"
        ])
        func rejectsInvalidTags(_ tag: String) {
            #expect(AppVersion(tag) == nil)
        }

        @Test(arguments: [
            ("1.10.0", "1.9.0"), ("2.0.0", "1.99.99"), ("0.2.1", "0.2.0"), ("0.2.10", "0.2.9"),
            ("0.11.21-2", "0.11.21-1"), ("0.11.21-10", "0.11.21-9"), ("0.11.22-1", "0.11.21-9"),
            ("0.11.21-1", "0.11.21")
        ])
        func ordersVersionsByNumericPrecedence(_ later: String, _ earlier: String) throws {
            let newer = try #require(AppVersion(later))
            let older = try #require(AppVersion(earlier))
            #expect(newer > older)
        }

        @Test func equalVersionsAreEqual() throws {
            #expect(try #require(AppVersion("0.2.1")) == (try #require(AppVersion("0.2.1"))))
        }

        @Test func cachesVersionsAsReadableJSONStrings() throws {
            let version = try #require(AppVersion("0.2.7"))
            let data = try JSONEncoder().encode(version)
            #expect(try JSONDecoder().decode(AppVersion.self, from: data) == version)
            let text = try #require(String(bytes: data, encoding: .utf8))
            #expect(text == #""0.2.7""#)
        }

        @Test func aCorruptCachedVersionFailsToDecode() {
            #expect(throws: DecodingError.self) {
                _ = try JSONDecoder().decode(AppVersion.self, from: Data(#""junk""#.utf8))
            }
        }

        @Test(arguments: [
            (String?.some("com.nanocast.app"), ReleaseChannel.stable, true),
            ("com.nanocast.app.dev", .development, false),
            ("com.nanocast.app.beta", .development, false),
            (String?.none, .development, false)
        ])
        func bundleIdentitySelectsWhetherTheAppUpdates(
            _ bundleID: String?, _ expected: ReleaseChannel, _ updates: Bool
        ) {
            let channel = ReleaseChannel(bundleID: bundleID)
            #expect(channel == expected)
            #expect(channel.updatesItself == updates)
        }

        @Test(arguments: [
            (ReleaseChannel.stable, false, true), (.stable, true, false),
            (.development, true, false), (.development, false, false)
        ])
        func channelsAcceptOnlyTheirOwnReleases(_ channel: ReleaseChannel, _ prerelease: Bool, _ accepts: Bool) {
            #expect(channel.accepts(prerelease: prerelease) == accepts)
        }

        @Test func theLatestStableReleaseKeepsItsPublishedMetadata() throws {
            let expected = try #require(AppVersion("0.3.0"))
            let release = try #require(ReleaseFeed.newest(from: channelFeed, channel: .stable))
            #expect(release.version == expected)
            #expect(release.tag == "v0.3.0")
            #expect(release.assetSize == 1024)
            #expect(release.assetURL.lastPathComponent == "Nanocast-0.3.0.zip")
            #expect(release.publishedAt != nil)
        }

        @Test func developmentNeverGetsAnOfferEvenWhenTheFeedHasReleases() throws {
            #expect(try ReleaseFeed.newest(from: channelFeed, channel: .development) == nil)
        }

        @Test(arguments: [Data(), Data("not json".utf8), Data("[]".utf8)])
        func invalidOrEmptyReleaseFeedsHaveNoOffer(_ body: Data) {
            #expect(ReleaseFeed.newest(from: body, channel: .stable) == nil)
        }

        @Test(arguments: [
            Release(tag: "v0.3.0", draft: true), Release(tag: "v0.3.0", assets: []),
            Release(tag: "v0.3.0", assets: ["Nanocast-0.3.0.dmg"]),
            Release(tag: "nightly"), Release(tag: "v0.3.0-beta.1")
        ])
        private func theFeedSkipsUninstallableReleases(_ release: Release) throws {
            let body = try JSONEncoder().encode([release])
            #expect(ReleaseFeed.newest(from: body, channel: .stable) == nil)
        }

        @Test func aBadEntryDoesNotHideAnInstallableRelease() throws {
            let body = try JSONEncoder().encode([Release(tag: "v0.3.0"), Release(tag: "junk")])
            let expected = try #require(AppVersion("0.3.0"))
            let release = try #require(ReleaseFeed.newest(from: body, channel: .stable))
            #expect(release.version == expected)
        }

        @Test(arguments: [
            (String?.some("0.3.0"), "0.2.0", true), ("0.2.0", "0.2.0", false),
            (String?.none, "0.2.0", false), ("0.3.0", "0.4.0", false)
        ])
        func onlyAReleaseNewerThanTheRunningVersionIsOffered(
            _ candidate: String?, _ installed: String, _ offered: Bool
        ) throws {
            let running = try #require(AppVersion(installed))
            let latest = try candidate.map { text in
                let version = try #require(AppVersion(text))
                let url = try #require(URL(string: "https://example.invalid/a.zip"))
                return AvailableRelease(
                    version: version, tag: "v\(text)", assetURL: url, assetSize: 1, publishedAt: nil)
            }
            let offer = ReleaseFeed.offer(latest, running: running)
            if offered {
                let release = try #require(offer)
                #expect(release.version == latest?.version)
            } else {
                #expect(offer == nil)
            }
        }

        @Test func anAppleSystemAppIsNotTrusted() {
            let calculator = URL(filePath: "/System/Applications/Calculator.app", directoryHint: .isDirectory)
            #expect(FileManager.default.fileExists(atPath: calculator.path))
            #expect(BundleSignature.trustedHash(of: calculator) == nil)
        }

        @Test func nothingIsTrustedWithoutASealToCheck() {
            #expect(BundleSignature.trustedHash(of: URL(filePath: "/nonexistent.app")) == nil)
        }

        private struct Release: Encodable, Sendable {
            struct Asset: Encodable, Sendable {
                let name: String
                let size = 1024
                let downloadURL: String

                init(name: String) {
                    self.name = name
                    downloadURL = "https://example.invalid/\(name)"
                }

                private enum CodingKeys: String, CodingKey {
                    case name, size
                    case downloadURL = "browser_download_url"
                }
            }

            let tag: String
            var prerelease = false
            var draft = false
            var assets: [Asset]
            let publishedAt = "2026-01-05T12:00:00Z"

            init(
                tag: String, prerelease: Bool = false, draft: Bool = false, assets: [String]? = nil
            ) {
                self.tag = tag
                self.prerelease = prerelease
                self.draft = draft
                self.assets = (assets ?? ["Nanocast-\(tag.dropFirst()).zip"]).map(Asset.init(name:))
            }

            private enum CodingKeys: String, CodingKey {
                case tag = "tag_name"
                case prerelease, draft, assets
                case publishedAt = "published_at"
            }
        }

        private var channelFeed: Data {
            get throws {
                try JSONEncoder().encode([
                    Release(tag: "v0.2.0"), Release(tag: "v0.3.0"),
                    Release(tag: "v0.4.0", prerelease: true)
                ])
            }
        }
    }
}
