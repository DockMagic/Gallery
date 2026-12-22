import DockMagicKit
import SwiftUI

struct OrbitCitiesPopup: View {
    let c: PopupContext
    @ObservedObject private var model = Atlas.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var editing = false
    @State private var query = ""
    @State private var plan: Date?
    @State private var copyMessage: String?
    @FocusState private var searching: Bool

    var selection: Selection {
        if !c.isPreview { return model.selection }
        return c.previewState == .empty ? Selection() : exampleSelection(c.previewExample)
    }
    var adding: Bool { editing || c.previewExample == "Adding cities" }
    var ready: Bool { c.isPreview || model.ready }
    var error: String? { c.isPreview ? nil : model.error }

    var body: some View {
        TimelineView(.everyMinute) { tick in
            let now = c.isPreview ? Clock.preview(c.previewExample) : Clock.minute(tick.date)
            let planned = c.previewExample == "Meeting • midnight" ? Clock.shift(now,steps: 3) : plan
            let date = planned ?? now
            let utc = Civil(date)
            let sun = Sun(date)
            let cities = selection.cities
            let readings = cities.map { Reading($0,date,sun) }
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Canvas { g,_ in
                        g.translateBy(x: 16,y: 16)
                        g.stroke(disc(11), with: .color(.bronze), lineWidth: 0.85)
                        rose(&g, radius: 16)
                    }.frame(width: 32,height: 32)
                    Text("Orbit Cities").font(.system(size: 25,weight: .medium,design: .serif))
                    Spacer()
                    Text("\(utc.day)   ·   \(utc.time) UTC")
                        .font(.system(size: 14,weight: .medium,design: .serif)).monospacedDigit().foregroundColor(.gold)
                    Button {
                        togglePicker()
                    } label: {
                        Label(adding ? "Done" : "Add city",systemImage: adding ? "checkmark" : "plus")
                            .frame(width: 100,height: 31)
                    }
                    .buttonStyle(Engraved())
                    .disabled(!ready)
                    .keyboardShortcut("n")
                }
                .padding(.horizontal,22)
                .frame(height: 62)
                Filigree()
                HStack(spacing: 12) {
                    VStack(spacing: 0) {
                        Astrolabe(context: c,date: date,sun: sun,readings: readings,pinned: selection.pinned,planned: $plan)
                        HStack(spacing: 10) {
                            stepButton(-1,date)
                            Button { plan = nil } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: planned == nil ? "dot.radiowaves.left.and.right" : "arrow.counterclockwise")
                                    Text(planned == nil ? "Live" : "Back to now")
                                }
                                .frame(width: 120,height: 32)
                            }
                            .buttonStyle(Engraved(highlight: planned == nil))
                            .keyboardShortcut("0")
                            stepButton(1,date)
                        }
                        Text("Drag the brass handle to change the time")
                            .font(.system(size: 12)).foregroundColor(.mist)
                            .frame(height: 26)
                    }
                    VStack(spacing: 0) {
                        if let error {
                            HStack {
                                Text(error)
                                Spacer()
                                Button("Retry") {
                                    if model.ready { model.update(model.selection) }
                                    else { Task { await model.load() } }
                                }.foregroundColor(.gold)
                            }.font(.system(size: 13)).frame(height: 30)
                        }
                        if adding {
                            picker
                        } else if !ready {
                            Spacer()
                            if error == nil { Text("Loading cities…") }
                            Spacer()
                        } else if readings.isEmpty {
                            firstRun
                        } else {
                            cityList(readings)
                            Button {
                                let line = Clock.meeting(cities, at: date)
                                Task {
                                    do {
                                        try await DM.copy(line)
                                        copyMessage = "Copied \(cities.count) \(cities.count == 1 ? "time" : "times")"
                                    } catch { copyMessage = "Copy failed · Try again" }
                                }
                            } label: {
                                Label(copyMessage ?? "Copy meeting line", systemImage: copyMessage == nil ? "doc.on.doc" : copyMessage!.hasPrefix("Copied") ? "checkmark" : "exclamationmark.circle")
                                    .frame(maxWidth: .infinity).frame(height: 38)
                            }
                            .buttonStyle(Engraved(primary: true))
                            .keyboardShortcut("c",modifiers: [.command,.shift])
                            .help(Clock.meeting(cities, at: date))
                            .padding(.top,10)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 408)
                    .padding(.trailing,20)
                }.padding(.leading,10)
            }
            .frame(width: c.size.width, height: c.size.height,alignment: .top)
            .background(
                RadialGradient(colors: [Color(ink: 0x17374a),.navy,.midnight], center: UnitPoint(x: 0.28,y: 0.47), startRadius: 18,endRadius: 387)
            )
            .onChange(of: date) { _,_ in copyMessage = nil }
            .onChange(of: selection) { _,_ in copyMessage = nil }
        }
        .buttonStyle(.plain)
        .foregroundColor(.paper)
        .lineLimit(1)
        .environment(\.locale,Locale(identifier: "en_US"))
        .task { if !c.isPreview { await model.load() } }
    }

    func stepButton(_ step: Int, _ date: Date) -> some View {
        Button {
            plan = Clock.shift(date,steps: step)
        } label: {
            Text(step == 1 ? "+15 min" : "−15 min").frame(width: 78,height: 32)
        }
        .buttonStyle(Engraved())
        .keyboardShortcut(step == 1 ? .rightArrow : .leftArrow,modifiers: [.command])
    }

    func togglePicker() {
        withAnimation(reduced ? nil : .easeInOut(duration: 0.18)) { editing.toggle() }
        query = ""
        searching = editing
    }

    var firstRun: some View {
        VStack(spacing: 15) {
            Image(systemName: "globe.asia.australia").font(.system(size: 42,weight: .light)).foregroundColor(.gold)
            Text("Choose your first city").font(.system(size: 21,design: .serif))
            Text("Its local time will appear on the Dock. Add up to \(Selection.limit) cities to compare times around the dial.")
                .multilineTextAlignment(.center).lineLimit(4).lineSpacing(4)
                .font(.system(size: 14)).foregroundColor(.mist)
            Button { togglePicker() } label: {
                Label("Choose a city",systemImage: "plus").frame(width: 166,height: 36)
            }.buttonStyle(Engraved(primary: true))
        }.padding(12)
    }

    func cityList(_ readings: [Reading]) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text("CITIES  ·  \(readings.count)").tracking(1.4).bold().foregroundColor(.gold)
                Spacer()
                Text("Select to pin on Dock").foregroundColor(.mist)
            }
            .font(.system(size: 12)).frame(height: 26)
            ScrollView {
                VStack(spacing: 3) {
                    ForEach(readings) { item in
                        let pin = selection.pinned == item.id
                        let tone: Color = item.day ? .gold : .patina
                        Button {
                            var value = model.selection
                            value.pinned = item.id
                            model.update(value)
                        } label: {
                            HStack(spacing: 8) {
                                VStack(spacing: 5) {
                                    Image(systemName: item.day ? "sun.max.fill" : "moon.stars.fill").font(.system(size: 15))
                                    Text(item.id).font(.system(size: 10,weight: .bold)).tracking(0.6)
                                }.foregroundColor(tone).frame(width: 31)
                                VStack(alignment: .leading,spacing: 5) {
                                    HStack(spacing: 4) {
                                        Text(item.city.name).font(.system(size: 15,weight: .medium,design: .serif)).minimumScaleFactor(0.8)
                                        if pin {
                                            Image(systemName: "pin.fill").font(.system(size: 11)).foregroundColor(.gold)
                                        }
                                    }
                                    Text(item.local.day).font(.system(size: 12)).foregroundColor(.mist)
                                }
                                Spacer(minLength: 0)
                                VStack(alignment: .trailing,spacing: 2) {
                                    Text(item.local.time).font(.system(size: 21,weight: .medium,design: .serif)).monospacedDigit()
                                    Text(item.local.offset).font(.system(size: 11)).foregroundColor(.mist)
                                }
                            }
                            .padding(.horizontal,10).frame(height: 61)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(RowStyle(selected: pin))
                        .help(pin ? "Pinned on the Dock" : "Show \(item.city.name) on the Dock")
                        .accessibilityLabel("\(item.city.name), \(item.local.time), \(item.day ? "day" : "night"), \(pin ? "pinned" : "pin on Dock")")
                        .contextMenu {
                            Button("Remove \(item.city.name)") { change(item.city, remove: true) }
                        }
                    }
                }
            }
        }
    }

    func change(_ city: City, remove: Bool) {
        var value = model.selection
        if remove { value.remove(city.id) }
        else { value.add(city.id) }
        model.update(value)
    }

    var picker: some View {
        let matches = City.matching(query)
        let full = selection.ids.count >= Selection.limit
        return VStack(spacing: 8) {
            HStack {
                Image(systemName: "magnifyingglass")
                TextField("City, country or code",text: $query)
                    .textFieldStyle(.plain).focused($searching)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").frame(width: 22,height: 22)
                    }.accessibilityLabel("Clear search")
                }
            }.font(.system(size: 14)).padding(.horizontal,10).frame(height: 34)
                .background(.white.opacity(0.08),in: RoundedRectangle(cornerRadius: 7))
            HStack {
                Text(full ? "Remove a city to add another" : "Add or remove cities")
                Spacer()
                Text("\(selection.ids.count) / \(Selection.limit)")
            }.font(.system(size: 12)).foregroundColor(.gold)
            if matches.isEmpty {
                Spacer()
                Text("No cities found").foregroundColor(.mist)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(matches) { city in
                            let included = selection.ids.contains(city.id)
                            Button { change(city,remove: included) } label: {
                                HStack {
                                    Text(city.id).font(.system(size: 11,weight: .bold)).foregroundColor(.gold).frame(width: 31)
                                    Text(city.name).font(.system(size: 14,design: .serif)).minimumScaleFactor(0.8)
                                    Spacer(minLength: 1)
                                    Text(city.country).font(.system(size: 11)).foregroundColor(.mist)
                                    Image(systemName: included ? "minus.circle.fill" : "plus.circle")
                                        .foregroundColor(included ? .patina : .gold)
                                }
                                .padding(.horizontal,6).frame(height: 36).contentShape(Rectangle())
                            }
                            .buttonStyle(RowStyle(selected: included))
                            .disabled(full && !included)
                            .opacity(full && !included ? 0.5 : 1)
                            .accessibilityLabel("\(included ? "Remove" : "Add") \(city.name)")
                        }
                    }
                }.id(query)
            }
        }
    }
}

