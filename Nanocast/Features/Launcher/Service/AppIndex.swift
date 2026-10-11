import AppKit
import CoreServices

struct AppEntry: Identifiable, Hashable, Sendable {
    enum Kind: String, CaseIterable, Sendable {
        case application
        case systemSettings
        case command
        case customCommand
        case systemAction
        case windowCommand
        case windowLayout
        case windowRoom

        var descriptor: KindDescriptor {
            switch self {
            case .application:
                return KindDescriptor(
                    label: "Application", sectionTitle: "Applications",
                    openVerb: "Open Application", canHideFromSearch: true,
                    canRevealInFinder: true, canDragOut: true, isSymbolIcon: false, rankPriority: 4)
            case .systemSettings:
                return KindDescriptor(
                    label: "System Setting", sectionTitle: "System Settings",
                    openVerb: "Open System Setting", canHideFromSearch: true,
                    canRevealInFinder: true, canDragOut: false, isSymbolIcon: false, rankPriority: 1)
            case .command:
                return KindDescriptor(
                    label: "Command", sectionTitle: "Commands",
                    openVerb: "Run Command", canHideFromSearch: true,
                    canRevealInFinder: false, canDragOut: false, isSymbolIcon: true, rankPriority: 3)
            case .customCommand:
                return KindDescriptor(
                    label: "Custom Command", sectionTitle: "Custom Commands",
                    openVerb: "Run Custom Command", canHideFromSearch: false,
                    canRevealInFinder: false, canDragOut: false, isSymbolIcon: true, rankPriority: 3)
            case .systemAction:
                return KindDescriptor(
                    label: "System Action", sectionTitle: "System Actions",
                    openVerb: "Run System Action", canHideFromSearch: true,
                    canRevealInFinder: false, canDragOut: false, isSymbolIcon: true, rankPriority: 3)
            case .windowCommand:
                return KindDescriptor(
                    label: "Window Command", sectionTitle: "Window Management",
                    openVerb: "Move Window", canHideFromSearch: true,
                    canRevealInFinder: false, canDragOut: false, isSymbolIcon: true, rankPriority: 3)
            case .windowLayout:
                return KindDescriptor(
                    label: "Window Layout", sectionTitle: "Window Layouts",
                    openVerb: "Arrange Windows", canHideFromSearch: true,
                    canRevealInFinder: false, canDragOut: false, isSymbolIcon: true, rankPriority: 3)
            case .windowRoom:
                return KindDescriptor(
                    label: "Room", sectionTitle: "Rooms", openVerb: "Enter Room",
                    canHideFromSearch: true, canRevealInFinder: false, canDragOut: false,
                    isSymbolIcon: true, rankPriority: 3)
            }
        }
    }

    struct KindDescriptor: Sendable {
        let label: String
        let sectionTitle: String
        let openVerb: String
        let canHideFromSearch: Bool
        let canRevealInFinder: Bool
        let canDragOut: Bool
        let isSymbolIcon: Bool
        let rankPriority: Int
    }

    let id: String
    let name: String
    let url: URL
    let bundleID: String?
    let kind: Kind
    var primaryInstallationID: String?
    var settingsOwner: SettingsTab?
    var subtitle: String?
    var alternateTitles: [String] = []
    var symbolName: String?
    var keywords: [String] = []
    var iconStamp: Int = 0
    var iconOverride: EntryIcon?
    var installedAt: Date?
    var search = SearchProfile.unnamed

    var preferenceKey: String { bundleID ?? id }

    var isPrimaryInstallation: Bool { primaryInstallationID == nil || primaryInstallationID == id }

    var naming: EntryNaming.Sources {
        var sources = EntryNaming.Sources(name: name)
        sources.alternateTitles = alternateTitles
        sources.subtitle = subtitle
        sources.keywords = keywords
        return sources
    }

    mutating func buildSearchProfile() { search = EntryNaming.profile(for: naming) }

    mutating func addAlternateTitle(_ candidate: String) {
        let existing = [name] + alternateTitles
        guard !candidate.isEmpty,
            !existing.contains(where: {
                FuzzyMatch.normalized($0) == FuzzyMatch.normalized(candidate)
            })
        else { return }
        alternateTitles.append(candidate)
    }

