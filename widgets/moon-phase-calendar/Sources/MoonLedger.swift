import DockMagicKit
import SwiftUI

private let redLight = Color(red:1, green:0.25, blue:0.22)
private let sample = Date(timeIntervalSince1970: 1797742800)

struct MoonLedger: DockWidget {
    let id = "moon-ledger"
    let name = "Moon Ledger"
    let symbol = "moon.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var popupSizing: PopupSizing {
        let size = CGSize(width:390,height:598)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewExamples: [String] { ["Six weeks"] }
    func tile(_ c: TileContext) -> some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let p = Lunar.phase(c.isPreview ? (c.previewExample == "Six weeks" ? sample.addingTimeInterval(-34*86400) : sample) : tick.date)
            let title = Lunar.name(p)
            let w = c.size.width, h = c.size.height
            let across = w >= 86 && w > 1.55*h
            let below = !across && h >= 60 && w >= 70
            let fontSize: CGFloat = below ? 11 : min(15,max(10,h*0.19))
            let labelWidth = ceil(4.25 * fontSize)
            let size = across ? floor(min(h-4,w-labelWidth-8)) : floor(min(w,h - (below ? 27 : 0))*0.94)
            let globe = TileMoon(phase:p).frame(width:size,height:size)
            let caption = Text(title.replacingOccurrences(of:" ",with:"\n"))
                .font(.system(size:fontSize,weight:.semibold))
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.82)
                .foregroundStyle(.white).shadow(color:.black,radius:1)
            Group {
                if across { HStack(spacing:4) {
                    globe
                    caption.frame(width:labelWidth)
                }.padding(.trailing,4) }
                else if below { VStack(spacing:1) { globe; caption } }
                else { globe }
            }.tileValue(title)
        }
    }
    func popup(_ c: PopupContext) -> some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            Ledger(now:c.isPreview ? (c.previewExample == "Six weeks" ? sample.addingTimeInterval(-34*86400) : sample) : tick.date)
        }
    }
}

struct Ledger: View {
    let now: Date
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var selection: Date?
    @State private var dragging = false
    @State private var scrub: Double?
    @State private var turn: Double?
    var cal: Calendar { Lunar.calendar }
    var date: Date { selection ?? now }
    var body: some View {
        let dates = Lunar.month(date,cal)
        let offset = (cal.component(.weekday,from:dates[0])+5)%7
        let day = cal.component(.day,from:date)
        let p = Lunar.phase(date)
        let light = Int((50-50*cos(2*Double.pi*p)).rounded())
        VStack(spacing:0) {
            HStack {
                Text("Moon Ledger").font(.system(size:19,weight:.semibold,design:.serif))
                Spacer()
                Button("Today") { selection = nil }
                    .padding(.horizontal,11).frame(height:25)
                    .background(.white.opacity(0.11),in:Capsule())
            }.frame(height:28)
            HStack(spacing:20) {
                PrintMoon(phase:turn ?? p,diameter:116)
                    .onChange(of:p) { old, new in
                        let origin = turn ?? old
                        let destination = new + (origin-new).rounded()
                        withAnimation(reduced || scrub != nil ? nil : .easeInOut(duration:0.28)) {
                            turn = destination
                        }
                    }
                VStack(alignment:.leading,spacing:7) {
                    Text(Lunar.label(date,"EEE, d MMM yyyy").uppercased())
                        .tracking(1.1).foregroundStyle(redLight)
                    Text(Lunar.name(p)).font(.system(size:22,weight:.medium,design:.serif))
                        .lineLimit(1).minimumScaleFactor(0.85)
                    Text("\(light)% illuminated").foregroundStyle(.secondary)
                }
                Spacer(minLength:0)
            }.frame(height:142)
            rule
            HStack(spacing:0) {
                event(0.5,"Next full moon")
                Rectangle().fill(.white.opacity(0.17)).frame(width:1,height:36)
                event(0,"Next new moon")
            }.frame(height:66)
            rule
            HStack {
                arrow(-1)
                Spacer()
                Text(Lunar.label(date,"MMMM yyyy")).font(.system(size:16,weight:.semibold))
                Spacer()
                arrow(1)
            }.frame(height:43)
            HStack(spacing:0) {
                ForEach(["M","T","W","T","F","S","S"].indices,id:\.self) { i in
                    Text(["M","T","W","T","F","S","S"][i]).frame(maxWidth:.infinity)
                }
            }.foregroundStyle(.secondary).frame(height:19)
            let rows = (dates.count + offset + 6)/7
            Grid(horizontalSpacing:0,verticalSpacing:0) {
                ForEach(0..<rows,id:\.self) { row in
                    GridRow {
                        ForEach(0..<7,id:\.self) { col in
                            let i = row*7+col-offset
                            if dates.indices.contains(i) {
                                cell(dates[i],i+1,i+1 == day,rows)
                            } else { Color.clear }
                        }
                    }
                }
            }.frame(height:246)
            HStack(spacing:10) {
                Text("1")
                Slider(value:Binding(get:{ scrub ?? Double(day) },set:{ value in
                    if dragging { scrub = value }
                    selection = Lunar.interpolate(dragging ? value : value.rounded(),dates)
                }),in:1...Double(dates.count),onEditingChanged:{ moving in
                    dragging = moving
                    if !moving, let value = scrub {
                        selection = Lunar.interpolate(value.rounded(),dates)
                        scrub = nil
                    }
                })
                    .accessibilityLabel("Day of month").accessibilityValue(String(day))
                    .tint(redLight)
                Text(String(dates.count))
            }.frame(height:38)
        }
        .padding(.horizontal,18)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Color(white:0.035))
        .font(.system(size:12,weight:.medium,design:.monospaced))
        .foregroundStyle(.white).buttonStyle(.plain).environment(\.colorScheme,.dark)
    }

    var rule: some View { Rectangle().fill(.white.opacity(0.19)).frame(height:1) }

    func cell(_ d: Date,_ number: Int,_ active: Bool,_ rows: Int) -> some View {
        let p = Lunar.phase(d)
        return Button { selection = d } label: {
            VStack(spacing:2) {
                PrintMoon(phase:p,diameter:rows == 6 ? 19 : 24)
                Text(String(number)).foregroundStyle(active ? redLight : .white)
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(active ? redLight.opacity(0.14) : .clear,in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(active ? redLight : .clear))
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Lunar.label(d,"MMMM d") + ", " + Lunar.name(p))
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    func arrow(_ direction: Int) -> some View {
        Button { selection = cal.date(byAdding:.month,value:direction,to:date) } label: {
            Image(systemName:direction < 0 ? "chevron.left" : "chevron.right")
                .frame(width:32,height:30).contentShape(Rectangle())
        }.accessibilityLabel(direction < 0 ? "Previous month" : "Next month")
    }

    func event(_ target: Double,_ title: String) -> some View {
        let next = Lunar.next(target,after:date)
        let days = Lunar.days(date,next,cal)
        let count = days == 0 ? "Today" : days == 1 ? "1 day" : "\(days) days"
        return Button { selection = next.addingTimeInterval(1) } label: {
            HStack(spacing:9) {
                PrintMoon(phase:target,diameter:23)
                VStack(alignment:.leading,spacing:4) {
                    Text(title).font(.system(size:12)).foregroundStyle(.secondary)
                    Text(Lunar.label(next,"MMM d") + " · " + count)
                }
            }.frame(maxWidth:.infinity,minHeight:46).contentShape(Rectangle())
        }
    }
}
