import SwiftUI
import DockMagicKit

enum Wheel {
    static func phase(at now: Date, from start: Date) -> Double {
        min(1, max(0, now.timeIntervalSince(start)))
    }

    static func digit(_ base: Int, row: Int) -> Int {
        (base + row + 10) % 10
    }

    static func projection(row: Int, phase: Double) -> (offset: Double, scale: Double) {
        let angle = (Double(row) - phase) * 1.06
        return (0.59 * sin(angle), abs(angle) < .pi / 2 ? cos(angle) : 0)
    }

    static func dayRoll(at now: Date, cal: Calendar = LifeTime.calendar) -> Date? {
        guard let end = cal.dateInterval(of: .day, for: now)?.end,
              end.timeIntervalSince(now) <= 1 else { return nil }
        return end.addingTimeInterval(-1)
    }
}

struct Drum: View {
    let char: Character
    let phase: Double

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            guard w > 0, h > 0 else { return }
            let font = Font.system(size: min(w * 1.78, h * 0.76), weight: .bold)
                .width(.condensed).monospacedDigit()
            for row in -1...2 {
                let p = Wheel.projection(row:row, phase:phase)
                guard p.scale > 0 else { continue }
                let label: String
                if let digit = char.wholeNumberValue {
                    label = String(Wheel.digit(digit,row:row))
                } else {
                    guard row == 0 else { continue }
                    label = String(char)
                }
                var g = context
                g.translateBy(x:w/2, y:h * (0.5 + p.offset))
                g.scaleBy(x:1, y:p.scale)
                let text = Text(label).font(font)
                g.draw(text.foregroundColor(.black.opacity(0.72)), at:CGPoint(x:0,y:min(1,h*0.025)))
                g.draw(text.foregroundColor(.white), at:.zero)
            }
        }.clipped()
    }
}