    var kindLabel: String { kind.descriptor.label }

    var hotKeyAction: HotKeyAction? {
        switch kind {
        case .command:
            return CommandCatalog.command(for: self)?.hotKeyAction
        case .application:
            return bundleID.map { .app(bundleID: $0) }
        case .systemSettings:
            return bundleID.map { .settingsPane(bundleID: $0) }
        case .customCommand:
            return CustomCommand.id(fromEntryID: id).map { .customCommand(id: $0) }
        case .systemAction:
            return SystemActionCatalog.action(forEntryID: id).map { .systemAction(id: $0.id) }
        case .windowCommand:
            if let command = WindowCommandCatalog.command(forEntryID: id) {
                return .windowCommand(id: command.id)
            }
            return CustomWindowSize.id(fromEntryID: id).map { .customWindowSize(id: $0) }
        case .windowLayout:
            return WindowLayout.id(fromEntryID: id).map { .windowLayout(id: $0) }
        case .windowRoom:
            return Room.id(fromEntryID: id).map { .windowRoom(id: $0) }
        }
    }

    var canRevealInFinder: Bool { kind.descriptor.canRevealInFinder }

    var canHideFromSearch: Bool { kind.descriptor.canHideFromSearch }

    var canDragOut: Bool { kind.descriptor.canDragOut }

    var iconSource: EntryIcon { iconOverride ?? defaultIcon }

    private var defaultIcon: EntryIcon {
        guard kind.descriptor.isSymbolIcon else { return .file(stamp: iconStamp) }
        switch kind {
        case .command:
            guard let command = CommandCatalog.command(for: self) else { return .symbol("questionmark") }
            return .tile(symbol: command.sfSymbol, tint: command.tint)
        case .systemAction:
            guard let action = SystemActionCatalog.action(forEntryID: id) else {
                return .symbol("questionmark")
            }
            return .tile(symbol: action.sfSymbol, tint: action.tint)
        case .windowCommand:
            let symbol =
                WindowCommandCatalog.command(forEntryID: id)?.sfSymbol ?? CustomWindowSize.sfSymbol
            return .tile(symbol: symbol, tint: SettingsTab.windowManagement.tint)
        case .windowLayout:
            return .tile(
                symbol: symbolName ?? WindowLayout.sfSymbol, tint: SettingsTab.windowManagement.tint)
        case .windowRoom: return .tile(symbol: Room.sfSymbol, tint: SettingsTab.windowManagement.tint)
        case .customCommand:
            return .tile(symbol: symbolName ?? CustomCommand.sfSymbol, tint: SettingsTab.commands.tint)
        case .application, .systemSettings:
            return .symbol(symbolName ?? "questionmark")
        }
    }

    @MainActor var icon: NSImage {
        IconCache.observeStyle()
        return IconCache.icon(for: iconSource, fileURL: url)
    }

    var iconKey: String { "\(id)|\(iconSource)" }
}

extension AppEntry {
    init(_ layout: WindowLayout) {
        self.init(
            id: layout.entryID, name: layout.name,
            url: URL(string: "nanocast://window-layout/" + layout.id.uuidString)!,
            bundleID: nil, kind: .windowLayout, symbolName: layout.iconSymbol)
    }

    init(_ room: Room) {
        self.init(
            id: room.entryID, name: room.name,
            url: URL(string: "nanocast://window-room/" + room.id.uuidString)!,
            bundleID: nil, kind: .windowRoom)
    }

    init(_ command: WindowCommand) {
        self.init(
            id: command.entryID, name: command.name,
            url: URL(string: "nanocast://window-command/" + command.id.rawValue)!,
            bundleID: nil, kind: .windowCommand)
    }

    init(_ size: CustomWindowSize) {
        self.init(
            id: size.entryID, name: size.name,
            url: URL(string: "nanocast://window-size/" + size.id.uuidString)!,
            bundleID: nil, kind: .windowCommand)
    }

