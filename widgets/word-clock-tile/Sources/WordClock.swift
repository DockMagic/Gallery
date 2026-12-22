import DockMagicKit
import SwiftUI

struct WordClock: DockWidget {
    let id = "word-clock"
    let name = "Word Clock"
    let symbol = "clock"
    let handlesGlyphTier = true
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 360, height: 440), min: CGSize(width: 280, height: 352))
    }
    var previewExamples: [String] { ["Midnight", "Twenty-five to twelve"] }

    func tile(_ c: TileContext) -> some View {
        ClockPage(example: c.isPreview ? c.previewExample ?? "" : nil) { reading in
            let side = min(c.size.width, c.size.height)
            let card = RoundedRectangle(cornerRadius: side * 0.12, style: .continuous)
            ZStack {
                card.fill(paper)
                if side < 49 || c.tier == .glyph {
                    VStack(spacing: 0) {
                        Text(reading.hours)
                        Text(reading.minutes)
                    }
                    .font(.system(size: min(c.size.width * 0.56, (c.size.height - 6) * 0.44), weight: .heavy, design: .serif))
                    .monospacedDigit()
                    .foregroundStyle(.black)
                } else {
                    TypeGrid(reading: reading, side: side - 7, large: false, animate: c.dockVisible && !c.isPreview)
                }
            }
            .frame(width: c.size.width, height: c.size.height)
            .overlay(card.strokeBorder(.black.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.65 : 0.16),
                                       lineWidth: c.isPopupOpen ? 2.5 : c.isHovered ? 1.5 : 0.5))
            .brightness(c.isPressed ? -0.17 : 0)
            .scaleEffect(c.isPressed ? 0.92 : c.isHovered ? 1 : 0.97)
            .tileValue(reading.time)
        }
    }

    func popup(_ c: PopupContext) -> some View {
        ClockPage(example: c.isPreview ? c.previewExample ?? "" : nil) { reading in
            let side = min(c.size.width - 40, c.size.height - 124)
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    Rule()
                    Text(reading.time).font(.custom("Georgia-Bold", size: 16)).tracking(1).fixedSize()
                    Rule()
                }
                Spacer()
                TypeGrid(reading: reading, side: side, large: true, animate: !c.isPreview)
                Spacer()
                Rectangle().frame(height: 1.5).padding(.bottom, 2)
                Rectangle().frame(height: 0.5).padding(.bottom, 10)
                Text(reading.weekday).font(.system(size: 11, weight: .bold)).tracking(3)
                Text(reading.dateLine).font(.custom("Georgia-Italic", size: 21)).padding(.top, 3)
            }
            .foregroundStyle(.black)
            .padding(.horizontal, 20).padding(.vertical, 18)
            .frame(width: c.size.width, height: c.size.height)
            .background { PaperStock() }
        }
    }
}

private let paper = Color(red: 0.986, green: 0.974, blue: 0.942)

private struct Rule: View {
    var body: some View {
        HStack(spacing: 0) {
            Rectangle().frame(height: 0.6)
            Rectangle().frame(width: 4, height: 4).rotationEffect(.degrees(45))
            Rectangle().frame(height: 0.6)
        }
    }
}

struct Reading {
    static let rows = [
        "ITKISANHALF", "QUARTERXTEN", "TWENTYLFIVE", "PASTHETOARS",
        "ONEQMTWOSIX", "THREEZLFOUR", "FIVEXSEVEND", "EIGHTRNTENS",
        "NINELELEVEN", "TWELVEWHOUR", "BIRDO’CLOCK"
    ]
    static let letters = Array(rows.joined())
    static let hourWords = ["TWELVE","ONE","TWO","THREE","FOUR","FIVE","SIX","SEVEN","EIGHT","NINE","TEN","ELEVEN"]
    let hours, minutes, time, weekday, dateLine: String
    let active: [Int]

    static func indices(hour: Int, minute: Int) -> [Int] {
        let step = (minute + 2) / 5
        let distance = min(step, 12 - step)
        var result = [0, 1, 3, 4]
        func add(_ row: Int, _ column: Int, _ length: Int) {
            let start = row * 11 + column
            result.append(contentsOf: start..<(start + length))
        }
        switch distance {
        case 1: add(2, 7, 4)
        case 2: add(1, 8, 3)
        case 3: add(1, 0, 7)
        case 4: add(2, 0, 6)
        case 5: add(2, 0, 6); add(2, 7, 4)
        case 6: add(0, 7, 4)
        default: break
        }
        if distance > 0 {
            if step <= 6 { add(3, 0, 4) } else { add(3, 6, 2) }
        }
        let h = (hour + (step > 6 ? 1 : 0)) % 12
        let positions = [(9,0),(4,0),(4,5),(5,0),(5,7),(6,0),(4,8),(6,5),(7,0),(8,0),(7,7),(8,5)]
        add(positions[h].0, positions[h].1, hourWords[h].count)
        if distance == 0 { add(10, 4, 7) }
        return result
    }

    init(_ date: Date, zone: TimeZone = .autoupdatingCurrent) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let h = calendar.component(.hour, from: date)
        let m = calendar.component(.minute, from: date)
        hours = String(format: "%02d", h)
        minutes = String(format: "%02d", m)
        time = "\(h % 12 == 0 ? 12 : h % 12):\(minutes) \(h < 12 ? "AM" : "PM")"
        active = Self.indices(hour: h, minute: m)
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = zone
        format.dateFormat = "EEEE"
        weekday = format.string(from: date).uppercased()
        format.dateFormat = "MMMM d, yyyy"
        dateLine = format.string(from: date)
    }
}

private struct ClockPage<Content: View>: View {
    let example: String?
    @ViewBuilder var content: (Reading) -> Content
    var body: some View {
        if let example {
            let minute = example == "Midnight" ? 0 : example == "" ? 555 : 695
            content(Reading(Date(timeIntervalSince1970: 1797984000 + Double(minute * 60)), zone: .gmt))
        } else {
            TimelineView(.everyMinute) { tick in
                content(Reading(tick.date))
            }
        }
    }
}

private struct TypeGrid: View {
    let reading: Reading
    let side: CGFloat
    let large: Bool
    let animate: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let pitch = side / 11
        ZStack {
            ForEach(0..<121, id: \.self) { i in
                let rank = reading.active.firstIndex(of: i)
                let on = rank != nil
                Text(String(Reading.letters[i]))
                    .font(large ? .custom("Georgia-Bold", size: pitch * 0.79) :
                            .system(size: pitch * 0.99, weight: .black))
                    .foregroundStyle(.black)
                    .opacity(on ? 1 : large ? 0.22 : 0.12)
                    .animation(animate && !reduced ? .easeInOut(duration: 0.32)
                        .delay(on ? 0.10 + Double(rank ?? 0) * 0.038 : 0) : nil, value: on)
                    .position(x: (CGFloat(i % 11) + 0.5) * pitch, y: (CGFloat(i / 11) + 0.5) * pitch)
            }
        }
        .frame(width: side, height: side)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.time)
    }
}

private struct PaperStock: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper))
            var fibres = Path()
            var seed: UInt32 = 327
            func fraction() -> CGFloat {
                seed = seed &* 1664525 &+ 1013904223
                return CGFloat(seed) / CGFloat(UInt32.max)
            }
            for _ in 0..<6000 {
                fibres.addRect(CGRect(x: fraction() * size.width, y: fraction() * size.height,
                                      width: 0.5 + fraction() * 1.5, height: 0.5))
            }
            context.fill(fibres, with: .color(.black.opacity(0.055)))
        }
    }
}
