import AerialCore
import AppKit
import Observation
import ServiceManagement

@MainActor @Observable
final class AppModel {
    private(set) var catalog: AerialCatalog?
    var sets: [AerialSet] { catalog?.sets ?? [] }
    private(set) var plan: ResolvedSchedule?
    let location: SystemLocation
    private let locationClock: () -> ContinuousClock.Instant
    private var nextLocationRefresh: ContinuousClock.Instant?
    private(set) var config: Config
    private(set) var result: SyncResult?
    private let downloads: DownloadQueue
    var download: DownloadQueue.Progress? { downloads.progress }
    private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled
    private var plannedAt: Date?

    /// Kept separate by source so a routine `sync()` only clears its own store error, rather
    /// than wiping a manifest, settings-save, login-item, or download failure.
    private var manifestError: FailureMessage?
    private var actionError: FailureMessage?
    private var syncError: FailureMessage?

    var error: String? {
        (manifestError ?? actionError ?? syncError ?? downloads.failure)?.localized
    }

    private let makePaths: () -> Paths
    private var paths: Paths { makePaths() }
    private let switcher: Switcher
    private let reload: @Sendable () -> Void
    /// The phase last put on screen. The wallpaper is only touched again when the phase
    /// changes (or after waking), so picking another wallpaper by hand isn't undone a minute later.
    private var shownPhase: DayPhase?
    private var systemEvents: SystemEvents?

    init(
        paths: @escaping () -> Paths = { .live },
        reload: @escaping @Sendable () -> Void = WallpaperStore.reloadAgent,
        downloadVideo: ((Aerial, @escaping @Sendable (Double) -> Void) async throws -> Void)? = nil,
        fetchDownloadSize: (([Aerial]) async -> Int64)? = nil,
        location: SystemLocation = SystemLocation(),
        locationClock: @escaping () -> ContinuousClock.Instant = { .now },
        startBackgroundTasks: Bool = true
    ) {
        self.makePaths = paths
        self.reload = reload
        self.location = location
        self.locationClock = locationClock
        self.switcher = Switcher(paths: paths(), reload: reload)
        downloads = DownloadQueue(
            downloadVideo: downloadVideo ?? { try await VideoLibrary(paths: paths()).download($0, progress: $1) },
            fetchDownloadSize: fetchDownloadSize ?? { await VideoLibrary(paths: paths()).downloadSize(of: $0) }
        )
        config = Config.load(from: paths().config)
        loadSets()
        location.didLocate = { [weak self] coordinate in
            guard let self, config.scheduleMode == .systemLocation, coordinate != config.systemCoordinate else { return }
            config.systemCoordinate = coordinate
            save(forceSwitch: false)
        }
        if startBackgroundTasks {
            if config.scheduleMode == .systemLocation { refreshSystemLocation() }
            systemEvents = SystemEvents(
                tick: { [weak self] in
                    self?.refreshSystemLocationIfDue()
                    self?.sync()
                },
                clockChanged: { [weak self] in self?.sync(force: true) },
                woke: { [weak self] in
                    self?.refreshSystemLocationIfDue()
                    self?.sync(force: true)
                    self?.downloadMissing()
                },
                reconnected: { [weak self] in self?.downloadMissing() }
            )
        }
        sync(force: true)
        downloadMissing()
    }

    var customSet: AerialSet? {
        catalog?.customSet(assignments: config.customAssignments, name: tr("Custom Set"))
    }

    var selectedSet: AerialSet? {
        config.setID == AerialSet.customID ? customSet : sets.first { $0.id == config.setID }
    }

    var canToggleSwitching: Bool {
        selectedSet != nil || (config.enabled && switcher.store.hasBackup)
    }

    var currentPhase: DayPhase? { plan?.currentPhase }
    var nextChange: (date: Date, phase: DayPhase)? { plan?.nextChange }

    func isDownloaded(_ asset: AerialAsset) -> Bool { switcher.videos.isDownloaded(asset) }

    func applyCustomSet(_ assignments: [DayPhase: String]) {
        guard catalog?.customSet(assignments: assignments, name: "") != nil else { return }
        config.customAssignments = assignments
        if config.setID != AerialSet.customID {
            selectSet(AerialSet.customID)
        } else {
            downloads.cancel()
            save()
            downloadMissing()
        }
    }

    func setScheduleMode(_ mode: ScheduleMode) {
        guard config.scheduleMode != mode else { return }
        config.scheduleMode = mode
        if mode == .systemLocation {
            refreshSystemLocation()
        } else {
            nextLocationRefresh = nil
            location.stop()
        }
        save()
    }

    func setBackgroundLocationUpdatesEnabled(_ enabled: Bool) {
        guard config.backgroundLocationUpdatesEnabled != enabled else { return }
        config.backgroundLocationUpdatesEnabled = enabled
        scheduleNextLocationRefresh()
        save(forceSwitch: false)
    }