    init(_ command: CustomCommand) {
        self.init(
            id: command.entryID, name: command.name,
            url: URL(string: "nanocast://custom-command/" + command.id.uuidString)!,
            bundleID: nil, kind: .customCommand, symbolName: command.iconSymbol)
    }

}

extension AppEntry.Kind {
    private static let byCategoryName: [String: AppEntry.Kind] = allCases.reduce(into: [:]) { table, kind in
        for name in kind.categoryNames { table[FuzzyMatch.normalized(name)] = kind }
    }

    private static let categoryCandidates = allCases.map { kind in
        (kind, kind.categoryNames.map(FuzzyMatch.Candidate.init))
    }

    private var categoryNames: [String] { [descriptor.sectionTitle, descriptor.label] }

    static func named(by query: LauncherOrder.CategoryQuery) -> AppEntry.Kind? {
        byCategoryName[query.name]
    }

    static func matching(by query: LauncherOrder.CategoryQuery) -> Set<AppEntry.Kind> {
        if let kind = named(by: query) { return [kind] }
        return Set(
            categoryCandidates.compactMap { kind, names in
                names.contains(where: query.matches) ? kind : nil
            })
    }
}

@MainActor
@Observable
final class AppIndex {
    var apps: [AppEntry] {
        build()
        return builtApps
    }

    private var searchEntries: [AppEntry] {
        build()
        return builtEntries
    }

    @ObservationIgnored private var builtApps: [AppEntry] = []
    @ObservationIgnored private var builtEntries: [AppEntry] = []
    @ObservationIgnored private var builtRevision = -1
    @ObservationIgnored private var collations: [String: Int] = [:]

    struct Results: Equatable {
        var entries: [AppEntry] = []
        var favoriteCount = 0
        var suggestionCount = 0
        var matchCount = 0
    }

    private struct MatchKey: Equatable {
        let query: String
        let limit: Int
        let entriesRevision: Int
        let rankingRevision: Int
        let aliasRevision: Int
        let sensitivity: SearchSensitivity
    }

    private struct ResultsKey: Equatable {
        let match: MatchKey
        let visibilityRevision: Int
        let favoritesRevision: Int
        let hotKeysRevision: Int
        let showsSuggestions: Bool
        let minute: Int
    }

    @ObservationIgnored private var matchMemo = Memo<MatchKey, Results>()
    @ObservationIgnored private var resultsMemo = Memo<ResultsKey, Results>()
    private var entriesRevision = 0

    private static let systemActionEntries: [AppEntry] = named(
        SystemActionCatalog.all
            .map { command in
                AppEntry(
                    id: command.entryID, name: command.name,
                    url: URL(string: "nanocast://system-action/" + command.id.rawValue)!,
                    bundleID: nil, kind: .systemAction)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending })

