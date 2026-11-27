import AppKit

struct PixelGlyph {
    let rows: [[Int]]

    // Claude: 8x8 sunburst
    static let claude = PixelGlyph(rows: [
        [0, 0, 0, 1, 1, 0, 0, 0],
        [0, 1, 0, 1, 1, 0, 1, 0],
        [0, 0, 1, 1, 1, 1, 0, 0],
        [1, 1, 1, 1, 1, 1, 1, 1],
        [1, 1, 1, 1, 1, 1, 1, 1],
        [0, 0, 1, 1, 1, 1, 0, 0],
        [0, 1, 0, 1, 1, 0, 1, 0],
        [0, 0, 0, 1, 1, 0, 0, 0],
    ])

    // Codex: 12x12 cloud with a ">_" prompt cut out
    static let codex = PixelGlyph(rows: [
        [0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0],
        [0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0],
        [0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0],
        [0, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1, 0],
        [1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1],
        [1, 1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 1],
        [1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1],
        [1, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1, 1],
        [0, 1, 1, 1, 1, 1, 0, 0, 0, 1, 1, 0],
        [0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0],
        [0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0],
        [0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0],
    ])

    static let gemini = PixelGlyph(rows: [
        [0, 0, 0, 1, 0, 0, 0],
        [0, 0, 0, 1, 0, 0, 0],
        [0, 0, 1, 1, 1, 0, 0],
        [1, 1, 1, 1, 1, 1, 1],
        [0, 0, 1, 1, 1, 0, 0],
        [0, 0, 0, 1, 0, 0, 0],
        [0, 0, 0, 1, 0, 0, 0],
    ])

    func draw(in rect: NSRect, color: NSColor) {
        let n = CGFloat(rows.count)
        let px = rect.width / n
        color.setFill()
        for (y, row) in rows.enumerated() {
            for (x, v) in row.enumerated() where v == 1 {
                let r = NSRect(x: rect.minX + CGFloat(x) * px,
                               y: rect.minY + rect.height - CGFloat(y + 1) * px,
                               width: px, height: px)
                NSBezierPath(rect: r).fill()
            }
        }
    }
}

enum StatusRenderer {
    static let claudeColor = NSColor(calibratedRed: 0.85, green: 0.47, blue: 0.34, alpha: 1)
    static let codexColor = NSColor(calibratedRed: 0.47, green: 0.47, blue: 0.95, alpha: 1)

    static let geminiColor = NSColor(calibratedRed: 0.40, green: 0.78, blue: 0.98, alpha: 1)

    // A fixed column for each provider keeps the item narrow, even at 100%.
    static func image(claude: Double?, codex: Double?, gemini: Double?) -> NSImage {
        let groups = [(claude, claudeColor), (codex, codexColor), (gemini, geminiColor)]
        let column: CGFloat = 30
        return NSImage(size: NSSize(width: 3 * column, height: 18), flipped: false) { _ in
            let font = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
            for (index, group) in groups.enumerated() {
                let text = group.0.map { "\(Int($0.rounded()))%" } ?? "--"
                let label = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.labelColor])
                let x = CGFloat(index) * column
                label.draw(at: NSPoint(x: x + (column - label.size().width) / 2, y: 3))
                group.1.setFill()
                NSRect(x: x + 5, y: 1, width: column - 10, height: 2).fill()
            }
            return true
        }
    }
}
