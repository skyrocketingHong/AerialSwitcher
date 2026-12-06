import AppKit
import Observation
import SwiftUI

@MainActor @Observable
final class SettingsSelection {
    private(set) var tab: SettingsTab
    private(set) var visits: [SettingsTab: Int]
    private(set) var duration = 0.27

    init() {
        let initial = SettingsTab(rawValue: UserDefaults.standard.string(forKey: "settingsTab") ?? "") ?? .aerials
        tab = initial
        visits = [initial: 0]
    }

    func select(_ tab: SettingsTab, duration: Double) {
        self.duration = duration
        visits[tab] = (visits.values.max() ?? 0) + 1
        self.tab = tab
        UserDefaults.standard.set(tab.rawValue, forKey: "settingsTab")
    }
}

/// Owns the settings window while the app runs in the menu bar.
@MainActor
final class SettingsWindow: NSObject, NSToolbarDelegate {
    private let model: AppModel
    private var window: NSWindow?
    private let selection = SettingsSelection()
    private let tabsIdentifier = NSToolbarItem.Identifier("settingsTabs")

    init(model: AppModel) {
        self.model = model
        super.init()
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(openSettings(_:)), name: .showSettings, object: nil)
        center.addObserver(self, selector: #selector(windowWillClose(_:)), name: NSWindow.willCloseNotification, object: nil)
    }

    @objc private func openSettings(_ notification: Notification) { show() }

    func show() {
        if model.catalog?.assets.isEmpty != false { model.sync(force: true) }
        let window = window ?? makeWindow()
        NSApp.setActivationPolicy(.regular)
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        DispatchQueue.main.async { NSApp.activate() }
    }

    private func makeWindow() -> NSWindow {
        let hosting = NSHostingController(rootView: content())
        hosting.sizingOptions = []

        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.title = tr("Aerial Switcher Settings")
        window.titleVisibility = .hidden
        window.toolbarStyle = .unified
        let toolbar = NSToolbar(identifier: "AerialSwitcherSettings")
        toolbar.delegate = self
        toolbar.centeredItemIdentifiers = [tabsIdentifier]
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
        self.window = window

        window.contentMinSize = CGSize(width: 360, height: 240)
        let initial = CGSize(width: 580, height: 490)
        let available = (window.screen ?? NSScreen.main)?.visibleFrame.size ?? initial
        window.setContentSize(CGSize(width: min(initial.width, available.width), height: min(initial.height, available.height)))
        window.center()
        window.setFrameAutosaveName("AerialSwitcherSettings")
        return window
    }

    private func content() -> SettingsView {
        SettingsView(model: model, selection: selection, onLanguageChange: { [weak self] in
            guard let self, let window, let toolbar = window.toolbar,
                  let index = toolbar.items.firstIndex(where: { $0.itemIdentifier == tabsIdentifier }) else { return }
            window.title = tr("Aerial Switcher Settings")
            // Recreate the system tab control so its collapsed menu also reflects the new language.
            toolbar.removeItem(at: index)
            toolbar.insertItem(withItemIdentifier: tabsIdentifier, at: index)
        })
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { [tabsIdentifier] }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { [tabsIdentifier] }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard identifier == tabsIdentifier else { return nil }
        let tabs = SettingsTab.allCases
        let item = NSToolbarItemGroup(itemIdentifier: identifier, titles: tabs.map(\.title), selectionMode: .selectOne,
                                      labels: nil, target: self, action: #selector(selectTab(_:)))
        #if canImport(AppKit, _version: 2700)
        if #available(macOS 27, *) { item.role = .tabs }
        #endif
        item.label = tr("Aerial Switcher Settings")
        item.selectedIndex = tabs.firstIndex(of: selection.tab) ?? 0
        return item
    }

    @objc private func selectTab(_ sender: NSToolbarItemGroup) {
        let tabs = SettingsTab.allCases
        guard tabs.indices.contains(sender.selectedIndex) else { return }
        let next = tabs[sender.selectedIndex]
        guard next != selection.tab else { return }
        let duration = SettingsMotion.isKeyboardEvent ? 0.18 : 0.27
        if let window, let content = window.contentView, let responder = window.firstResponder as? NSView,
           responder.isDescendant(of: content) {
            window.makeFirstResponder(nil)
        }
        selection.select(next, duration: duration)
    }

    @objc private func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow, closing.styleMask.contains(.titled),
              !NSApp.windows.contains(where: { $0 !== closing && $0.styleMask.contains(.titled) && ($0.isVisible || $0.isMiniaturized) })
        else { return }
        NSApp.setActivationPolicy(.accessory)
    }
}

extension Notification.Name {
    static let showSettings = Notification.Name("showSettings")
}