    private static let allWindowCommandEntries: [AppEntry] = named(
        WindowCommandCatalog.all
            .map(AppEntry.init)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending })

    private static let catalogEntries: [AppEntry] = named(CommandCatalog.all)

    private var discoveredEntries: [AppEntry] = []
    private var customCommandEntries: [AppEntry] = []
    private var windowCommandEntries: [AppEntry] = []
    private var customWindowSizeEntries: [AppEntry] = []
    private var windowLayoutEntries: [AppEntry] = []
    private var windowRoomEntries: [AppEntry] = []
    private(set) var hiddenCommands: Set<CommandID> = []
    private(set) var unlistedCommands: Set<CommandID> = []
    private var nameCache = BundleNameCache()
    private var paneCache: SettingsPaneScanner.Cache?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    private var refreshPending = false
    private let ranking: LauncherRankingStore
    private let aliases: AliasStore
    private var settings: AppSettings?
    @ObservationIgnored private var searchScopesObservation: ObservationTracking.Token?
    @ObservationIgnored private var folderWatcher: AppFolderWatcher?
    @ObservationIgnored var onScan: (() -> Void)?

    init(ranking: LauncherRankingStore, aliases: AliasStore) {
        self.ranking = ranking
        self.aliases = aliases
    }

    private var commandEntries: [AppEntry] {
        visibleCatalogEntries.filter { $0.kind == .command }
    }

    private var visibleCatalogEntries: [AppEntry] {
        Self.catalogEntries.filter {
            guard let command = CommandCatalog.command(for: $0) else { return true }
            return !hiddenCommands.contains(command) && !unlistedCommands.contains(command)
        }
    }

    func isCommandEnabled(_ command: CommandID) -> Bool {
        !hiddenCommands.contains(command)
    }

    func setCommandsVisible(_ commands: Set<CommandID>, _ visible: Bool) {
        let updated = visible ? hiddenCommands.subtracting(commands) : hiddenCommands.union(commands)
        guard updated != hiddenCommands else { return }
        hiddenCommands = updated
        publishEntries()
    }

    /// Settings' process starts no feature, so it takes the main app's verdicts whole.
    func adoptCommands(hidden: Set<CommandID>, unlisted: Set<CommandID>) {
        guard hidden != hiddenCommands || unlisted != unlistedCommands else { return }
        hiddenCommands = hidden
        unlistedCommands = unlisted
        publishEntries()
    }

    func setCommandsListed(_ commands: Set<CommandID>, _ listed: Bool) {
        let updated =
            listed ? unlistedCommands.subtracting(commands) : unlistedCommands.union(commands)
        guard updated != unlistedCommands else { return }
        unlistedCommands = updated
        publishEntries()
    }

    func setCustomCommands(_ commands: [CustomCommand]) {
        let entries = commands.filter { $0.isEnabled && $0.showsInRootSearch }.map(AppEntry.init)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        guard entries != customCommandEntries else { return }
        customCommandEntries = entries
        publishEntries()
    }

    func setWindowCommandsVisible(_ visible: Bool) {
        let entries = visible ? Self.allWindowCommandEntries : []
        guard entries != windowCommandEntries else { return }
        windowCommandEntries = entries
        publishEntries()
    }

    func setCustomWindowSizes(_ sizes: [CustomWindowSize]) {
        let entries = sizes.sorted(by: CustomWindowSize.precedes).map(AppEntry.init)
        guard entries != customWindowSizeEntries else { return }
        customWindowSizeEntries = entries
        publishEntries()
    }

    func setWindowLayouts(_ layouts: [WindowLayout]) {
        let entries = layouts.sorted(by: WindowLayout.precedes).map(AppEntry.init)
        guard entries != windowLayoutEntries else { return }
        windowLayoutEntries = entries
        publishEntries()
    }

    func setWindowRooms(_ rooms: [Room]) {
        let entries = rooms.sorted(by: Room.precedes).map(AppEntry.init)
        guard entries != windowRoomEntries else { return }
        windowRoomEntries = entries
        publishEntries()
    }

    func start(settings: AppSettings) {
        self.settings = settings
        observeSearchScopes()
        watchSearchScopes()
    }

    private func watchSearchScopes() {
        let scopes = settings?.searchScopes ?? SearchScopes.defaults
        let roots = scopes.map { URL(fileURLWithPath: SearchScopes.expand($0)).resolvingSymlinksInPath().path }
        folderWatcher = AppFolderWatcher(paths: roots) { [weak self] in
            Task { await self?.refresh() }
        }
    }

    private func observeSearchScopes() {
        searchScopesObservation = observeChanges(
            of: { [weak self] in self?.settings?.searchScopes },
            onChange: { [weak self] in
                self?.watchSearchScopes()
                Task { await self?.refresh() }
            })
    }

    func refresh() async {
        if let running = refreshTask {
            refreshPending = true
            await running.value
            return
        }
        let task = Task {
            repeat {
                refreshPending = false
                let scopes = settings?.searchScopes ?? SearchScopes.defaults
                let reusingPanes = paneCache
                let reusing = BundleNameCache(reusing: nameCache)
                let (found, cache, panes) = await Task.detached(priority: .utility) {
                    AppIndex.scan(scopes: scopes, cache: reusing, paneCache: reusingPanes)
                }.value
                nameCache = cache
                paneCache = panes
                guard found != discoveredEntries else { continue }
                discoveredEntries = found
                publishEntries()
            } while refreshPending
            refreshTask = nil
            onScan?()
        }
        refreshTask = task
        await task.value
    }

    func isUninstalled(bundleID: String) -> Bool {
        !discoveredEntries.contains { $0.kind == .application && $0.bundleID == bundleID }
            && NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) == nil
    }

    nonisolated private static func scan(
        scopes: [String], cache: BundleNameCache,
        paneCache: SettingsPaneScanner.Cache?
    ) -> ([AppEntry], BundleNameCache, SettingsPaneScanner.Cache?) {
        Signposts.interval("AppIndex.scan") {
            var cache = cache
            var indexByBundleID: [String: Int] = [:]
            var paths = Set<String>()
            var result: [AppEntry] = []
            for app in SearchScopes.bundles(in: scopes) {
                autoreleasepool {
                    let url = app.url
                    let path = url.resolvingSymlinksInPath().standardizedFileURL.path
                    guard paths.insert(path).inserted else { return }
                    let info = app.info
                    let bundleID = app.bundle?.bundleIdentifier
                    let fileName = EntryNaming.strippingAppExtension(url.lastPathComponent)
                    // Finder's rule: LaunchServices ignores a display name the file name contradicts.
                    let names = cache.names(
                        for: url, base: fileName, developmentRegion: app.bundle?.developmentLocalization)
                    // Raw: a localized strings file can swap this array for a plain name.
                    let alternates = info["CFBundleAlternateNames"] as? [String] ?? []
                    let declared = AppDisplayName.inInfo(info)
                    var entry = AppEntry(
                        id: path, name: names.first ?? fileName, url: url, bundleID: bundleID,
                        kind: .application,
                        subtitle: AppDisplayName.named(info["CFBundleShortVersionString"]),
                        alternateTitles: Array(names.dropFirst()) + alternates,
                        keywords: declared.map { [$0] } ?? [], iconStamp: FileIconStamp.value(for: url),
                        installedAt: try? url.resourceValues(forKeys: [.addedToDirectoryDateKey])
                            .addedToDirectoryDate)
                    entry.addAlternateTitle(fileName)
                    if let bundleID {
                        if let first = indexByBundleID[bundleID] {
                            entry.primaryInstallationID = result[first].id
                            result[first].primaryInstallationID = result[first].id
                        } else {
                            indexByBundleID[bundleID] = result.count
                        }
                    }
                    result.append(entry)
                }
            }
            let byName = Dictionary(grouping: result.indices) { FuzzyMatch.normalized(result[$0].name) }
            for group in byName.values {
                let byVersion = Dictionary(grouping: group) { result[$0].subtitle ?? "" }
                for index in group {
                    guard group.count > 1 || result[index].primaryInstallationID != nil else {
                        result[index].subtitle = nil
                        continue
                    }
                    if result[index].subtitle == nil
                        || (byVersion[result[index].subtitle ?? ""]?.count ?? 0) > 1
                    {
                        let folder = SearchScopes.abbreviate(
                            result[index].url.deletingLastPathComponent().path)
                        result[index].subtitle = [result[index].subtitle, folder].compactMap { $0 }
                            .joined(separator: " · ")
                    }
                }
            }
            let apps = result.sorted {
                let byName = $0.name.localizedCaseInsensitiveCompare($1.name)
                if byName != .orderedSame { return byName == .orderedAscending }
                if $0.isPrimaryInstallation != $1.isPrimaryInstallation { return $0.isPrimaryInstallation }
                return $0.id < $1.id
            }
            let (panes, panesCache) = SettingsPaneScanner.scan(cache: paneCache)
            return (AppIndex.named(apps + panes), cache, panesCache)
        }
    }

    nonisolated static func named(_ entries: [AppEntry]) -> [AppEntry] {
        entries.map { entry in
            var entry = entry
            entry.buildSearchProfile()
            return entry
        }
    }

    private func publishEntries() {
        entriesRevision &+= 1
    }

    private func build() {
        guard builtRevision != entriesRevision else { return }
        builtRevision = entriesRevision
        builtEntries =
            discoveredEntries + Self.systemActionEntries
            + Self.named(windowLayoutEntries + windowRoomEntries) + windowCommandEntries
            + Self.named(customWindowSizeEntries + customCommandEntries) + commandEntries
        builtApps = builtEntries.filter(\.isPrimaryInstallation)
        let titles = Set(builtEntries.map(\.name)).sorted {
            $0.localizedStandardCompare($1) == .orderedAscending
        }
        collations = [:]
        var rank = 0
        for (index, title) in titles.enumerated() {
            if index > 0, titles[index - 1].localizedStandardCompare(title) != .orderedSame { rank += 1 }
            collations[title] = rank
        }
    }

    func matches(_ query: String, limit: Int = 200) -> [AppEntry] {
        let matched = searchResults(query, limit: limit).entries
        guard matched.contains(where: { !$0.isPrimaryInstallation }) else { return matched }
        let primary = Dictionary(uniqueKeysWithValues: apps.map { ($0.id, $0) })
        var seen = Set<String>()
        return matched.compactMap { entry in
            let representative = entry.primaryInstallationID.flatMap { primary[$0] } ?? entry
            return seen.insert(representative.id).inserted ? representative : nil
        }
    }

    private func searchResults(_ query: String, limit: Int = 200) -> Results {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return Results(entries: searchEntries) }
        return matchMemo.value(for: matchKey(q, limit: limit)) {
            let category = LauncherOrder.CategoryQuery(q)
            if let kind = AppEntry.Kind.named(by: category) {
                return Results(entries: categoryListing(kind, query: category.name))
            }
            let ranked = rank(q, limit: limit)
            let listed = categoryRemainder(AppEntry.Kind.matching(by: category), excluding: ranked)
            return Results(entries: ranked + listed, matchCount: ranked.count)
        }
    }

    private func categoryListing(_ kind: AppEntry.Kind, query: String) -> [AppEntry] {
        let listed = searchEntries.filter {
            $0.kind == kind || FuzzyMatch.normalized($0.name) == query
        }
        return byUsage(listed, usage: ranking.snapshot())
    }

    private func categoryRemainder(
        _ kinds: Set<AppEntry.Kind>, excluding ranked: [AppEntry]
    ) -> [AppEntry] {
        guard !kinds.isEmpty else { return [] }
        let matched = Set(ranked.map(\.id))
        let listed = searchEntries.filter { kinds.contains($0.kind) && !matched.contains($0.id) }
        return byUsage(listed, usage: ranking.snapshot())
    }

    func orderedResults(
        query: String, visibility: VisibilityStore, favorites: FavoritesStore, hotKeys: HotKeyManager
    ) -> Results {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let showsSuggestions = settings?.launcherShowsSuggestions ?? true
        let usage = ranking.snapshot()
        let key = ResultsKey(
            match: matchKey(q, limit: 200), visibilityRevision: visibility.revision,
            favoritesRevision: favorites.revision, hotKeysRevision: hotKeys.revision,
            showsSuggestions: showsSuggestions, minute: Int(usage.now.timeIntervalSince1970 / 60))
        return resultsMemo.value(for: key) {
            let matched = searchResults(q)
            let visible = matched.entries.filter(visibility.isVisible)
            guard q.isEmpty else {
                let matchCount = matched.entries.prefix(matched.matchCount).count(where: visibility.isVisible)
                return Results(entries: visible, matchCount: matchCount)
            }
            let split = favorites.ordered(visible.filter(\.isPrimaryInstallation))
            let suggested =
                showsSuggestions ? suggestions(from: split.rest, usage: usage, hotKeys: hotKeys) : []
            let shown = Set((split.favorites + suggested).map(\.id))
            let rest = byUsage(visible.filter { !shown.contains($0.id) }, usage: usage)
            return Results(
                entries: split.favorites + suggested + rest,
                favoriteCount: split.favorites.count, suggestionCount: suggested.count)
        }
    }

    private var sensitivity: SearchSensitivity { settings?.rootSearchSensitivity ?? .default }

    private func matchKey(_ query: String, limit: Int) -> MatchKey {
        MatchKey(
            query: query, limit: limit, entriesRevision: entriesRevision, rankingRevision: ranking.revision,
            aliasRevision: aliases.revision, sensitivity: sensitivity)
    }

    private func rank(_ q: String, limit: Int) -> [AppEntry] {
        Signposts.interval("AppIndex.rank") {
            let usage = ranking.snapshot()
            return LauncherOrder.ranked(
                searchEntries, query: LauncherOrder.Query(q), sensitivity: sensitivity, limit: limit,
                profile: \.search, signals: { self.signals(for: $0, usage: usage) })
        }
    }

    private func byUsage(_ entries: [AppEntry], usage: LauncherRankingStore.Snapshot) -> [AppEntry] {
        var ordered: [AppEntry] = []
        ordered.reserveCapacity(entries.count)
        var start = entries.startIndex
        while start < entries.endIndex {
            let kind = entries[start].kind
            let end = entries[start...].firstIndex { $0.kind != kind } ?? entries.endIndex
            ordered += LauncherOrder.byUsage(
                Array(entries[start..<end]), signals: { self.signals(for: $0, usage: usage) })
            start = end
        }
        return ordered
    }

    private func suggestions(
        from entries: [AppEntry], usage: LauncherRankingStore.Snapshot, hotKeys: HotKeyManager
    ) -> [AppEntry] {
        let eligible = entries.filter { !($0.bundleID?.hasPrefix(Self.ownBundlePrefix) ?? false) }
        return LauncherSuggestions.select(from: eligible, now: usage.now) { entry in
            LauncherSuggestions.Traits(
                signals: signals(for: entry, usage: usage), installedAt: entry.installedAt,
                hasHotKey: entry.hotKeyAction.flatMap(hotKeys.binding(for:)) != nil,
                priority: CommandCatalog.command(for: entry)?.suggestionPriority)
        }
    }

    private static let ownBundlePrefix = "com.nanocast."

    private func signals(
        for entry: AppEntry, usage: LauncherRankingStore.Snapshot
    ) -> LauncherOrder.Signals {
        LauncherOrder.Signals(
            alias: aliases.alias(for: entry.preferenceKey).map { SearchText($0, transliterated: false) },
            usage: usage.usage(for: entry.preferenceKey),
            priority: entry.kind.descriptor.rankPriority, title: entry.name,
            collation: collations[entry.name])
    }
}

