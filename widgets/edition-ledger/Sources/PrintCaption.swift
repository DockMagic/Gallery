import AppKit

extension Edition {
    func inscription(compact: Bool) -> String {
        guard let slot = entries.first?.slot else { return "–/\(size)" }
        let full = slot.label(self)
        guard compact, full.count > 9 else { return full }
        return (slot.proof ? "AP " : "No. ") + String(slot.number)
    }
}

enum SideTitle {
    static func fit(_ title: String, width: CGFloat, size: CGFloat, small: Bool) -> String {
        let font = NSFont(name:"Georgia-Bold",size:size) ?? NSFont.boldSystemFont(ofSize:size)
        func fits(_ value: String) -> Bool {
            (value as NSString).size(withAttributes:[.font:font]).width <= width
        }
        let words = title.split(whereSeparator: { $0.isWhitespace })
        guard let first = words.first else { return "" }
        let line = words.joined(separator:" ")
        if fits(line) { return line }
        if small && fits(String(first)) { return String(first) }
        var prefix = ""
        for word in words {
            let next = prefix.isEmpty ? String(word) : prefix + " " + word
            if !fits(next + "…") { break }
            prefix = next
        }
        if prefix.isEmpty {
            for letter in first {
                if !fits(prefix + String(letter) + "…") { break }
                prefix.append(letter)
            }
        }
        return prefix + "…"
    }
}
