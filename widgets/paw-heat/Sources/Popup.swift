import SwiftUI
import DockMagicKit

struct StreetButton: ButtonStyle {
    var selected = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:13,weight:.bold,design:.rounded))
            .lineLimit(1)
            .padding(.horizontal,10)
            .frame(minHeight:30)
            .foregroundStyle(selected ? Color.harbor : .paper)
            .background {
                RoundedRectangle(cornerRadius:9)
                    .fill(selected ? Color.honey : .lagoon)
                    .shadow(color:.black.opacity(0.25),radius:0,y:2)
            }
            .contentShape(Rectangle())
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.56)
    }
}

struct PawHeatPopup: View {
    let c: PopupContext
    @ObservedObject var m: Walk
    @State private var editing: Bool
    init(c: PopupContext,m: Walk) {
        self.c = c
        self.m = m
        _editing = State(initialValue:c.isPreview && c.previewExample == "Edit town")
    }
    @State private var confirm = false
    private var choosing: Bool { editing || m.prefs.town == nil }
    private var available: Bool { !choosing && m.chosen != nil && m.current != nil }
    var body: some View {
        VStack(spacing:0) {
            header.frame(height:52).padding(.horizontal,16)
            m.scene(showCache:true)
                .frame(height:available ? 162 : 204)
                .clipped()
            VStack(spacing:0) {
                if !m.ready {
                    waiting
                } else if choosing {
                    townFinder
                } else if let hour = m.chosen, let report = m.forecast, available {
                    forecast(hour,report)
                } else {
                    waiting
                }
                Spacer(minLength:6)
                reminder
                footer.frame(height:30)
            }.padding(.horizontal,16)
        }
        .frame(width:c.size.width,height:c.size.height,alignment:.top)
        .background(Color.harbor)
        .font(.system(size:13,weight:.medium,design:.rounded))
        .monospacedDigit()
        .foregroundStyle(Color.paper)
        .buttonStyle(StreetButton())
        .task { await m.load(); m.clockChanged() }
        .onDisappear { m.selection = nil }
    }
    var header: some View {
        HStack(spacing:8) {
            Image(systemName:"pawprint.fill").foregroundStyle(Color.honey).font(.title3)
            Text("Paw Heat").font(.system(size:21,weight:.heavy,design:.rounded)).fixedSize()
            Spacer()
            if let place = m.prefs.town {
                if editing {
                    Button("Cancel") { editing = false; confirm = false }
                } else {
                    Button {
                        editing = true
                        m.selection = nil
                    } label: {
                        HStack(spacing:6) {
                            Image(systemName:"mappin")
                            Text(place.label).truncationMode(.tail)
                            Image(systemName:"chevron.down").font(.caption)
                        }
                    }.help("Change or remove \(place.label)")
                    Button { Task { await m.refresh() } } label: {
                        Image(systemName:"arrow.clockwise")
                    }.disabled(m.loading).accessibilityLabel("Refresh forecast")
                }
            } else {
                Text("Pavement heat estimate").foregroundStyle(Color.mist)
            }
        }
    }
    var footer: some View {
        HStack {
            Text("Open-Meteo · GeoNames")
            Spacer()
            if m.storageIssue && m.ready {
                Button("Save failed · Retry") { m.save() }.buttonStyle(.plain).foregroundStyle(Color.coral)
            } else if let t = m.prefs.updated, let f = m.forecast, !choosing {
                Text((m.loading ? "Updating" : (m.old ? (m.issue ?? "Old forecast") : "Updated")) + " · " + f.stamp(t) + " " + f.clock(t))
                    .foregroundStyle(m.old ? Color.coral : Color.mist)
            } else {
                Text("Town local time")
            }
        }.foregroundStyle(Color.mist).font(.system(size:11,weight:.semibold,design:.rounded))
    }
    var reminder: some View {
        HStack(spacing:12) {
            Image(systemName:"hand.raised.fill")
                .font(.system(size:29)).foregroundStyle(Color.honey)
            VStack(alignment:.leading,spacing:4) {
                Text("If you can’t hold the back of your hand on the pavement for seven seconds, it’s too hot for paws.")
                    .font(.system(size:14,weight:.bold,design:.rounded))
                Text("Estimate only. Pavement can stay hot after the air cools.")
                    .font(.system(size:13,weight:.medium,design:.rounded)).foregroundStyle(Color.mist)
            }.fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
        }.padding(12).background(Color.lagoon,in:RoundedRectangle(cornerRadius:14))
    }
    var waiting: some View {
        VStack(spacing:13) {
            if m.storageIssue && !m.ready {
                Text("Couldn’t read your settings").font(.title3.bold())
                Button("Try again") { Task { await m.load() } }
            } else if m.loading || !m.ready {
                Text("Getting the forecast").font(.title3.bold())
                Text("Looking up air temperature and sunshine for each hour.")
                    .foregroundStyle(Color.mist)
            } else {
                Text(m.issue ?? "Forecast unavailable").font(.title3.bold())
                Text("No estimate for this hour. Check your connection or weather access and try again.")
                    .multilineTextAlignment(.center).foregroundStyle(Color.mist)
                Button("Try again") { Task { await m.refresh() } }.buttonStyle(StreetButton(selected:true))
            }
            if m.ready { limits.padding(.top,8) }
        }.padding(.top,20)
    }
    var townFinder: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Choose your town").font(.system(size:21,weight:.heavy,design:.rounded))
                Spacer()
                if editing {
                    Button(confirm ? "Keep town" : "Remove town") { confirm.toggle() }
                }
            }
            if confirm {
                Text("Remove \(m.prefs.town?.label ?? "this town") and its saved forecast? Your heat settings will stay.")
                    .lineLimit(4)
                Button("Confirm removal") {
                    m.change(nil)
                    editing = false
                    confirm = false
                }.buttonStyle(StreetButton(selected:true))
            } else {
                HStack {
                    HStack {
                        Image(systemName:"magnifyingglass").foregroundStyle(Color.mist)
                        TextField("",text:Binding(get:{m.prefs.draft},set:m.type),prompt:Text("Town or town, country").foregroundColor(.mist))
                            .textFieldStyle(.plain)
                            .onSubmit { Task { await m.search() } }
                        if !m.prefs.draft.isEmpty {
                            Button { m.type("") } label: { Image(systemName:"xmark.circle.fill").frame(width:22,height:22) }
                                .buttonStyle(.plain).accessibilityLabel("Clear town search")
                        }
                    }.padding(.horizontal,12).frame(height:36).background(Color.lagoon,in:RoundedRectangle(cornerRadius:10))
                    Button(m.searching ? "Searching" : "Search") { Task { await m.search() } }
                        .buttonStyle(StreetButton(selected:true)).disabled(m.searching)
                }
                if m.matches.isEmpty {
                    Text(m.searchNote ?? "Find your town to see when the pavement may be hot today and tomorrow. You can adjust both heat thresholds for your dog.")
                        .foregroundStyle(m.searchNote == nil ? Color.mist : Color.honey)
                        .fixedSize(horizontal:false,vertical:true)
                    if !editing { limits }
                } else {
                    ScrollView {
                        VStack(spacing:6) {
                            ForEach(m.matches.indices,id:\.self) { i in
                                let town = m.matches[i]
                                Button {
                                    m.change(town)
                                    editing = false
                                } label: {
                                    HStack { Text(town.label); Spacer(); Image(systemName:"chevron.right") }
                                }.help(town.label)
                            }
                        }.padding(.bottom,3)
                    }.frame(maxHeight:125)
                }
            }
        }.padding(.top,16)
    }

    @ViewBuilder func forecast(_ hour: Hour,_ f: Forecast) -> some View {
        let hot = m.prefs.limits.careful(hour)
        let today = f.calendar.isDate(hour.date,inSameDayAs:m.now)
        let day = today ? m.today : m.tomorrow
        let repeated = day.filter { f.clock($0.date) == f.clock(hour.date) }.count > 1
        let zone = repeated ? " · " + (f.zone.abbreviation(for:hour.date) ?? "") : ""
        let partial = day.count < Int((f.calendar.dateInterval(of:.day,for:hour.date)?.duration ?? 86400)/3600)
        HStack {
            VStack(alignment:.leading,spacing:3) {
                Text((m.old ? "Saved · " : "") + f.clock(hour.date) + (hot ? "   Careful" : "   Hand test"))
                    .font(.system(size:21,weight:.heavy,design:.rounded))
                    .foregroundStyle(hot ? Color.coral : Color.paper)
                Text("Air \(hour.temperature)   ·   Sun \(hour.light)\(zone)").foregroundStyle(Color.mist)
            }
            Spacer()
            VStack(alignment:.trailing,spacing:4) {
                Text(hot ? "Pavement likely hot" : "Heat less likely")
                    .font(.system(size:15,weight:.bold,design:.rounded))
                if m.old { Text("Old forecast").foregroundStyle(Color.coral) }
                else if let next = m.next {
                    Button {
                        m.selection = next.date
                    } label: {
                        Text(m.coolerLabel() + "  →").foregroundStyle(Color.honey)
                    }.buttonStyle(.plain).help("First later hour with cooler air outside your Careful rule")
                } else { Text("No cooler hour found").foregroundStyle(Color.mist) }
            }
        }.frame(height:66)
        HStack(spacing:8) {
            dayButton("Today",m.today,today,hour,f)
            dayButton("Tomorrow",m.tomorrow,!today,hour,f)
            Spacer()
            Button("Now") { m.selection = nil }.disabled(m.selection == nil)
        }
        Strip(list:day,forecast:f,limits:m.prefs.limits,selection:$m.selection,chosen:hour)
            .padding(.top,14)
        HStack {
            Text(partial ? "Some hours missing · Drag to explore" : "Drag to explore · Taller bars mean more sun")
            Spacer()
            Text("!  Careful").foregroundStyle(Color.coral)
        }.font(.system(size:12,weight:.semibold,design:.rounded)).foregroundStyle(Color.mist)
            .padding(.top,5).padding(.bottom,12)
        limits
        Text("Cooler means lower air temperature than now, outside the Careful rule.")
            .font(.system(size:12,weight:.medium,design:.rounded))
            .foregroundStyle(Color.mist)
            .frame(maxWidth:.infinity,alignment:.leading)
            .padding(.top,10)
    }
    func dayButton(_ title: String,_ list: [Hour],_ selected: Bool,_ hour: Hour,_ f: Forecast) -> some View {
        Button(title + (list.first.map { " · " + f.stamp($0.date) } ?? " unavailable")) {
            m.selection = (list.first { f.clock($0.date) == f.clock(hour.date) } ?? list.first)?.date
        }.buttonStyle(StreetButton(selected:selected)).disabled(list.isEmpty)
    }
    var limits: some View {
        VStack(alignment:.leading,spacing:7) {
            Text("Mark Careful at or above both thresholds").font(.system(size:13,weight:.bold,design:.rounded))
            HStack(spacing:14) {
                stepper("Air",\.air,Limits.degrees,1,"°C")
                stepper("Sun",\.sun,Limits.watts,25," W/m²")
            }
        }
    }
    func stepper(_ title: String,_ key: WritableKeyPath<Limits,Int>,_ range: ClosedRange<Int>,_ by: Int,_ unit: String) -> some View {
        let n = m.prefs.limits[keyPath:key]
        func change(_ diff: Int) {
            m.prefs.limits[keyPath:key] = min(range.upperBound,max(range.lowerBound,n+diff))
            m.save()
        }
        return HStack(spacing:7) {
            Text(title).foregroundStyle(Color.mist)
            Spacer(minLength:1)
            Button { change(-by) } label: { Image(systemName:"minus") }
                .disabled(n <= range.lowerBound).accessibilityLabel("Lower \(title) threshold")
            Text("\(n)\(unit)").font(.system(size:14,weight:.bold,design:.rounded)).frame(minWidth:unit == "°C" ? 46 : 86)
            Button { change(by) } label: { Image(systemName:"plus") }
                .disabled(n >= range.upperBound).accessibilityLabel("Raise \(title) threshold")
        }.frame(maxWidth:.infinity)
    }
}