private final class AppFolderWatcher {
    private final class Handler: Sendable {
        let onChange: @MainActor @Sendable () -> Void

        init(_ onChange: @escaping @MainActor @Sendable () -> Void) { self.onChange = onChange }
    }

    private let stream: FSEventStreamRef

    nonisolated static func affectsIndex(_ path: String) -> Bool {
        let parts = path.split(separator: "/")
        guard let bundle = parts.firstIndex(where: { $0.hasSuffix(".app") }),
            bundle < parts.count - 1
        else { return true }
        return parts[(bundle + 1)...].elementsEqual(["Contents", "Info.plist"])
    }

    init?(paths: [String], onChange: @escaping @MainActor @Sendable () -> Void) {
        let box = Unmanaged.passRetained(Handler(onChange))
        var context = FSEventStreamContext(
            version: 0, info: box.toOpaque(), retain: nil,
            release: { info in info.map { Unmanaged<Handler>.fromOpaque($0).release() } },
            copyDescription: nil)
        guard
            let stream = FSEventStreamCreate(
                nil,
                { _, info, _, eventPaths, _, _ in
                    guard let info else { return }
                    let paths = unsafeBitCast(eventPaths, to: CFArray.self) as? [String] ?? []
                    guard paths.contains(where: AppFolderWatcher.affectsIndex) else { return }
                    let handler = Unmanaged<Handler>.fromOpaque(info).takeUnretainedValue()
                    MainActor.assumeIsolated { handler.onChange() }
                },
                &context, paths as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 2,
                FSEventStreamCreateFlags(
                    kFSEventStreamCreateFlagWatchRoot | kFSEventStreamCreateFlagUseCFTypes
                        | kFSEventStreamCreateFlagFileEvents))
        else {
            box.release()
            return nil
        }
        self.stream = stream
        FSEventStreamSetDispatchQueue(stream, .main)
        FSEventStreamStart(stream)
    }

    deinit {
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }
}
