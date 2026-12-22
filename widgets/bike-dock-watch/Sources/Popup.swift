import SwiftUI
import DockMagicKit

struct WatchPopup: View {
    let c: PopupContext
    @ObservedObject private var model: Transit
    @State private var pickingCity = false
    @State private var finding = false
    @State private var citySearch = ""
    @State private var replacing: Network?
    @State private var linkFailed = false

    init(c: PopupContext) {
        self.c = c
        if c.isPreview {
            let sample = Transit(preview: true)
            sample.ready = true
            sample.networks = Demo.cities
            if c.previewState == .loading {
                sample.networks = []
                sample.loadingCities = true
            } else if c.previewState == .failed {
                sample.networks = []
                sample.citiesError = "Update failed. Check your connection."
            } else if c.previewState != .empty {
                sample.watch = Demo.watch(c.previewExample)
                if c.previewExample == "Last reading" {
                    sample.error = "Update failed."
                    sample.watch.checked = Date().addingTimeInterval(-1200)
                    sample.watch.morningID = "1"
                }
                if c.previewExample == "Station map" {
                    sample.stops = Demo.stops
                    sample.watch.saved = []
                }
            }
            model = sample
        } else { model = .shared }
    }
    var cityMode: Bool { pickingCity || model.watch.network == nil }
    var browse: Bool { finding || model.watch.saved.isEmpty }
    var body: some View {
        VStack(spacing: 0) {
            heading
            VStack(spacing: 9) {
                if !model.ready {
                    if model.storageError { notice("Couldn’t read saved stations", "Retry") { Task { await model.start() } } }
                    else { notice("Opening saved stations") }
                } else if cityMode {
                    directory
                } else {
                    tabs
                    if model.storageError {
                        Button("Changes aren’t saved. Retry") { model.persist() }.foregroundStyle(Ink.rust)
                    }
                    if browse {
                        if model.stops.isEmpty {
                            if model.loading || (model.watch.checked == nil && model.error == nil) { notice("Loading stations") }
                            else { notice(model.error ?? "No fixed stations here", model.error == nil ? "Choose another city" : "Retry") {
                                if model.error == nil { pickingCity = true } else { Task { await model.load() } }
                            } }
                        } else { Finder(model: model).onAppear { finding = true } }
                    } else {
                        board
                    }
                }
                footer
            }.padding(.horizontal, 16).padding(.top, 11).padding(.bottom, 10)
        }.frame(width: c.size.width, height: c.size.height)
        .background(Ink.paper)
        .font(.system(size: 14, weight: .bold))
        .foregroundStyle(Ink.ink).tint(Ink.teal)
        .buttonStyle(.plain)
        .environment(\.colorScheme, .light)
        .environment(\.locale, Locale(identifier: "en_US"))
    }
    var heading: some View {
        HStack(spacing: 12) {
            BikePrint()
            VStack(alignment: .leading,spacing: 2) {
                Text("Bike Dock Watch").font(Ink.type(26,.black))
                if let city = model.watch.network {
                    Button {
                        pickingCity.toggle()
                        citySearch = ""
                        replacing = nil
                    } label: {
                        HStack(spacing: 5) {
                            Text(city.city).lineLimit(1).help(city.city)
                            Image(systemName: "chevron.down").font(.system(size: 11, weight: .black))
                        }.frame(height: 20)
                    }.help("Choose network")
                } else {
                    Text("Choose your network").font(.system(size: 14,weight: .medium))
                }
            }
            Spacer(minLength: 0)
            if !cityMode {
                Button { Task { await model.load() } } label: {
                    Image(systemName: "arrow.clockwise").font(.system(size: 17,weight: .bold))
                        .frame(width: 33,height: 33).background(Ink.teal, in: Circle())
                }.disabled(model.loading).help("Refresh stations").accessibilityLabel("Refresh stations")
            } else if model.watch.network != nil {
                Button("Back") { pickingCity = false; replacing = nil }.frame(height: 30)
            }
        }.padding(.horizontal, 17).frame(height: 76)
        .foregroundStyle(Ink.paper).background(Ink.ink)
    }
    var tabs: some View {
        HStack(spacing: 10) {
            ForEach([false,true],id:\.self) { pick in
                let active = pick == browse
                Button { finding = pick } label: {
                    HStack(spacing: 6) {
                        Image(systemName: pick ? "map" : "star.fill")
                        Text(pick ? "Find stations" : "Saved (\(model.watch.saved.count))")
                    }.font(Ink.type(16,.heavy)).frame(maxWidth: .infinity).frame(height: 32)
                    .foregroundStyle(active ? Ink.paper : Ink.ink)
                    .background(active ? Ink.teal : Ink.pale, in: RoundedRectangle(cornerRadius: 7))
                }.disabled(!pick && model.watch.saved.isEmpty)
            }
        }
    }

