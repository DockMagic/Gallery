import DockMagicKit
import SwiftUI

private enum Page { case traffic, search, log, radius }
struct SkyTrafficPopup: View {
    let c: PopupContext
    @ObservedObject private var model = TrafficModel.shared
    @State private var page = Page.traffic
    @State private var over: String?
    @FocusState private var typing: Bool
    var body: some View {
        let f = c.isPreview ? Face(c.previewState,c.previewExample) : Face(model)
        let log = page == .log || c.previewExample == "Logbook"
        VStack(spacing:12) {
            header(f,log:log).frame(height:34)
            rule
            HStack(spacing:20) {
                VStack(spacing:8) {
                    scope(f)
                    detail(f)
                }.frame(width:308)
                VStack(alignment:.leading,spacing:10) {
                    if page == .radius || c.previewExample == "Radius" { customRadius(f) }
                    else if log { logbook(f) }
                    else if f.setup || page == .search { search(f) }
                    else { traffic(f) }
                }.frame(width:312,height:366,alignment:.topLeading)
            }.frame(height:366)
            rule
            status(f).frame(height:18)
        }
        .frame(width:640,height:468)
        .frame(width:c.size.width,height:c.size.height)
        .background(LinearGradient(colors:[Color(red:0.125,green:0.101,blue:0.071),.panel,.panel],
                                   startPoint:.topLeading,endPoint:.bottomTrailing))
        .font(.system(size:13,weight:.medium)).foregroundStyle(Color.paper)
        .buttonStyle(.plain).tint(Color.phosphor).environment(\.colorScheme,.dark)
        .onAppear { if !c.isPreview { model.popupOpen = true } }
        .onDisappear { if !c.isPreview { model.popupOpen = false } }
        .task { if !c.isPreview { await model.restore() } }
    }
    var rule: some View { Rectangle().fill(Color.phosphor.opacity(0.18)).frame(height:1) }
    func chip(_ icon:String,_ text:String,active:Bool = false) -> some View {
        HStack(spacing:6) {
            Image(systemName:icon)
            Text(text).lineLimit(1)
        }.font(.system(size:13,weight:.semibold))
            .padding(.horizontal,11).frame(height:32)
            .foregroundStyle(active ? Color.panel : .bright)
            .background(active ? Color.phosphor : .wash,in:RoundedRectangle(cornerRadius:9))
    }
    func header(_ f: Face, log: Bool) -> some View {
        HStack(spacing:9) {
            Image(systemName:"airplane").rotationEffect(.degrees(-35)).font(.system(size:20))
                .foregroundStyle(Color.phosphor)
            Text("Sky Traffic").font(.system(size:21,weight:.bold,design:.rounded)).fixedSize()
            Spacer(minLength:10)
            if let town = f.book.town {
                Button {
                    page = page == .search ? .traffic : .search
                } label: {
                    chip("mappin.and.ellipse",town.name,active:page == .search)
                }.help("Change town · \(town.name), \(town.region)")
            }
            Menu {
                ForEach([10,25,50,75,100,150],id:\.self) { r in
                    Button("\(r) km") { model.setRadius(Double(r)); if page == .radius { page = .traffic } }
                }
                Button("Custom radius…") { page = .radius }
            } label: { chip("scope","\(Int(f.book.radius)) km ⌄") }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Search radius")
            Button { page = log ? .traffic : .log } label: {
                chip(log ? "scope" : "book.closed",log ? "Radar" : "Logbook",active:log)
            }.fixedSize()
        }
    }