    func refreshSystemLocation() {
        guard config.scheduleMode == .systemLocation else { return }
        scheduleNextLocationRefresh()
        location.request()
    }

    func refreshSystemLocationIfDue() {
        guard let nextLocationRefresh, locationClock() >= nextLocationRefresh else { return }
        refreshSystemLocation()
    }

    private func scheduleNextLocationRefresh() {
        let enabled = config.scheduleMode == .systemLocation && config.backgroundLocationUpdatesEnabled
        nextLocationRefresh = enabled ? locationClock().advanced(by: .seconds(30 * 60)) : nil
    }

    func setManualCoordinate(_ coordinate: SolarCoordinate) {
        config.manualCoordinate = coordinate
        save()
    }

    var canRetryDownload: Bool {
        _ = result
        guard config.enabled, !config.paused, download == nil, let set = selectedSet else { return false }
        return !switcher.videos.missing(in: set).isEmpty
    }

    // MARK: - Actions

    func selectSet(_ id: String) {
        guard id != config.setID else { return }
        config.setID = id
        // Picking a set means wanting to see it.
        config.enabled = true
        config.paused = false
        downloads.cancel()
        save()
        downloadMissing()
    }

    func setTime(_ time: TimeOfDay, for phase: DayPhase) {
        guard config.scheduleMode == .fixed, let set = selectedSet else { return }
        var schedule = config.schedule(for: set)
        schedule.times[phase] = time
        config.schedules[set.id] = schedule
        save()
    }

    func resetSchedule() {
        guard let set = selectedSet else { return }
        config.schedules[set.id] = nil
        save()
    }

    func setPaused(_ paused: Bool) {
        guard paused != config.paused else { return }
        config.paused = paused
        save()
        if !paused { downloadMissing() }
    }

    /// Turning off puts back the wallpaper from before the app took over; turning on again
    /// takes over again (keeping a fresh copy of whatever is showing then).
    func setEnabled(_ enabled: Bool) {
        guard enabled != config.enabled else { return }
        config.enabled = enabled
        // Pause keeps an Aerial on screen; off and back on there is none to keep.
        config.paused = false
        save()
        if enabled {
            downloadMissing()
            return
        }
        downloads.cancel()
        do {
            if try switcher.store.restoreBackup() { reload() }
        } catch {
            actionError = .text(error.localizedDescription)
        }
    }

    func setLanguage(_ language: AppLanguage) {
        Localization.shared.language = language
        // The set names come from macOS, in the language asked for.
        loadSets()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            actionError = nil
        } catch {
            actionError = .one("Couldn't change Launch at Login: %@", error.localizedDescription)
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    // MARK: - Syncing

    private func save(forceSwitch: Bool = true) {
        do {
            try config.save(to: paths.config)
            actionError = nil
        } catch {
            actionError = .one("Couldn't save settings: %@", error.localizedDescription)
        }
        plannedAt = nil
        sync(force: forceSwitch)
    }

    func sync(force: Bool = false) {
        if catalog?.assets.isEmpty != false {
            loadSets()
            if selectedSet != nil { downloadMissing() }
        }
        let now = Date()
        // Solar boundaries are absolute instants. Reuse today's plan until the
        // next phase or midnight, including during a long polar day or night.
        if force || !solarPlanIsCurrent(at: now) {
            plan = selectedSet.map { config.resolvedSchedule(for: $0, at: now) }
            plannedAt = now
        }
        let phase = currentPhase
        guard force || phase != shownPhase else { return }
        do {
            result = try switcher.sync(target: phase.flatMap { selectedSet?.aerial(for: $0) }, config: config, at: now)
            syncError = nil
            switch result {
            case .switched, .alreadyShowing:
                shownPhase = phase
            case .notDownloaded:
                shownPhase = nil
                if downloads.failure == nil { downloadMissing() }
            default:
                shownPhase = nil
            }
        } catch {
            syncError = .text(error.localizedDescription)
            shownPhase = nil
        }
    }

    func loadSets() {
        do {
            catalog = try Manifest.loadCatalog(from: paths.manifest, preferredLanguages: Localization.shared.preferredLanguages)
            plannedAt = nil
            manifestError = catalog?.assets.isEmpty == true ? .text("The Aerial manifest contains no videos.") : nil
        } catch {
            manifestError = .text(error.localizedDescription)
        }
    }

    private func solarPlanIsCurrent(at date: Date) -> Bool {
        guard let plannedAt, let plan, plan.solarDay != nil, date >= plannedAt,
              Calendar.current.isDate(plannedAt, inSameDayAs: date) else { return false }
        return plan.nextChange.map { date < $0.date } ?? true
    }

    func downloadMissing() {
        guard config.enabled, !config.paused, downloads.progress == nil, let set = selectedSet else { return }
        downloads.start(switcher.videos.missing(in: set)) { [weak self] in self?.sync(force: true) }
    }
}
