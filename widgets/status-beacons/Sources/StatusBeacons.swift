import DockMagicKit
import SwiftUI

struct StatusBeacons: DockWidget {
    let id = "status-beacons"
    let name = "Status Beacons"
    let symbol = "light.beacon.max"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 300 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Clear","Read failure"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:420,height:478)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { BeaconTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Harbor(c:c) }
}

struct BeaconTile: View {
    let c: TileContext
    @ObservedObject var model = Monitor.shared
    var body: some View {
        let chart = c.isPreview ? Chart.demo(c.previewState,c.previewExample) : model.chart
        let failed = c.isPreview ? c.previewExample == "Read failure" : model.storage == .failed
        let light = failed ? gold : chart.ink
        let frame = RoundedRectangle(cornerRadius:min(c.size.width,c.size.height)*0.22)
        ZStack {
            (c.isHovered ? blue : navy)
            if failed { Sea(light:gold,offline:true) } else if chart.alarm {
                DMAnimation(c,fps:12) { t in Sea(light:light,time:c.isPreview ? 0 : t) }
            } else { Sea(light:light,offline:chart.offline,checking:chart.checking || (!c.isPreview && !model.ready)) }
        }
        .clipShape(frame)
        .overlay(frame.strokeBorder(c.isPopupOpen ? light : .white.opacity(c.isHovered ? 0.65 : 0.16),lineWidth:c.isPopupOpen ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.88 : 1)
        .padding(1)
        .tileValue(failed ? "Couldn’t read saved pages" : chart.label)
        .task { if !c.isPreview { await model.start() } }
    }
}

struct Harbor: View {
    let c: PopupContext
    @ObservedObject var model = Monitor.shared
    var body: some View {
        let chart = c.isPreview ? Chart.demo(c.previewState,c.previewExample) : model.chart
        let failed = c.isPreview ? c.previewExample == "Read failure" : model.storage == .failed
        let loading = !failed && !c.isPreview && !model.ready
        let light = failed ? gold : chart.ink
        VStack(spacing:0) {
            HStack {
                VStack(alignment:.leading,spacing:5) {
                    Text("Status Beacons").font(.system(size:17,weight:.semibold)).foregroundStyle(ivory)
                    Text(failed ? "Read failed" : loading ? "Checking pages" : chart.label).font(.system(size:23,weight:.bold,design:.rounded)).foregroundStyle(light)
                }
                Spacer()
                Sea(light:light,offline:failed || chart.offline,checking:chart.checking || loading).frame(width:112,height:88).clipShape(RoundedRectangle(cornerRadius:12))
            }.padding(.horizontal,20).padding(.top,10).padding(.bottom,8)
            if chart.offline || chart.muted || !model.notice.isEmpty {
                VStack(alignment:.leading) {
                    if chart.offline { Text("Your Mac is offline. Showing last known states.") }
                    if chart.muted { Text("Alerts unavailable. Check notification permissions.") }
                    if !model.notice.isEmpty { Text(model.notice) }
                }.font(.system(size:12)).foregroundStyle(gold).frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,20).padding(.bottom,6)
            }
            if failed {
                VStack(spacing:12) {
                    FloatingBuoy(context:c,light:gold)
                    Text("Couldn’t read your saved pages.").font(.headline)
                    Text("Your saved list hasn’t been changed.").foregroundStyle(ice)
                    Button("Try again") { Task { await model.start(retry:true) } }
                        .buttonStyle(.borderedProminent).tint(blue)
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(blue.opacity(0.5))
            } else if chart.stations.isEmpty {
                VStack(spacing:8) {
                    FloatingBuoy(context:c,light:ice)
                    Text(loading ? "Loading your pages" : "Place your first buoy").font(.headline)
                    Text(loading ? "Reading saved status reports." : "Enter a public status page below. Each buoy tracks one service.")
                        .font(.system(size:14)).foregroundStyle(ice).multilineTextAlignment(.center).frame(maxWidth:280)
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(blue.opacity(0.5))
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(chart.stations) { station in
                            stationView(station,offline:chart.offline)
                        }
                    }.padding(.vertical,4)
                }
            }
            VStack(alignment:.leading,spacing:8) {
                HStack(spacing:8) {
                    TextField("https://status.example.org",text:Binding(get:{model.chart.draft},set:{ model.chart.draft = String($0.prefix(500)); model.notice = ""; model.save() }))
                        .textFieldStyle(.plain).padding(9).background(blue,in:RoundedRectangle(cornerRadius:8))
                        .onSubmit { Task { await model.add() } }
                    Button { Task { await model.add() } } label: {
                        Text("Add").fontWeight(.bold).foregroundStyle(navy).padding(.horizontal,16).padding(.vertical,9).background(ice,in:RoundedRectangle(cornerRadius:8))
                    }.buttonStyle(.plain)
                }.disabled(model.busy || loading || failed)
                Text(model.busy ? "Checking status pages…" : "Use a page that offers /api/v2/summary.json")
                    .font(.system(size:12)).foregroundStyle(ice)
            }.padding(16)
        }.foregroundStyle(.white).background(navy).preferredColorScheme(.dark)
        .task { if !c.isPreview { await model.start() } }
    }

