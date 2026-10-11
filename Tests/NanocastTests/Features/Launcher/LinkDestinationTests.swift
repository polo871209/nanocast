import Foundation
import Testing

@testable import Nanocast

struct LinkDestinationTests {
    nonisolated static let home = "/Users/nanocast-tests"

    enum Destination: Sendable {
        case web(String), deeplink(String), network(String), path(String)

        func resolved() throws -> LinkDestination {
            switch self {
            case .web(let url): .web(try #require(URL(string: url)))
            case .deeplink(let url): .deeplink(try #require(URL(string: url)))
            case .network(let url): .network(try #require(URL(string: url)))
            case .path(let path): .path(path)
            }
        }
    }

    @Test(arguments: [
        ("https://example.com", Destination.web("https://example.com")),
        ("http://example.com/a", .web("http://example.com/a")),
        ("example.com/search?q=1", .web("https://example.com/search?q=1")),
        ("sub.example.co.uk", .web("https://sub.example.co.uk")),
        ("example.com:8080/x", .web("https://example.com:8080/x")),
        ("spotify://track/1", .deeplink("spotify://track/1")),
        ("shortcuts://run-shortcut?name=Focus", .deeplink("shortcuts://run-shortcut?name=Focus")),
        ("mailto:someone@example.com", .deeplink("mailto:someone@example.com")),
        ("smb://server/share", .network("smb://server/share")),
        ("afp://server/share", .network("afp://server/share")),
        ("http://example.com/a b", .web("http://example.com/a%20b")),
        ("https://example.com/a%20b", .web("https://example.com/a%20b")),
        ("/tmp", .path("/tmp")),
        ("~/Downloads", .path(home + "/Downloads")),
        ("~", .path(home)),
        ("  ~/Projects/Nanocast  ", .path(home + "/Projects/Nanocast")),
        ("file:///Users/x/notes.md", .path("/Users/x/notes.md"))
    ])
    func aLinkResolvesToItsDestination(_ link: String, _ expected: Destination) throws {
        #expect(LinkDestination.detect(link, homeDirectory: Self.home) == (try expected.resolved()))
    }

    @Test(arguments: ["", "   ", "not a url", "{argument}", "1.5", "C:/Users/x"])
    func aLinkThatNamesNoPlaceResolvesToNothing(_ link: String) {
        #expect(LinkDestination.detect(link, homeDirectory: Self.home) == nil)
    }

    @Test func aTrailingSlashOnTheHomeDirectoryDoesNotDoubleUp() {
        #expect(
            LinkDestination.detect("~/Downloads", homeDirectory: "/Users/other/")
                == .path("/Users/other/Downloads"))
    }
}
