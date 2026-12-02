import AppKit

@MainActor
enum AboutPanel {
    static func show() {
        let credits = NSMutableAttributedString(string: tr("Automatically switch aerial wallpaper with the time of day.") + "\n\n")
        let links = [
            (tr("Aerial Switcher on GitHub"), "https://github.com/skyrocketingHong/aerial-switcher"),
            ("YnNJU/aerial-switcher", "https://github.com/YnNJU/aerial-switcher"),
        ]
        for (index, link) in links.enumerated() {
            if index > 0 { credits.append(NSAttributedString(string: "  ·  ")) }
            credits.append(NSAttributedString(string: link.0, attributes: [.link: link.1]))
        }
        credits.append(NSAttributedString(string: "\nCopyright © 2026 YnNJU · MIT"))
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        credits.addAttribute(.paragraphStyle, value: paragraph, range: NSRange(location: 0, length: credits.length))
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Aerial Switcher",
            .credits: credits,
        ])
    }
}
