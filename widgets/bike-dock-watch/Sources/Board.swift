import SwiftUI
import DockMagicKit

typealias Ink = PrintInk

struct Slots: View {
    let station: Station
    @Environment(\.accessibilityReduceMotion) var reduce
    static func layout(_ bikes: Int, _ slots: Int) -> (Int, Int) {
        let total = bikes + slots
        guard total > 64 else { return (total, bikes) }
        let part = Int((64 * Double(bikes) / Double(total)).rounded())
        return (64, min(slots > 0 ? 63 : 64, max(bikes > 0 ? 1 : 0, part)))
    }
    var body: some View {
        if let bikes = station.bikes, let slots = station.slots, bikes + slots > 0 {
            let (length, filled) = Self.layout(bikes, slots)
            HStack(spacing: length > 36 ? 1.5 : 3) {
                ForEach(0..<length, id: \.self) { i in
                    let full = i < filled
                    let cell = RoundedRectangle(cornerRadius: length > 36 ? 1.5 : 3)
                    cell.fill(full ? Ink.teal : Ink.white)
                        .overlay(cell.strokeBorder(full ? Ink.ink : Ink.red, lineWidth: 1.4))
                        .overlay(alignment: .top) {
                            if full && length < 42 {
                                Capsule().fill(Ink.paper).frame(width: length > 30 ? 3 : 5, height: 2).padding(.top, 3)
                            }
                        }
                        .frame(maxWidth: 28)
                        .keyframeAnimator(initialValue: CGFloat.zero, trigger: [full ? 1 : 0, bikes+slots, bikes+slots > 64 ? bikes : 0]) { view, dy in
                            view.offset(y: reduce ? 0 : dy)
                        } keyframes: { _ in
                            LinearKeyframe(-4, duration: 0.07)
                            CubicKeyframe(1.7, duration: 0.09)
                            CubicKeyframe(-0.65, duration: 0.06)
                            CubicKeyframe(0, duration: 0.08)
                        }
                }
            }.frame(height: 18).frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityHidden(true)
        } else {
            Text(station.closed ? "Station closed" : station.bikes == nil ? "Bike count unavailable" : station.slots == nil ? "Slot count unavailable" : "No usable docks")
                .font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.rust).frame(height: 18)
        }
    }
}

struct StopRow: View {
    @ObservedObject var model: Transit
    let station: Station
    let now: Date

    func count(_ n: Int?, label: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(n.map(String.init) ?? "–").font(Ink.type(23,.black)).monospacedDigit()
            Text(n == 1 ? label : label + "s").font(Ink.type(13))
        }.foregroundStyle(color).fixedSize()
    }
    var body: some View {
        let w = model.watch
        let isMain = station.id == w.main?.id
        let old = w.old(station, at: now) || model.error != nil
        let single = w.saved.count == 1
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Button { model.change { $0.promote(station) } } label: {
                    Image(systemName: isMain ? "star.fill" : "star").font(.system(size: 17, weight: .bold))
                        .foregroundStyle(isMain ? Ink.red : Ink.teal).frame(width: 22, height: 25)
                }.help(isMain ? "Main Dock station" : "Show on the Dock")
                .accessibilityLabel(isMain ? "Main station" : "Make main station")
                Text(station.name).font(Ink.type(single ? 22 : 18,.heavy))
                    .fixedSize(horizontal: false, vertical: true).help(station.name)
                Spacer(minLength: 0)
                if !single {
                    count(station.bikes, label: "bike", color: Ink.ink)
                    count(station.slots, label: "slot", color: Ink.rust)
                }
            }
            if single {
                HStack(spacing: 18) {
                    count(station.bikes, label: "bike", color: Ink.ink)
                    Canvas { g, _ in Ink.wheel(&g, CGPoint(x: 22, y: 22), 21, Ink.ink, accent: Ink.red) }
                        .frame(width:44,height:44)
                    count(station.slots, label: "slot", color: Ink.rust)
                }.frame(maxWidth:.infinity).padding(.vertical, 8)
            }
            Slots(station: station)
            if old || (station.bikes ?? 0) + (station.slots ?? 0) > 64 {
                Text(old ? "Old reading" : "Slots shown in proportion").font(.system(size: 11, weight: .bold)).foregroundStyle(Ink.rust)
            }
        }.padding(.horizontal, 11).padding(.vertical, 10)
        .contextMenu {
            Button("Remove station") { model.change { $0.toggle(station) } }
        }
        .background(isMain ? Ink.pale : Ink.white, in: RoundedRectangle(cornerRadius: 9))
    }
}

struct Morning: View {
    @ObservedObject var model: Transit
    func step(_ delta: Int) -> some View {
        Button {
            model.change { $0.limit += delta; $0.warned = nil }
        } label: {
            Image(systemName: delta > 0 ? "plus" : "minus").font(.system(size: 12, weight: .heavy))
                .frame(width: 24, height: 24).background(Ink.white, in: Circle())
        }.disabled(!(1...99).contains(model.watch.limit + delta))
        .accessibilityLabel(delta > 0 ? "Raise limit" : "Lower limit")
    }
    var body: some View {
        let w = model.watch
        let low = w.enabled && (w.morning?.bikes ?? Int.max) < w.limit
        VStack(spacing: 6) {
            HStack(spacing: 7) {
                Image(systemName: low ? "bell.badge.fill" : "bell.fill").foregroundStyle(Ink.rust)
                Text("Morning alert").font(Ink.type(17, .heavy))
                Text("5 AM – noon").font(.system(size: 12, weight: .medium))
                Spacer()
                Button {
                    let on = !w.enabled
                    model.change { $0.enabled = on; $0.alertBlocked = false; $0.warned = nil }
                    if on { Task { await model.load() } }
                } label: {
                    Text(w.enabled ? "On" : "Off")
                        .font(.system(size: 12, weight: .bold))
                        .frame(width: 44, height: 23)
                        .foregroundStyle(w.enabled ? Ink.paper : Ink.ink)
                        .background(w.enabled ? Ink.teal : Ink.white, in: Capsule())
                }.accessibilityLabel("Morning alert").accessibilityValue(w.enabled ? "On" : "Off")
            }
            HStack(spacing: 6) {
                Menu {
                    ForEach(w.saved) { s in
                        Button(s.name) { model.change { $0.morningID = s.id; $0.warned = nil } }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(w.morning?.name ?? "Pick station").lineLimit(3).fixedSize(horizontal: false, vertical: true)
                        Image(systemName: "chevron.down").font(.system(size: 11,weight: .bold))
                    }.font(.system(size: 13,weight: .bold))
                }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Text("Below").font(.system(size: 12, weight: .medium))
                step(-1)
                Text("\(w.limit)").font(Ink.type(17, .black)).monospacedDigit().frame(width: 21)
                step(1)
                Text(w.limit == 1 ? "bike" : "bikes").font(.system(size: 12,weight: .medium))
            }
            if w.alertBlocked { Text("Alerts off. Allow notifications and try again.").font(.system(size: 12)).foregroundStyle(Ink.rust) }
        }.padding(11).background(low ? Ink.red.opacity(0.14) : Ink.pale, in: RoundedRectangle(cornerRadius: 10))
    }
}