    func customRadius(_ f: Face) -> some View {
        let input = f.book.radiusDraft ?? String(Int(f.book.radius))
        let value = Journal.customRadius(input)
        func apply() {
            guard let value else { return }
            model.setRadius(value)
            page = .traffic
        }
        return VStack(alignment:.leading,spacing:16) {
            title("Search radius")
            Text("Enter a whole number from 1 to 150 km.").foregroundStyle(Color.subdued)
            HStack {
                TextField("Radius",text:Binding(get:{input},set:{ text in
                    model.book.radiusDraft = String(text.prefix(8))
                    model.save()
                })).textFieldStyle(.plain).onSubmit { apply() }
                    .font(.system(size:20,weight:.semibold)).monospacedDigit()
                Text("km").foregroundStyle(Color.bright)
            }.padding(12).background(Color.wash,in:RoundedRectangle(cornerRadius:8))
            HStack(spacing:16) {
                Button { apply() } label: { chip("checkmark","Apply radius",active:value != nil) }.disabled(value == nil)
                Button("Cancel") { model.book.radiusDraft = nil; model.save(); page = .traffic }
            }
        }.frame(maxHeight:.infinity)
    }

    func scope(_ f: Face) -> some View {
        ZStack {
            Dial()
            DMAnimation(c,fps:12) { t in
                Echoes(face:f,seconds:c.isPreview ? 0 : t)
            }
        }.frame(width:308,height:308)
        .contentShape(Circle())
        .onTapGesture { tap in
            guard let town = f.book.town else { return }
            let geometry = ScopeGeometry(CGSize(width:308,height:308),big:true)
            let stamp = f.old ? f.book.report?.time ?? f.now : f.now
            var best = 17.0, id: String?
            for p in f.planes {
                let xy = p.projected(from:town.point,now:stamp,radius:f.book.radius)
                let mark = geometry.location(xy,range:f.book.radius)
                let d = hypot(mark.x-tap.x,mark.y-tap.y)
                if d < best { best = d; id = p.id }
            }
            if let id { model.follow(id); page = .traffic }
        }
        .accessibilityLabel("North-up radar. Choose an aircraft in the list to follow it.")
    }
    func detail(_ f: Face) -> some View {
        HStack(spacing:10) {
            if let p = f.followed {
                direction(p)
                VStack(alignment:.leading,spacing:3) {
                    Text("Following \(p.label)").font(.system(size:14,weight:.bold))
                    let heading = p.track.map { "\(Int($0.rounded()) % 360)°" } ?? "Track unknown"
                    Text("\(heading)  ·  \(p.altitude)  ·  \(p.velocity)").font(.system(size:12))
                        .foregroundStyle(Color.subdued)
                }
                Spacer(minLength:0)
                Button { model.follow(p.id) } label: {
                    Image(systemName:"xmark.circle.fill").font(.system(size:18)).frame(width:26,height:30)
                }.accessibilityLabel("Stop following")
            } else {
                Image(systemName:f.setup ? "mappin.and.ellipse" : "scope").font(.system(size:20))
                VStack(alignment:.leading,spacing:3) {
                    Text(f.book.town?.name ?? "Radar center").font(.system(size:14,weight:.bold)).lineLimit(1)
                    Text(f.setup ? "Choose a town to start scanning" : "\(Int(f.book.radius)) km radius  ·  North up")
                        .font(.system(size:12)).foregroundStyle(Color.subdued)
                }
                Spacer(minLength:0)
            }
        }.foregroundStyle(Color.bright).padding(.horizontal,12)
            .frame(width:292,height:50).background(Color.wash,in:RoundedRectangle(cornerRadius:10))
    }

