import SwiftUI
import DockMagicKit

struct SwellWindowPopup: View {
    let c: PopupContext
    @ObservedObject var store = SwellStore.shared
    enum Page { case report, beaches, ratings }
    @State private var page = Page.report
    @State private var pending: Int?
    var book: Logbook { c.isPreview ? PrintSample.book(c.previewState,c.previewExample) : store.book }
    var section: Page {
        if c.previewExample == "Ratings" { return .ratings }
        if c.previewExample == "Beaches" || book.active == nil && (c.isPreview || store.restored) { return .beaches }
        return page
    }
    var issue: String? {
        if c.isPreview { return c.previewState == .failed || c.previewExample == "Cached" ? "Offline" : nil }
        return book.active.flatMap { store.issues[$0.id] }
    }
    var rule: some View { Rectangle().fill(Ink.blue.opacity(0.28)).frame(height:0.7) }
    func icon(_ symbol: String,_ label: String, action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:symbol).frame(width:30,height:30).contentShape(Rectangle())
        }.help(label).accessibilityLabel(label)
    }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:6) {
                Image(systemName:"water.waves").foregroundStyle(Ink.rust).font(.system(size:17,weight:.bold))
                Text("SWELL WINDOW").tracking(2.1).font(.system(size:13,weight:.bold,design:.serif))
                Spacer()
                if section == .report && (c.isPreview || store.restored) {
                    icon("arrow.clockwise","Refresh forecast") {
                        if let place = book.active { Task { await store.load(place) } }
                        else { Task { await store.refresh() } }
                    }.disabled(!store.loading.isEmpty)
                    icon("mappin.and.ellipse","Saved beaches") { page = .beaches }
                    icon("slider.horizontal.3","Units and ratings") { page = .ratings }
                } else if book.active != nil {
                    Button("Done") { page = .report; pending = nil }
                        .font(.system(size:14,weight:.semibold)).foregroundStyle(Ink.rust).frame(height:32)
                }
            }.padding(.horizontal,18).frame(height:46)
            rule
            switch section {
            case .report: report
            case .ratings: settings
            case .beaches: beaches
            }
            if store.storageProblem && !c.isPreview {
                Text("Couldn’t read or save changes locally.").font(.caption).foregroundStyle(Ink.rust)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Ink.deep)
        .frame(width:c.size.width,height:c.size.height,alignment:.top)
        .background(Ink.paper)
        .task { if !c.isPreview && !store.restored { await store.refresh() } }
    }
    func scene(_ hour: Hour?) -> some View {
        Seascape(wave:SwellShape(height:hour?.swell ?? 1.7,period:hour?.spacing ?? 12),poster:true)
            .frame(height:142).clipped()
    }
    @ViewBuilder var report: some View {
        if let place = book.active, let forecast = book.reading, let row = forecast.current {
            ZStack(alignment:.topLeading) {
                scene(row)
                VStack(alignment:.leading,spacing:3) {
                    Button { page = .beaches } label: {
                        HStack(spacing:6) {
                            Text(place.name).font(.system(size:22,weight:.bold,design:.serif)).lineLimit(1).minimumScaleFactor(0.72)
                            Image(systemName:"chevron.down").font(.system(size:11,weight:.bold))
                        }.frame(maxWidth:265,alignment:.leading).contentShape(Rectangle())
                    }
                    HStack(alignment:.firstTextBaseline,spacing:4) {
                        Text(book.unit.value(row.swell)).font(.system(size:39,weight:.bold,design:.serif))
                        Text(book.unit.rawValue).font(.system(size:21,weight:.bold,design:.serif))
                        Text("·  \(number(row.spacing)) s").font(.system(size:18,weight:.semibold,design:.serif))
                    }.frame(height:41)
                    Text("SWELL").tracking(1.8).font(.system(size:10,weight:.bold)).foregroundStyle(Ink.blue)
                }.padding(.leading,20).padding(.top,8)
            }
            HStack(spacing:12) {
                BearingDial(angle:row.bearing)
                metric("Swell from","\(compass(row.bearing))  \(number(row.bearing))°")
                Spacer()
                Image(systemName:"wind").font(.system(size:26,weight:.medium)).foregroundStyle(Ink.blue)
                metric("Wind from \(compass(row.windFrom))","\(number(row.wind)) km/h")
                Spacer().frame(width:10)
            }.padding(.horizontal,23).frame(height:68)
            rule.padding(.horizontal,18)
            Outlook(forecast:forecast,beach:place,unit:book.unit,prefs:book.prefs)
                .padding(.horizontal,15).id(place.id)
            Spacer(minLength:0)
            rule
            TimelineView(.periodic(from:.now,by:60)) { clock in
                let now = c.isPreview ? PrintSample.now.addingTimeInterval(issue == nil ? 0 : 10800) : clock.date
                let stale = issue != nil || now.timeIntervalSince(forecast.fetched) > 4200
                HStack {
                    Text(place.format(forecast.fetched,"MMM d · HH:mm z"))
                    Spacer()
                    Text(store.loading.contains(place.id) ? "Updating…" :
                            (issue.map { $0+" · " } ?? "") + (stale ? "Saved " : "Updated ") + forecast.age(now))
                        .foregroundStyle(stale ? Ink.rust : Ink.blue)
                }.font(.system(size:11,weight:.medium)).lineLimit(1).minimumScaleFactor(0.85)
                    .padding(.horizontal,18).frame(height:36)
            }
        } else {
            scene(nil)
            Spacer()
            Image(systemName:issue == nil ? "water.waves" : "wifi.slash").font(.system(size:32))
            Text(book.active?.name ?? "Swell Window").font(.system(size:24,weight:.bold,design:.serif)).padding(.vertical,12)
            Text(issue ?? (store.storageProblem ? "Saved beaches unavailable" : "Fetching forecast…")).font(.headline)
            if issue != nil || store.storageProblem {
                Text(store.storageProblem ? "Try reading your saved beaches again." : "No saved reading yet. Check your connection or try another coastal town.")
                    .multilineTextAlignment(.center).frame(width:295).padding(.vertical,12)
                action("Try again") { Task { await store.refresh() } }
            }
            Spacer()
        }
    }
    func metric(_ title:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:2) {
            Text(title).font(.system(size:12,weight:.medium)).foregroundStyle(Ink.blue)
            Text(value).font(.system(size:17,weight:.semibold,design:.serif))
        }
    }
    func action(_ label:String, _ run:@escaping () -> Void) -> some View {
        Button(action:run) {
            Text(label).font(.system(size:13,weight:.semibold)).padding(.horizontal,16).frame(height:32)
                .foregroundStyle(Ink.foam).background(Ink.blue,in:RoundedRectangle(cornerRadius:7))
        }
    }
    var beaches: some View {
        VStack(alignment:.leading,spacing:12) {
            if book.beaches.isEmpty {
                scene(nil).padding(.horizontal,-20)
            }
            HStack {
                Text(book.beaches.isEmpty ? "Find your beach" : "Saved beaches").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                Text("\(book.beaches.count) / 3").foregroundStyle(Ink.blue).monospacedDigit()
            }.padding(.top,6)
            ForEach(book.beaches) { place in
                HStack {
                    Button { store.select(place); page = .report } label: {
                        HStack {
                            Image(systemName:book.selected == place.id ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(Ink.rust)
                            VStack(alignment:.leading,spacing:2) {
                                Text(place.name).font(.headline)
                                Text(place.region).font(.caption)
                            }
                            Spacer()
                            if let f = book.forecasts[place.id] {
                                if store.issues[place.id] != nil || Date.now.timeIntervalSince(f.fetched) > 4200 && !c.isPreview { Image(systemName:"clock") }
                                Text(book.unit.value(f.current?.swell)+" "+book.unit.rawValue)
                            }
                        }.lineLimit(1).contentShape(Rectangle())
                    }
                    if pending == place.id {
                        Button("Remove") { store.remove(place); pending = nil }.foregroundStyle(Ink.rust)
                        icon("xmark","Cancel removal") { pending = nil }
                    } else {
                        icon("trash","Remove \(place.name)") { pending = place.id }
                    }
                }.frame(height:36)
            }
            if !book.beaches.isEmpty { rule }
            if book.beaches.count < 3 {
                Text("Search for a town near the break. Choose a result to save it and see the forecast in local time.")
                    .font(.system(size:13)).foregroundStyle(Ink.blue).fixedSize(horizontal:false,vertical:true)
                HStack {
                    TextField("",text:$store.query,prompt:Text("Coastal town").foregroundColor(Ink.blue.opacity(0.8)))
                        .textFieldStyle(.plain).padding(.horizontal,10).frame(height:32)
                        .background(Ink.foam,in:RoundedRectangle(cornerRadius:7)).environment(\.colorScheme,.light)
                        .onChange(of:store.query) { _,_ in store.matches = []; store.searchMessage = "" }
                        .onSubmit { Task { await store.search() } }
                    action(store.searching ? "Searching…" : "Search") { Task { await store.search() } }
                        .disabled(store.searching)
                }
                if !store.searchMessage.isEmpty { Text(store.searchMessage).foregroundStyle(Ink.rust) }
                if store.matches.isEmpty && store.query.isEmpty && book.beaches.isEmpty {
                    rule.padding(.top,8)
                    Label("Swell height and direction at the nearest sea grid point",systemImage:"water.waves")
                    Label("Local wind, three days of waves and session ratings",systemImage:"chart.xyaxis.line")
                    Label("No device location needed",systemImage:"location.slash")
                }
                ScrollView {
                    VStack(spacing:0) {
                        ForEach(store.matches) { place in
                            Button { store.select(place); page = .report } label: {
                                HStack {
                                    VStack(alignment:.leading,spacing:2) {
                                        Text(place.name).fontWeight(.semibold)
                                        Text(place.region).font(.caption)
                                    }.lineLimit(1)
                                    Spacer()
                                    Image(systemName:book.beaches.contains(place) ? "checkmark" : "plus.circle")
                                }.frame(height:45).contentShape(Rectangle())
                            }
                            rule
                        }
                    }
                }
            } else {
                Text("Remove a beach to make room for another.").foregroundStyle(Ink.blue)
            }
            Spacer(minLength:0)
        }.padding(.horizontal,20).padding(.bottom,16)
    }

    var settings: some View {
        VStack(alignment:.leading,spacing:15) {
            Text("Units & ratings").font(.system(size:24,weight:.bold,design:.serif))
            HStack {
                Text("Wave height").font(.headline)
                Spacer()
                ForEach(Length.allCases,id:\.self) { unit in
                    Button { store.change { $0.unit = unit } } label: {
                        Text(unit == .metres ? "Metres" : "Feet").fontWeight(.medium)
                            .frame(width:77,height:30).foregroundStyle(book.unit == unit ? Ink.foam : Ink.blue)
                            .background(book.unit == unit ? Ink.blue : Ink.sky,in:RoundedRectangle(cornerRadius:6))
                    }
                }
            }
            rule
            Text("Your ideal session").font(.system(size:18,weight:.bold,design:.serif))
            control("Minimum wave height",\.low,0...min(9.9,book.prefs.high-0.1),0.1)
            control("Maximum wave height",\.high,(book.prefs.low+0.1)...10,0.1)
            control("Minimum wave period",\.period,2...25,1,"s")
            control("Maximum wind",\.wind,0...80,1,"km/h")
            rule
            Text("AM  06–12     PM  12–18     ·     Beach local time").font(.system(size:13,weight:.semibold))
            Text("Each hour starts at one star. Waves in range earn two, a long enough period adds one, and light enough wind adds one. The score averages at least three hours.")
                .font(.system(size:13)).foregroundStyle(Ink.blue).fixedSize(horizontal:false,vertical:true)
            Button("Reset thresholds") { store.change { $0.prefs = Preferences() } }.foregroundStyle(Ink.rust).fontWeight(.semibold)
            Spacer(minLength:0)
        }.padding(20)
    }
    func control(_ title:String,_ key: WritableKeyPath<Preferences,Double>,_ range: ClosedRange<Double>,_ step:Double,_ suffix:String? = nil) -> some View {
        let n = book.prefs[keyPath:key]
        let label = suffix == nil ? book.unit.value(n) : number(n)
        return HStack {
            Text(title)
            Spacer()
            icon("minus.circle","Decrease "+title) { adjust(key,max(range.lowerBound,n-step)) }.disabled(n <= range.lowerBound+0.001)
            Text(label+" "+(suffix ?? book.unit.rawValue)).fontWeight(.semibold).monospacedDigit().frame(width:82)
            icon("plus.circle","Increase "+title) { adjust(key,min(range.upperBound,n+step)) }.disabled(n >= range.upperBound-0.001)
        }.font(.system(size:14))
    }
    func adjust(_ key:WritableKeyPath<Preferences,Double>,_ n:Double) {
        store.change { $0.prefs[keyPath:key] = (n*10).rounded()/10 }
    }
}
