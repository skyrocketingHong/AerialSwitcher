import AppKit
import SwiftUI

/// AppKit owns the reusable menu-bar window and its native preferences toolbar.
@MainActor
final class SettingsWindow: NSObject, NSToolbarDelegate, NSWindowDelegate {
    private let model: AppModel
    private var window: NSWindow?
    private var hosting: NSHostingController<SettingsView>?
    private var tab = SettingsTab(rawValue: UserDefaults.standard.string(forKey: "settingsTab") ?? "") ?? .aerials

    init(model: AppModel) {
        self.model = model
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(openSettings(_:)), name: .showSettings, object: nil)
    }

    @objc private func openSettings(_ notification: Notification) { show() }

    func show() {
        if model.catalog?.assets.isEmpty != false { model.sync(force: true) }
        let window = window ?? makeWindow()
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        DispatchQueue.main.async { NSApp.activate() }
    }

    private func makeWindow() -> NSWindow {
        let hosting = NSHostingController(rootView: content(for: tab))
        hosting.sizingOptions = []
        self.hosting = hosting

        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.title = tab.title
        window.toolbarStyle = .preference
        let toolbar = NSToolbar(identifier: "AerialSwitcherSettings")
        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        window.toolbar = toolbar
        toolbar.selectedItemIdentifier = .init(tab.rawValue)
        self.window = window

        window.contentMinSize = CGSize(width: 360, height: 160)
        let available = (window.screen ?? NSScreen.main)?.visibleFrame.size ?? CGSize(width: 550, height: 360)
        window.setContentSize(CGSize(width: min(550, available.width), height: min(360, available.height)))
        window.center()
        return window
    }

    private func content(for tab: SettingsTab) -> SettingsView {
        SettingsView(model: model, tab: tab, onHeightChange: { [weak self] height in
            DispatchQueue.main.async {
                guard let self, self.tab == tab else { return }
                self.fitHeight(height)
            }
        }, onLanguageChange: { [weak self] in self?.updateTitles() })
    }

    private func fitHeight(_ height: CGFloat) {
        guard let window, height > 0, let screen = window.screen ?? NSScreen.main else { return }
        // Grow from the top edge until the window reaches the screen limit. The pane scrolls beyond it.
        let visible = screen.visibleFrame
        let desired = window.frameRect(forContentRect: CGRect(origin: .zero, size: CGSize(width: 0, height: ceil(height)))).height
        var frame = window.frame
        let top = min(frame.maxY, visible.maxY)
        frame.size.height = min(desired, visible.height)
        frame.origin.y = max(visible.minY, top - frame.height)
        guard frame != window.frame else { return }
        let animate = window.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        window.setFrame(frame, display: true, animate: animate)
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        SettingsTab.allCases.map { .init($0.rawValue) }
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbarSelectableItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard let tab = SettingsTab(rawValue: identifier.rawValue) else { return nil }
        let item = NSToolbarItem(itemIdentifier: identifier)
        item.label = tab.title
        item.image = NSImage(systemSymbolName: tab.symbol, accessibilityDescription: nil)
        item.target = self
        item.action = #selector(selectTab(_:))
        return item
    }

    @objc private func selectTab(_ sender: NSToolbarItem) {
        guard let next = SettingsTab(rawValue: sender.itemIdentifier.rawValue), next != tab else { return }
        tab = next
        UserDefaults.standard.set(next.rawValue, forKey: "settingsTab")
        window?.toolbar?.selectedItemIdentifier = sender.itemIdentifier
        hosting?.rootView = content(for: next)
        updateTitles()
    }

    private func updateTitles() {
        window?.title = tab.title
        for item in window?.toolbar?.items ?? [] {
            if let section = SettingsTab(rawValue: item.itemIdentifier.rawValue) { item.label = section.title }
        }
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

extension Notification.Name {
    static let showSettings = Notification.Name("showSettings")
}