    func choose(_ item: Network) {
        model.choose(item)
        replacing = nil
        pickingCity = false
        finding = model.watch.saved.isEmpty
        citySearch = ""
    }

    var directory: some View {
        let groups = Dictionary(grouping: model.networks) { [$0.city, $0.country] }
        let options = model.networks.filter { matches("\($0.city) \($0.name) \($0.country) \($0.region)", citySearch) }
        return VStack(spacing: 9) {
            SearchBox(hint: "Search by city, country or network", query: $citySearch)
            if let next = replacing {
                notice("Replace saved stations with \(next.city)?", "Switch network") { choose(next) }
                Button("Keep my stations") { replacing = nil }.padding(.bottom, 12)
            } else if model.loadingCities || model.networks.isEmpty && model.citiesError == nil {
                notice("Loading networks")
            } else if let issue = model.citiesError {
                notice(issue,"Retry") { Task { await model.directory() } }
            } else if options.isEmpty {
                notice("No matching networks", "Clear search") { citySearch = "" }
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(options) { item in
                            let detail = item.detail(in: groups[[item.city,item.country]] ?? [])
                            Button {
                                if !model.watch.saved.isEmpty && model.watch.network?.id != item.id { replacing = item }
                                else { choose(item) }
                            } label: {
                                HStack(spacing: 10) {
                                    Text(item.country).font(Ink.type(15,.black)).frame(width: 36,height: 30)
                                        .foregroundStyle(Ink.paper).background(Ink.teal,in: RoundedRectangle(cornerRadius: 6))
                                    VStack(alignment: .leading,spacing: 1) {
                                        Text(item.city).font(Ink.type(17,.heavy))
                                        Text(detail).font(.system(size: 12,weight: .medium))
                                    }.fixedSize(horizontal: false, vertical: true).help("\(item.city) · \(detail)")
                                    Spacer()
                                    Image(systemName:"chevron.right").foregroundStyle(Ink.rust)
                                }.padding(.horizontal, 10).padding(.vertical, 6).frame(minHeight: 53)
                                .background(Ink.white, in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
                            }
                        }
                    }.padding(.trailing, 5)
                }.id(citySearch)
            }
        }.task { if !c.isPreview { await model.directory() } }
    }
    var board: some View {
        VStack(spacing: 8) {
            TimelineView(.periodic(from: .now, by: 60)) { tick in
                ScrollView {
                    VStack(spacing: 7) {
                        ForEach(model.watch.saved) { row in
                            StopRow(model: model, station: row, now: tick.date)
                        }
                    }.padding(.trailing, 4)
                }
            }
            Morning(model: model)
        }
    }
    func notice(_ title: String, _ action: String? = nil, tap: @escaping () -> Void = {}) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Canvas { g,_ in PrintInk.wheel(&g, CGPoint(x: 32,y:32),31,Ink.ink,accent:Ink.red) }
                .frame(width:64,height:64)
            Text(title).font(Ink.type(20, .heavy)).multilineTextAlignment(.center).lineLimit(3)
            if let action {
                Button(action,action: tap).padding(.horizontal, 17).frame(height: 32)
                    .foregroundStyle(Ink.paper).background(Ink.teal,in:Capsule())
            }
            Spacer()
        }.frame(maxWidth: .infinity)
    }
    var footer: some View {
        HStack(spacing: 6) {
            if !cityMode {
                TimelineView(.periodic(from: .now, by: 60)) { t in
                    let age = max(0,Int(t.date.timeIntervalSince(model.watch.checked ?? t.date)/60))
                    let time = age == 0 ? "just now" : age < 60 ? "\(age) min ago" : "\(age/60) hr ago"
                    let failed = model.error != nil
                    Text(model.loading ? "Checking stations" : failed ? "Failed · last check " + (model.watch.checked == nil ? "unavailable" : time) : "Checked " + time)
                        .foregroundStyle(failed ? Ink.rust : Ink.teal)
                }
            } else if !model.networks.isEmpty {
                Text("\(model.networks.count) networks")
            }
            Spacer(minLength: 0)
            Button {
                Task {
                    do { try await DM.openURL("https://citybik.es"); linkFailed = false }
                    catch { linkFailed = true }
                }
            } label: {
                Text(linkFailed ? "Link blocked · citybik.es" : "Data · citybik.es ↗")
            }.help("Open the data source")
        }.lineLimit(1).font(.system(size:12,weight:.semibold)).frame(height: 20)
    }
}
