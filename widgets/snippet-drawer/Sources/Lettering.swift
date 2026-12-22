import AppKit
import SwiftUI

struct Lettering {
    var lines: [String]
    var size: CGFloat
    static let hand = "BradleyHandITCTT-Bold"

    // Fit the complete label first. For a tiny tag, prefer intact words to partial ones.
    init(_ title: String, space: CGSize, preferred: CGFloat, printed: Bool = false) {
        let text = title.prefix(180).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        let words = text.components(separatedBy: " ")
        let font = printed ? NSFont.systemFont(ofSize: 20, weight: .semibold) :
            NSFont(name: Self.hand, size: 20) ?? NSFont.systemFont(ofSize: 20)
        let available = max(1, space.width - 1)
        func width(_ line: String) -> CGFloat {
            (line as NSString).size(withAttributes: [.font: font]).width / 20
        }
        let ceiling = max(10.5, min(preferred, space.height * 0.88))
        func fit(_ line: String) -> CGFloat { min(ceiling, available / max(width(line), 0.1)) }
        let floor: CGFloat = 10.5
        let single = fit(text)
        if single >= min(preferred * 0.78, 18) && single >= floor {
            lines = [text]
            size = single
            return
        }
        if words.count > 1, space.height >= 25, !printed {
            let middle = words.indices.dropFirst().min {
                abs(words.prefix($0).joined(separator: " ").count - text.count / 2) <
                abs(words.prefix($1).joined(separator: " ").count - text.count / 2)
            } ?? 1
            let first = words.prefix(middle).joined(separator: " ")
            let last = words.dropFirst(middle).joined(separator: " ")
            let double = min(fit(first), fit(last), (space.height - 1) / 2.3)
            if double >= floor && double > single {
                lines = [first, last]
                size = double
                return
            }
        }
        if single >= floor {
            lines = [text]
            size = single
            return
        }
        if let word = words.first(where: { fit($0) >= floor }) {
            lines = [word]
            size = fit(word)
            return
        }
        var short = String(text.prefix(48))
        while short.count > 1 && fit(short + "…") < floor { short.removeLast() }
        lines = [short + "…"]
        size = floor
    }
}

struct Inscription: View {
    let title: String
    let size: CGFloat
    var printed = false
    var body: some View {
        GeometryReader { geo in
            let ink = Lettering(title, space: geo.size, preferred: size, printed: printed)
            VStack(spacing: 0) {
                ForEach(ink.lines.indices, id: \.self) { i in
                    Text(verbatim: ink.lines[i])
                        .font(printed ? .system(size: ink.size, weight: .semibold) : .custom(Lettering.hand, size: ink.size))
                        .lineLimit(1)
                        .minimumScaleFactor(0.96)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .offset(y: printed ? 0 : -ink.size * 0.045)
        }.accessibilityLabel(title)
    }
}
