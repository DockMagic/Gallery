import DockMagicKit
import SwiftUI
import AppKit

struct CourtUmpire: DockWidget {
    let id = "court-umpire"
    let name = "Court Umpire"
    let symbol = "tennisball"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Golden point", "Advantage", "Tiebreak", "Final", "History", "No results"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 448, height: 466)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { CourtUmpireTile(c: c) }
    func popup(_ c: PopupContext) -> some View { CourtUmpirePopup(c: c) }
}

struct CourtUmpireTile: View {
    let c: TileContext
    @ObservedObject private var model = CourtStore.shared
    var w: CGFloat { c.size.width }
    var h: CGFloat { c.size.height }
    var body: some View {
        ZStack {
            Timber(highlight: c.isHovered, open: c.isPopupOpen, pressed: c.isPressed)
            switch CourtFace.face(model, preview: c.isPreview, state: c.previewState, example: c.previewExample) {
            case .loading: placard("Opening", "Wait", "Reading scores")
            case .failed: placard("Read error", "Error", "Open to retry")
            case .board(let book):
                if let m = book.live {
                    Group {
                        if c.tier == .full || (c.tier == .compact && w >= 69 && h >= 51) { standings(m) }
                        else { compact(m) }
                    }.tileValue(summary(m))
                } else if let m = book.final, let winner = m.score.winner, let lines = m.finalLines {
                    result(m.setup, winner, lines.sets, lines.games)
                        .tileValue("\(m.setup.name(winner)) won \(lines.sets) sets. \(lines.games)")
                } else {
                    placard("New match", "Play", "Tap to set up")
                }
            }
            if !c.isPreview && (model.unsaved || model.full) {
                Text(model.full ? "Full" : "Unsaved").font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(Color.well).padding(2).background(Color.sun, in: Capsule())
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }.frame(width: w, height: h).foregroundStyle(Color.parchment)
    }

    func summary(_ m: Match) -> String {
        let s = m.score
        return Side.allCases.map { side in
            let sets = s.sets[side], games = s.games[side]
            let points = s.card(side)
            return "\(m.setup.name(side)), \(sets) \(sets == 1 ? "set" : "sets"), \(games) \(games == 1 ? "game" : "games"), " + (points == "Ad" ? "advantage" : "\(points) \(points == "1" ? "point" : "points")") + (side == s.server ? ", serving" : "")
        }.joined(separator: ". ") + ". " + s.situation
    }

    func placard(_ title: String, _ short: String, _ detail: String) -> some View {
        let horizontal = w > h * 1.65
        let tiny = w < 60
        let large = h > 70 && horizontal
        let d = horizontal ? min(h * 0.54, w * 0.18) : min(w * 0.32, h * 0.43)
        return Group {
            if horizontal {
                HStack(spacing: max(4, w * 0.055)) {
                    CourtMark().frame(width: d * 1.85, height: d)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.system(size: max(10, h * 0.229), weight: .bold, design: .serif))
                        if h >= 49 {
                            Text(detail).font(.system(size: large ? 14 : 10, weight: .medium)).foregroundStyle(Color.mintInk)
                        }
                    }
                }.padding(.horizontal, 4)
            } else {
                VStack(spacing: h > 45 ? 4 : 0) {
                    CourtMark().frame(width: d * 1.86, height: d)
                    Text(tiny ? short : title).font(.system(size: max(10, h * 0.16), weight: .bold, design: .serif))
                    if h > 60 { Text(detail).font(.system(size: 10)).foregroundStyle(Color.mintInk) }
                }.padding(.horizontal, 3)
            }
        }.lineLimit(1).minimumScaleFactor(0.85).tileValue(title + ". " + detail)
    }

    func teamLabel(_ setup: Setup, _ team: Side, width: CGFloat, size: CGFloat, initial: Bool) -> some View {
        let font = NSFont.systemFont(ofSize: size, weight: .bold)
        let serif = font.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: size) } ?? font
        let tag = initial ? setup.initial(team) : setup.short(team) { candidate in
            (candidate as NSString).size(withAttributes: [.font: serif]).width.rounded(.up) <= width
        }
        return Text(tag).font(Font(serif)).lineLimit(1).minimumScaleFactor(0.8)
    }

    @ViewBuilder func result(_ setup: Setup, _ winner: Side, _ sets: String, _ games: String) -> some View {
        let tiny = w < 60
        let bottom = c.edge == .bottom
        let glyph = c.tier == .glyph
        let size = max(11, h * 0.26)
        let cup = Image(systemName: "trophy.fill")
        if bottom && c.tier == .compact {
            VStack(spacing: 1) {
                HStack(spacing: 4) {
                    cup.font(.system(size: size)).foregroundStyle(Color.sun)
                    ViewThatFits(in: .horizontal) {
                        Text(setup.name(winner) + " won").font(.system(size: size, weight: .bold, design: .serif)).fixedSize()
                        teamLabel(setup, winner, width: w - size - 16, size: size, initial: false)
                    }
                }
                Text(games).font(.system(size: size, weight: .bold, design: .rounded))
                    .monospacedDigit().foregroundStyle(Color.sun).minimumScaleFactor(0.9)
            }.lineLimit(1).padding(.horizontal, 4)
        } else if bottom && !glyph {
            let trophy = min(h * 0.55, w * 0.19)
            let gap = max(5, w * 0.055)
            let space = w - trophy - gap - 12
            HStack(spacing: gap) {
                cup.resizable().scaledToFit().frame(width: trophy, height: trophy).foregroundStyle(Color.sun)
                VStack(alignment: .leading, spacing: h > 45 ? 2 : 0) {
                    ViewThatFits(in: .horizontal) {
                        Text(setup.name(winner) + " won").font(.system(size: size, weight: .bold, design: .serif)).fixedSize()
                        teamLabel(setup, winner, width: space, size: size, initial: false)
                    }
                    Text(games).font(.system(size: size * 1.04, weight: .bold, design: .rounded))
                        .monospacedDigit().foregroundStyle(Color.sun).minimumScaleFactor(0.82)
                }.lineLimit(1).frame(width: space, alignment: .leading)
            }
        } else {
            let symbolSize = tiny ? 9.0 : min(15, h * 0.32)
            let nameWidth = w - symbolSize - 12
            VStack(spacing: h > 40 ? 2 : h < 27 ? -1 : 0) {
                HStack(spacing: 3) {
                    cup.font(.system(size: symbolSize)).foregroundStyle(Color.sun)
                    teamLabel(setup, winner, width: nameWidth, size: tiny ? 10 : min(14, size), initial: tiny)
                        .frame(maxWidth: nameWidth)
                }.fixedSize(horizontal: true, vertical: false)
                Text(sets).font(.system(size: max(11, h * 0.34), weight: .heavy, design: .rounded))
                    .monospacedDigit().foregroundStyle(Color.sun)
                if h >= 55 {
                    Text(games).font(.system(size: 11, weight: .bold, design: .rounded))
                        .monospacedDigit().minimumScaleFactor(0.86).lineLimit(1).padding(.horizontal, 4)
                }
            }.padding(.top, h < 27 ? 2 : 0)
        }
    }

    func standings(_ m: Match) -> some View {
        let s = m.score
        let side = w < 120
        let roomy = w >= 180
        let big = w >= 245
        let tight = side && w < 77
        let pad: CGFloat = tight ? 2 : side ? 3 : max(4, h * 0.063)
        let heading: CGFloat = max(12, h * 0.19)
        let row = (h - heading - pad * 1.3) / 2
        let base = heading + pad * 0.55
        let top = base + row / 2
        let ball = min(tight ? 8 : side ? 10 : 19, row * 0.5)
        let plus = tight ? 17.0 : side ? 20.0 : min(36, max(20, row * 0.86))
        let gap: CGFloat = side ? 1 : w * 0.021
        let end = w - pad - plus / 2
        let points = side ? (w * 0.25) : w * 0.196
        let games = side ? w * 0.171 : w * 0.147
        let sets = w * 0.125
        let px = end - plus / 2 - gap - points / 2
        let gx = px - points / 2 - gap - games / 2
        let sx = gx - games / 2 - gap - sets / 2
        let left = pad + ball + (side ? 0 : gap)
        let labelEnd = roomy ? sx - sets / 2 - gap : gx - games / 2 - gap
        let label = max(8, labelEnd - left)
        let headY = base - heading / 2
        let header = max(10, h * 0.109)
        let nameSize = tight ? 10 : side ? 11 : max(12, row * 0.42)
        let call = s.golden && s.deuce ? "Decider" : s.deuce || s.breaker ? s.situation : "Team"
        let callWidth = max(32, min(labelEnd - pad, gx - pad - header * 2.18))
        return ZStack(alignment: .topLeading) {
            if !side {
                Text(big ? s.situation : call)
                    .foregroundStyle(Color.sun).lineLimit(1).minimumScaleFactor(0.8)
                    .frame(width: callWidth, alignment: .leading).position(x: pad + callWidth / 2, y: headY)
            }
            if roomy { Text("Sets").position(x: sx, y: headY) }
            Text("Games").position(x: side ? max(20.5, gx - 11) : gx - 2, y: headY)
            Text(big ? "Points" : "Pts").position(x: side ? max(49, px + 1) : px + 1, y: headY)
            ServeRail(side: s.server, span: row, diameter: ball)
                .position(x: pad + ball / 2, y: base + row)
            ForEach(Side.allCases, id: \.self) { team in
                let y = team == .left ? top : top + row
                teamLabel(m.setup, team, width: label, size: nameSize, initial: side)
                    .frame(width: label, alignment: side ? .center : .leading).position(x: left + label / 2, y: y)
                if roomy {
                    FlipCard(value: String(s.sets[team]), font: row * 0.61, gold: true)
                        .frame(width: sets, height: row * 0.8).position(x: sx, y: y)
                }
                FlipCard(value: String(s.games[team]), font: min(games * 0.98, row * 0.71), gold: !roomy)
                    .frame(width: games, height: row * 0.86).position(x: gx, y: y)
                FlipCard(value: s.card(team), font: min(points * 0.81, row * 0.84))
                    .frame(width: points, height: row * 0.97).position(x: px, y: y)
                pointButton(plus).frame(width: max(20, plus), height: max(row, 20))
                    .tileAction(team.rawValue, label: "Point for " + m.setup.name(team))
                    .position(x: end, y: y)
            }
        }.font(.system(size: header, weight: .bold, design: .rounded)).frame(width: w, height: h)
    }

    func pointButton(_ size: CGFloat) -> some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [.sun, .brass], startPoint: .top, endPoint: .bottom))
                .overlay { Circle().strokeBorder(Color.parchment.opacity(0.68), lineWidth: 1) }
                .shadow(color: .black.opacity(0.6), radius: 0.8, y: 0.9)
            Image(systemName: "plus").font(.system(size: size * 0.55, weight: .heavy)).foregroundStyle(Color.well)
        }.frame(width: size * 0.87, height: size * 0.87)
    }

    @Environment(\.accessibilityReduceMotion) private var reduce
    func compact(_ m: Match) -> some View {
        let s = m.score
        let glyph = c.tier == .glyph
        let narrow = w < 60
        let button = !glyph && w >= 94
        let head: CGFloat = narrow ? 10 : max(12, h * 0.32)
        let dot = narrow ? 5.5 : min(head * 0.65, 10)
        let span = w - dot - (narrow ? 5 : 9)
        let height = h - head - (narrow ? 1 : 3)
        let cardW = w * 0.5 - (button ? 23 : narrow ? 3 : 5)
        let plus: CGFloat = 20
        return ZStack {
            Text(s.games.line).font(.system(size: max(10, head * 0.69), weight: .bold, design: .rounded))
                .monospacedDigit().fontWidth(narrow ? .condensed : .standard).foregroundStyle(Color.sun)
                .scaleEffect(x: narrow ? 0.8 : 1, y: 1)
                .position(x: w / 2, y: head * 0.55 + (narrow ? 0 : 1))
            ForEach(Side.allCases, id: \.self) { team in
                let x = (team == .left ? 0.25 : 0.75) * w
                if w >= 48 {
                    Text(m.setup.initial(team)).font(.system(size: 10, weight: .bold, design: .serif))
                        .lineLimit(1).minimumScaleFactor(0.76).frame(width: narrow ? 7 : 11)
                        .position(x: x, y: head * 0.55 + (narrow ? 0 : 1))
                }
                let card = FlipCard(value: s.card(team), font: min(height * 0.9, cardW * 0.81))
                    .frame(width: cardW, height: height)
                if glyph {
                    card.position(x: x, y: head + height / 2 + (narrow ? 0 : 1))
                } else {
                    HStack(spacing: 0) {
                        card
                        if button { pointButton(plus).frame(width: plus) }
                    }.frame(width: w / 2 - 1, height: max(20, height))
                        .tileAction(team.rawValue, label: "Point for " + m.setup.name(team))
                        .position(x: x, y: head + height / 2 + (narrow ? 0 : 1))
                }
            }
            CompactBall(fraction: s.server == .left ? 0 : 1, diameter: dot, span: span, header: head)
                .animation(reduce ? nil : .easeInOut(duration: Motion.rollTime), value: s.server)
                .allowsHitTesting(false)
        }.frame(width: w, height: h)
    }
}
