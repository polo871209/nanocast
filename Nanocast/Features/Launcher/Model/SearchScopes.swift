import Foundation

enum SearchScopes {
    static let defaults: [String] = [
        "/Applications",
        "/Applications/Utilities",
        "/System/Applications",
        "/System/Applications/Utilities",
        "/System/Library/CoreServices/Applications",
        // Cryptex-delivered system apps; the `/Applications` Safari is a hidden symlink.
        "/System/Volumes/Preboot/Cryptexes/App/System/Applications",
        // The one user-facing app in CoreServices, so the directory itself is no default.
        "/System/Library/CoreServices/Finder.app",
        "~/Applications"
    ]

    static func abbreviate(_ path: String) -> String {
        let trimmed = trimTrailingSlash(path)
        return (trimmed as NSString).abbreviatingWithTildeInPath
    }

    static func expand(_ path: String) -> String {
        (trimTrailingSlash(path) as NSString).expandingTildeInPath
    }

    static func normalize(_ paths: [String]) -> [String] {
        var seen = Set<String>()
        return paths.map(abbreviate).filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    private static let embeddedAppFolders = [
        "Contents/Applications", "Contents/Developer/Applications"
    ]

    struct AppBundle {
        let url: URL
        let bundle: Bundle?
        let info: [String: Any]

        init(url: URL) {
            self.url = url
            bundle = Bundle(url: url)
            info = bundle?.infoDictionary ?? [:]
        }

        var shortVersion: String { info["CFBundleShortVersionString"] as? String ?? "" }
    }

    static func bundles(in scopes: [String]) -> [AppBundle] {
        let fm = FileManager.default
        var result: [AppBundle] = []
        for scope in scopes {
            let url = URL(fileURLWithPath: expand(scope))
            if url.pathExtension == "app" {
                if fm.fileExists(atPath: url.path) { result.append(contentsOf: withEmbedded(AppBundle(url: url))) }
                continue
            }
            result.append(contentsOf: bundles(under: url, subfolderDepth: 1))
        }
        var seen = Set<String>()
        return result.filter { seen.insert($0.url.standardizedFileURL.path).inserted }
    }

    private static func bundles(
        under url: URL, subfolderDepth: Int, ancestors: Set<String> = []
    ) -> [AppBundle] {
        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue
        else { return [] }
        let resolved = url.resolvingSymlinksInPath()
        guard
            !ancestors.contains(resolved.path),
            let items = try? fm.contentsOfDirectory(
                at: resolved, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
            )
        else { return [] }
        let ancestors = ancestors.union([resolved.path])
        let scopedItems =
            items.first?.deletingLastPathComponent().path == url.path
            ? items
            : items.map {
                url.appendingPathComponent($0.lastPathComponent, isDirectory: $0.hasDirectoryPath)
            }

        var result: [AppBundle] = []
        for item in newestFirst(scopedItems) {
            if let app = item.app {
                result.append(contentsOf: withEmbedded(app, ancestors: ancestors))
            } else if subfolderDepth > 0 {
                result.append(
                    contentsOf: bundles(
                        under: item.url, subfolderDepth: subfolderDepth - 1, ancestors: ancestors))
            }
        }
        return result
    }

    private static func newestFirst(_ items: [URL]) -> [(url: URL, app: AppBundle?)] {
        items
            .map { (url: $0, app: $0.pathExtension == "app" ? AppBundle(url: $0) : nil) }
            .sorted { lhs, rhs in
                let byVersion = (lhs.app?.shortVersion ?? "").compare(
                    rhs.app?.shortVersion ?? "", options: .numeric)
                if byVersion != .orderedSame { return byVersion == .orderedDescending }
                return displayName(of: lhs.url).localizedStandardCompare(displayName(of: rhs.url))
                    == .orderedAscending
            }
    }

    private static func displayName(of url: URL) -> String {
        url.deletingPathExtension().lastPathComponent
    }

    private static func withEmbedded(_ app: AppBundle, ancestors: Set<String> = []) -> [AppBundle] {
        [app]
            + embeddedAppFolders.flatMap {
                bundles(
                    under: app.url.appendingPathComponent($0), subfolderDepth: 0, ancestors: ancestors)
            }
    }

    private static func trimTrailingSlash(_ path: String) -> String {
        var path = path.trimmingCharacters(in: .whitespaces)
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        return path
    }
}
