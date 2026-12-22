import SwiftUI
import DockMagicKit

struct BoardPopup: View {
    let c: PopupContext
    @ObservedObject private var store = BoardStore.shared

    var body: some View {
        let display = Display(store, preview: c.isPreview, empty: c.previewState == .empty,
                              failure: c.previewState == .failed, example: c.previewExample)
        let schedule = display.schedule
        let events = schedule.ranked(on: display.today)
        let next = schedule.nearest(on: display.today)
        ZStack {
            Color.housing
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Image(systemName: "airplane.departure")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Color.housing)
                        .frame(width: 39, height: 34)
                        .background(Color.signal, in: RoundedRectangle(cornerRadius: 5))
                    Text("Departures").font(.system(size: 26, weight: .bold))
                    Spacer()
                    Button {
                        store.update { $0.clack.toggle() }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: schedule.clack ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                .frame(width: 20)
                            Text("Clack \(schedule.clack ? "on" : "off")")
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(schedule.clack ? Color.signal : .secondaryInk)
                        .frame(height: 32)
                        .contentShape(Rectangle())
                    }
                    .disabled(!display.ready)
                    .help("Turn the split-flap sound \(schedule.clack ? "off" : "on")")
                    Button {
                        store.update { $0.begin(on: display.today) }
                    } label: {
                        Label(schedule.full ? "Board full" : "Add event", systemImage: schedule.full ? "checkmark" : "plus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(schedule.full ? Color.secondaryInk : .housing)
                            .frame(width: 114, height: 32)
                            .background(schedule.full ? Color.white.opacity(0.08) : .signal,
                                        in: RoundedRectangle(cornerRadius: 7))
                    }
                    .disabled(!display.ready || schedule.full)
                    .keyboardShortcut("n", modifiers: .command)
                }
                .padding(.horizontal, 20).frame(height: 70)
                Rectangle().fill(Color.signal).frame(height: 2)
                HStack(spacing: 16) {
                    Text("EVENT").frame(width: 256, alignment: .leading)
                    Text("DATE").frame(width: 154, alignment: .leading)
                    Text("DAYS LEFT").frame(width: 90, alignment: .trailing)
                    Color.clear.frame(width: 28, height: 1)
                }
                .font(.system(size: 11, weight: .bold)).tracking(1.7)
                .foregroundStyle(Color.signal).frame(height: 36)
                ZStack {
                    VStack(spacing: 0) {
                        ForEach(0..<Schedule.capacity, id: \.self) { row in
                            let entry = row < events.count ? events[row] : nil
                            Button {
                                if let entry { store.update { $0.draft = entry } }
                                else { store.update { $0.begin(on: display.today) } }
                            } label: {
                                BoardRow(entry: entry, today: display.today, index: row,
                                         nearest: entry != nil && entry?.id == next?.id, live: !c.isPreview)
                            }
                            .disabled(!display.ready || (entry == nil && row != events.count))
                            .accessibilityLabel(entry.map { "Edit \($0.name), \($0.date.label), \($0.remaining(on: display.today))" } ?? "Add event")
                            .accessibilityHidden(row > events.count)
                            .help(entry.map { "Edit \($0.name)" } ?? "Add event")
                        }
                    }
                    .opacity(events.isEmpty ? 0.46 : 1)
                    if events.isEmpty {
                        VStack(spacing: 13) {
                            let title = display.ready ? "NO EVENTS" : display.failed ? "BOARD UNAVAILABLE" : "LOADING"
                            FlapStrip(text: title, count: title.count, pitch: 23, height: 39, font: 28)
                            if display.ready {
                                Text("Choose Add event to start your first countdown.")
                                    .foregroundStyle(Color.secondaryInk)
                            } else if display.failed {
                                Button("Couldn’t read saved events. Try again") {
                                    Task { await store.load() }
                                }.foregroundStyle(Color.signal)
                            }
                        }
                        .font(.system(size: 14, weight: .medium))
                        .frame(width: 580, height: 122).background(Color.housing)
                    }
                }
                .frame(height: 240)
                HStack(spacing: 8) {
                    Image(systemName: "calendar")
                    Text("\(display.today.weekday), \(display.today.label)").monospacedDigit()
                    Spacer()
                    if display.failed && display.ready {
                        Button("Changes unsaved · Retry") { store.save() }.foregroundStyle(Color.signal)
                    } else if schedule.full {
                        Text("6 of 6   ·   Edit an event to free a row")
                    } else if display.ready {
                        Text("\(events.count) of 6 events")
                    }
                }
                .foregroundStyle(Color.secondaryInk).font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 20).frame(height: 64)
            }
            .disabled(schedule.draft != nil)
            .accessibilityHidden(schedule.draft != nil)
            if let draft = schedule.draft {
                Color.black.opacity(0.69)
                EventEditor(item: draft, editing: schedule.editing, today: display.today,
                            failed: display.failed, store: store)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.cream)
        .environment(\.locale, Locale(identifier: "en_US"))
        .task { if !c.isPreview { await store.load(); store.checkDate() } }
    }
}

private struct BoardRow: View {
    let entry: Departure?
    let today: Day
    let index: Int
    let nearest: Bool
    let live: Bool
    @State private var hovered = false

    var body: some View {
        let past = entry.map { $0.date < today } ?? false
        let delay = Double(index)*0.04
        let remaining = entry?.remaining(on: today) ?? ""
        HStack(spacing: 16) {
            FlapStrip(text: entry?.title ?? "", count: 16, pitch: 16, height: 34,
                      font: 21, delay: delay, active: live)
            FlapStrip(text: entry?.date.label.uppercased() ?? "", count: 11, pitch: 14, height: 34,
                      font: 18, delay: delay+0.17, active: live)
            FlapStrip(text: remaining, count: 5, pitch: 18, height: 34,
                      font: 23, ink: nearest ? .signal : .cream, delay: delay+0.32, trailing: true, active: live)
            Image(systemName: entry == nil ? "plus" : "pencil")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(hovered ? Color.signal : .secondaryInk)
                .frame(width: 28, height: 32)
                .opacity(entry != nil || hovered ? 1 : 0)
        }
        .frame(height: 40)
        .opacity(entry == nil ? 0.53 : past && !hovered ? 0.67 : 1)
        .background(hovered ? Color.signal.opacity(0.1) : .clear)
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
    }
}
