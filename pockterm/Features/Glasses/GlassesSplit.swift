import Foundation

enum BrowserAddress {
    static func allowed(_ url: URL) -> Bool {
        ["http", "https"].contains(url.scheme?.lowercased()) &&
        url.host?.isEmpty == false && url.user == nil && url.password == nil
    }

    static func resolve(_ raw: String) -> URL? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains("\\"),
              !text.contains(where: { $0.isWhitespace }) else { return nil }
        let value = text.contains("://") ? text : "https://" + text
        guard let url = URL(string: value), allowed(url) else { return nil }
        return url
    }
}

enum GlassesSplit {
    static func terminalWidth(total: CGFloat, fraction: Double) -> CGFloat {
        (total * min(0.7, max(0.3, fraction))).rounded(.down)
    }

    static func isBrowser(_ point: CGPoint, terminal: CGSize, screen: CGSize) -> Bool {
        point.x >= terminal.width && point.x < screen.width &&
        point.y >= 0 && point.y < terminal.height
    }
}
