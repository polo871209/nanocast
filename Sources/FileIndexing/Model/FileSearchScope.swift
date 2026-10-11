import Foundation

public enum FileSearchScope {
    public static let defaultScopes = ["~"]

    public static func expand(_ scope: String, homeDirectory: URL) -> URL {
        guard scope.hasPrefix("~") else {
            return URL(filePath: scope, directoryHint: .isDirectory).standardizedFileURL
        }
        let relative = String(scope.dropFirst()).trimmingPrefix("/")
        guard !relative.isEmpty else { return homeDirectory.standardizedFileURL }
        return homeDirectory.appending(path: relative, directoryHint: .isDirectory)
            .standardizedFileURL
    }

    public static func abbreviate(_ path: String, homeDirectory: URL) -> String {
        let home = homeDirectory.standardizedFileURL.path
        if path == home { return "~" }
        guard path.hasPrefix(home + "/") else { return path }
        return "~" + path.dropFirst(home.count)
    }

    public static func normalize(_ scopes: [String], homeDirectory: URL) -> [String] {
        var seen = Set<String>()
        return scopes.compactMap { scope in
            let path = expand(scope, homeDirectory: homeDirectory).path
            return seen.insert(path).inserted ? abbreviate(path, homeDirectory: homeDirectory) : nil
        }
    }

    static func roots(for scopes: [String], homeDirectory: URL) -> [String] {
        var seen = Set<String>()
        let paths = scopes.map { expand($0, homeDirectory: homeDirectory).path }
            .filter { seen.insert($0).inserted }
        return paths.filter { path in
            !paths.contains { $0 != path && contains($0, path) }
        }
    }

    public static func contains(_ root: String, _ path: String) -> Bool {
        path == root || path.hasPrefix(root == "/" ? "/" : root + "/")
    }
}