    func title(_ text: String) -> some View {
        Text(text).font(.system(size:18,weight:.bold,design:.rounded))
    }
    func search(_ f: Face) -> some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                title(f.setup ? "Where are you watching?" : "Change town")
                Spacer()
                if !f.setup { Button("Cancel") { page = .traffic }.foregroundStyle(Color.bright) }
            }
            Text("Find a town, then choose a match. Adjust the radius above.").font(.system(size:13))
                .fixedSize(horizontal:false,vertical:true).foregroundStyle(Color.subdued)
            HStack {
                TextField("Town or city",text:Binding(get:{model.book.query},set:model.edit))
                    .focused($typing).textFieldStyle(.plain).onSubmit { model.find() }
                    .padding(.horizontal,10).frame(height:34)
                    .background(.black.opacity(0.38),in:RoundedRectangle(cornerRadius:8))
                    .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(Color.phosphor.opacity(typing ? 0.8 : 0.3)))
                Button { model.find() } label: {
                    chip("magnifyingglass","Find",active:true)
                }.disabled(model.searching)
            }
            if model.searching { Text("Looking up towns…").foregroundStyle(Color.bright) }
            else if let note = model.searchNote { Text(note).foregroundStyle(Color.bright) }
            else if model.choices.isEmpty {
                VStack(alignment:.leading,spacing:13) {
                    hint("location.north.fill","Arrows show reported tracks. Dots have no track.")
                    hint("point.topleft.down.to.point.bottomright.curvepath","Click an arrow or a row to follow its trail.")
                    hint("book.closed","Aircraft countries are saved in your local logbook.")
                }.padding(16).background(Color.wash,in:RoundedRectangle(cornerRadius:12)).padding(.top,10)
            } else {
                ScrollView {
                    VStack(spacing:4) {
                        ForEach(model.choices) { town in
                            Button {
                                model.configure(town,model.book.radius)
                                page = .traffic
                            } label: {
                                HStack {
                                    VStack(alignment:.leading,spacing:2) {
                                        Text(town.name).bold()
                                        Text(town.region).font(.system(size:12)).foregroundStyle(Color.subdued)
                                    }
                                    Spacer()
                                    Image(systemName:"chevron.right").foregroundStyle(Color.phosphor)
                                }.padding(8).background(Color.wash,in:RoundedRectangle(cornerRadius:8))
                            }
                        }
                    }.padding(.trailing,6)
                }
            }
        }.frame(maxHeight:.infinity,alignment:model.choices.isEmpty ? .center : .top)
    }

    func hint(_ symbol:String,_ text:String) -> some View {
        HStack(spacing:12) {
            Image(systemName:symbol).frame(width:20).foregroundStyle(Color.phosphor)
            Text(text).fixedSize(horizontal:false,vertical:true).foregroundStyle(Color.paper)
        }
    }
    func message(_ symbol:String,_ heading:String,_ body:String) -> some View {
        VStack(spacing:12) {
            Image(systemName:symbol).font(.system(size:28)).foregroundStyle(Color.phosphor)
            title(heading)
            Text(body).foregroundStyle(Color.subdued).multilineTextAlignment(.center)
                .fixedSize(horizontal:false,vertical:true)
        }.padding(22).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(Color.wash,in:RoundedRectangle(cornerRadius:16))
    }
    func direction(_ p:Aircraft) -> some View {
        Image(systemName:p.track == nil ? "circle.fill" : "location.north.fill")
            .font(.system(size:p.track == nil ? 10 : 15))
            .rotationEffect(.degrees(p.track ?? 0)).foregroundStyle(Color.phosphor)
            .frame(width:23,height:24)
            .help(p.track.map { "Track \(Int($0.rounded()) % 360)°" } ?? "Unknown track")
    }
    @ViewBuilder func traffic(_ f: Face) -> some View {
        let planes = f.planes
        if planes.isEmpty {
            if f.loading {
                message("antenna.radiowaves.left.and.right","Scanning the sky","Waiting for the latest aircraft positions.")
            } else if let issue = f.issue {
                message("exclamationmark.triangle",issue,f.book.retryAfter > 0 ? "Anonymous requests share a daily allowance. Scanning is paused." : "Check your connection and try again.")
            } else {
                message("scope","No aircraft reported","No recent airborne positions within \(Int(f.book.radius)) km. Try a larger radius or check back later.")
            }
        } else {
            HStack {
                title("\(planes.count) aircraft")
                Spacer()
                HStack(spacing:0) {
                    ForEach([false,true],id:\.self) { high in
                        Button {
                            model.book.highest = high
                            model.save()
                        } label: {
                            Text(high ? "Highest" : "Closest").font(.system(size:12,weight:.semibold))
                                .frame(width:64,height:26)
                                .foregroundStyle(high == f.book.highest ? Color.panel : .bright)
                                .background(high == f.book.highest ? Color.phosphor : .clear,in:RoundedRectangle(cornerRadius:7))
                        }
                    }
                }.padding(2).background(Color.wash,in:RoundedRectangle(cornerRadius:9))
            }
            ScrollView {
                LazyVStack(spacing:4) {
                    ForEach(planes) { p in
                        let selected = f.book.following == p.id
                        Button { model.follow(p.id) } label: {
                            HStack(spacing:7) {
                                direction(p)
                                VStack(alignment:.leading,spacing:4) {
                                    Text(p.label).font(.system(size:14,weight:.bold,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.8)
                                    Text(p.country.isEmpty ? "Unknown" : p.country)
                                        .foregroundStyle(Color.subdued).font(.system(size:12)).lineLimit(1)
                                }.frame(maxWidth:.infinity,alignment:.leading)
                                Text(p.range).font(.system(size:12,weight:.semibold)).foregroundStyle(Color.bright)
                                VStack(alignment:.trailing,spacing:4) {
                                    Text(p.altitude).font(.system(size:13,weight:.semibold))
                                    Text(p.velocity).foregroundStyle(Color.subdued).font(.system(size:12))
                                }.frame(width:70,alignment:.trailing)
                            }.monospacedDigit().padding(.horizontal,9).frame(height:57)
                                .background(Color.phosphor.opacity(selected ? 0.18 : over == p.id ? 0.11 : 0.045),in:RoundedRectangle(cornerRadius:9))
                                .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(Color.phosphor.opacity(selected ? 0.85 : 0)))
                        }.onHover { inside in over = inside ? p.id : nil }
                            .help("\(selected ? "Stop following" : "Follow") \(p.label) · \(p.country) · \(p.altitude) · \(p.velocity)")
                    }
                }.padding(.trailing,6)
            }
            Text("Country indicates registration. Click to follow.").font(.system(size:12)).foregroundStyle(Color.subdued)
        }
    }
    @ViewBuilder func logbook(_ f:Face) -> some View {
        let entries = f.book.countries.keys.sorted()
        title("Logbook · \(entries.count) \(entries.count == 1 ? "country" : "countries")")
        if entries.isEmpty {
            message("book.closed","No sightings yet","Countries appear here when the radar picks up aircraft.")
        } else {
            HStack {
                Text("Registration")
                Spacer()
                Text("Last spotted")
            }.foregroundStyle(Color.subdued).padding(.trailing,10)
            ScrollView {
                LazyVStack(spacing:6) {
                    ForEach(entries,id:\.self) { country in
                        if let entry = f.book.countries[country] {
                            HStack {
                                Text(country).bold()
                                Spacer()
                                Text(localDate(entry.last)).foregroundStyle(Color.bright).fixedSize()
                            }.padding(11).background(Color.wash,in:RoundedRectangle(cornerRadius:8))
                                .help("First spotted \(localDate(entry.first))")
                        }
                    }
                }.padding(.trailing,6)
            }
        }
    }
    func status(_ f: Face) -> some View {
        TimelineView(.periodic(from:.now,by:30)) { time in
            HStack(spacing:7) {
                Image(systemName:f.issue != nil ? "exclamationmark.triangle.fill" : "antenna.radiowaves.left.and.right")
                    .foregroundStyle(Color.phosphor)
                Text(f.issue ?? (f.loading ? "Scanning" : f.setup ? "Waiting for a town" : "Airborne reports"))
                if let r = f.book.report {
                    Text((f.old ? "Saved · " : "") + age(time.date.timeIntervalSince1970-r.time)).foregroundStyle(Color.subdued)
                }
                Spacer()
                if f.book.retryAfter > time.date.timeIntervalSince1970 {
                    Text("Retry after \(localDate(f.book.retryAfter,clock:true))").foregroundStyle(Color.bright)
                } else if f.issue != nil {
                    Button("Try again") { Task { await model.refresh(open:true,manual:true) } }.foregroundStyle(Color.bright)
                } else {
                    Text(f.setup ? "Town search only · No device location" : "Motion estimated for up to 60 seconds")
                        .foregroundStyle(Color.subdued)
                }
            }.font(.system(size:12,weight:.medium))
        }
    }
}
