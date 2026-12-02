import AppKit

@MainActor
enum AboutPanel {
    static func show() {
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    static var options: [NSApplication.AboutPanelOptionKey: Any] {
        var options: [NSApplication.AboutPanelOptionKey: Any] = [
            .applicationName: "Aerial Switcher",
            .credits: credits,
            .init(rawValue: "Copyright"): tr("Original work © 2026 YnNJU"),
        ]
        if let release = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
            options[.applicationVersion] = tr("Version %@", release)
            if release == Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                options[.version] = ""
            }
        }
        return options
    }

    private static var credits: NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.paragraphSpacing = 8
        let credits = NSMutableAttributedString(
            string: tr("Switches aerial wallpapers by daylight or a fixed schedule.") + "\n",
            attributes: [
                .font: NSFont.preferredFont(forTextStyle: .body),
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: paragraph,
            ]
        )
        let links = [
            (tr("Source code"), "https://github.com/skyrocketingHong/aerial-switcher"),
            (tr("Original project"), "https://github.com/YnNJU/aerial-switcher"),
            (tr("MIT License"), "https://github.com/skyrocketingHong/aerial-switcher/blob/HEAD/LICENSE"),
        ]
        let linkStyle: [NSAttributedString.Key: Any] = [
            .font: NSFont.preferredFont(forTextStyle: .footnote),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: paragraph,
        ]
        for (index, link) in links.enumerated() {
            if index > 0 { credits.append(NSAttributedString(string: "  ·  ", attributes: linkStyle)) }
            var attributes = linkStyle
            attributes[.link] = link.1
            credits.append(NSAttributedString(string: link.0, attributes: attributes))
        }
        return credits
    }
}