    func stationView(_ station: Station, offline: Bool) -> some View {
        let old = offline || station.error != nil
        let r = station.report
        let trouble = !old && r?.state.trouble == true
        let phase = Double(station.id.utf8.reduce(0) { ($0 * 31 + Int($1)) % 628 }) / 100
        let color = old ? gold : r == nil ? ice : r?.state == .maintenance ? gold : r?.state.trouble == true ? coral : mint
        return HStack(alignment:.top,spacing:4) {
            HStack(alignment:.top,spacing:10) {
                FloatingBuoy(context:c,light:color,trouble:trouble,phase:phase)
                VStack(alignment:.leading,spacing:4) {
                    HStack(spacing:6) {
                        Text(String(station.id.dropFirst(8))).font(.system(size:15,weight:.semibold)).lineLimit(2).truncationMode(.middle)
                        CopyAddress(address:station.id)
                    }
                    if let error = station.error { Text(error).foregroundStyle(gold) }
                    if let r {
                        let count = r.issues.count
                        Text((old ? "Last known · " : "") + r.state.rawValue + " · " + (count == 0 ? "No open incidents" : "\(count) open"))
                            .fontWeight(.semibold).foregroundStyle(color)
                        ForEach(r.issues.indices,id:\.self) { i in Text(r.issues[i]).fontWeight(.medium) }
                        if !r.update.isEmpty { Text(r.update).foregroundStyle(.white.opacity(0.86)) }
                        if let date = r.updated { Text("Updated " + stamp(date)).foregroundStyle(ice).font(.system(size:12)) }
                        Text("Checked " + stamp(r.checked)).foregroundStyle(ice).font(.system(size:12))
                    } else {
                        Text(old ? "No saved report" : "Checking page").foregroundStyle(color)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).fixedSize(horizontal:false,vertical:true)
            }.help(station.id)
            Button {
                guard !model.busy else { return }
                model.chart.stations.removeAll { $0.id == station.id }
                if model.chart.stations.isEmpty { model.chart.offline = false }
                model.notice = ""
                model.save()
            } label: { Image(systemName:"xmark").frame(width:24,height:24).foregroundStyle(ice) }
            .buttonStyle(.plain).disabled(model.busy).accessibilityLabel("Remove "+station.host).help("Remove page")
        }.font(.system(size:13)).padding(.vertical,14).padding(.leading,6).padding(.trailing,12).background(ChartWater())
    }
}

private struct CopyAddress: View {
    let address: String
    @State private var feedback: (id: UUID, label: String)?

    var body: some View {
        Button {
            Task {
                do {
                    try await DM.copy(address)
                    feedback = (UUID(), "Copied")
                } catch {
                    feedback = (UUID(), "Copy failed")
                }
            }
        } label: {
            ZStack {
                Text("Copy address").hidden()
                Text(feedback?.label ?? "Copy address")
            }
            .font(.system(size:12,weight:.semibold))
            .foregroundStyle(feedback == nil ? ice : feedback?.label == "Copied" ? mint : gold)
            .padding(.horizontal,6).frame(height:22)
            .background(navy,in:RoundedRectangle(cornerRadius:6))
        }
        .buttonStyle(.plain).fixedSize()
        .task(id:feedback?.id) {
            guard feedback != nil else { return }
            do { try await Task.sleep(for:.seconds(1.5)) } catch { return }
            feedback = nil
        }
    }
}