struct Filigree: View {
    var body: some View {
        Canvas { g,size in
            g.translateBy(x: size.width/2, y: 4)
            for side in [-1.0,1.0] {
                let end = CGFloat(side) * (size.width/2 - 20)
                g.stroke(line(CGPoint(x: side * 9,y: 0), CGPoint(x: end,y: 0)), with: .color(.bronze.opacity(0.8)), lineWidth: 0.7)
                g.stroke(line(CGPoint(x: side * 14,y: 2), CGPoint(x: end,y: 2)), with: .color(.bronze.opacity(0.35)), lineWidth: 0.55)
            }
            rose(&g, radius: 5)
        }.frame(height: 8)
    }
}

struct RowStyle: ButtonStyle {
    let selected: Bool
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(RoundedRectangle(cornerRadius: 8).fill(selected ? Color.gold.opacity(0.105) : .white.opacity(hovered ? 0.1 : 0.025)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.gold.opacity(selected ? 0.65 : hovered ? 0.4 : 0)))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .onHover { hovered = $0 }
    }
}

struct Engraved: ButtonStyle {
    var primary = false
    var highlight = false
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduced
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: primary ? 14 : 13,weight: .semibold))
            .foregroundColor(primary ? .midnight : highlight ? .patina : .gold)
            .background {
                if primary { RoundedRectangle(cornerRadius: 8).fill(Color.brass) }
                else { RoundedRectangle(cornerRadius: 8).fill(Color.midnight.opacity(0.4)) }
            }
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(highlight ? Color.patina.opacity(0.6) : Color.gold.opacity(primary ? 1 : 0.6)))
            .brightness(configuration.isPressed ? -0.1 : hovered ? 0.1 : 0)
            .animation(reduced ? nil : .easeInOut(duration: 0.17),value: hovered)
            .onHover { hovered = $0 }
    }
}
