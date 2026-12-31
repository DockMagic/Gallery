import DockMagicKit
import SwiftUI

private let blue = Color(red:0.025,green:0.15,blue:0.34)
private let ice = Color(red:0.68,green:0.88,blue:1)
private let paints = [Color(red:0.31,green:0.93,blue:0.89),Color(red:1,green:0.77,blue:0.38),Color(red:0.72,green:0.65,blue:1)]
private func drafting(_ size:CGFloat) -> Font { .system(size:size, weight:.semibold, design:.monospaced) }

struct RateBlueprint: DockWidget {
    let id = "rate-blueprint"
    let name = "Rate Blueprint"
    let symbol = "house"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:720,height:580)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { Sheet(tile:c,popup:nil) }
    func popup(_ c: PopupContext) -> some View { Sheet(tile:nil,popup:c) }
}

private struct Paper:View {
    var body: some View {
        Canvas { ctx,s in
            for i in 0...Int(max(s.width,s.height)/12) {
                let x = CGFloat(i)*12
                var path = Path()
                path.move(to:.init(x:x,y:0))
                path.addLine(to:.init(x:x,y:s.height))
                path.move(to:.init(x:0,y:x))
                path.addLine(to:.init(x:s.width,y:x))
                ctx.stroke(path,with:.color(ice.opacity(i%5 == 0 ? 0.17:0.08)),lineWidth:0.6)
            }
        }.background(LinearGradient(colors:[Color(red:0.045,green:0.29,blue:0.56),blue],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}

private struct House:View, Animatable {
    var home:Double
    var tax:Double
    let populated:Bool
    init(result:Estimate?) {
        populated = result != nil
        home = result?.split[0] ?? 1
        tax = result?.split[1] ?? 0
    }
    var animatableData:AnimatablePair<Double,Double> {
        get { .init(home,tax) }
        set { home = newValue.first; tax = newValue.second }
    }
    var body:some View {
        Canvas { ctx,s in
            let u = min(s.width/200,s.height/158)
            ctx.translateBy(x:(s.width-200*u)/2,y:(s.height-158*u)/2)
            ctx.scaleBy(x:u,y:u)
            guard u > 0 else { return }
            let detail = u > 0.36
            let w:CGFloat = detail ? max(1.6,1.1/u) : min(12,1.4/u)
            func line(_ points:[CGPoint],_ weight:CGFloat, _ color:Color = .white) {
                var p = Path()
                p.addLines(points)
                ctx.stroke(p,with:.color(color),lineWidth:weight)
            }
            func box(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat,_ color:Color) {
                ctx.fill(Path(CGRect(x:x,y:y,width:a,height:b)),with:.color(color))
            }
            func pt(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x,y:y) }
            if detail {
                for y:CGFloat in [56,140] { line([pt(2,y),pt(198,y)],0.7,ice) }
                for x:CGFloat in [15,185] {
                    line([pt(x,38),pt(x,157)],0.7,ice)
                    line([pt(x-4,157),pt(x+4,149)],1,ice)
                }
                line([pt(6,153),pt(194,153)],0.8,ice)
                line([pt(142,30),pt(142,13),pt(158,13),pt(158,39)],2)
                line([pt(12,56),pt(100,11),pt(188,56)],1)
                for x in stride(from:40,through:160,by:20) {
                    line([pt(CGFloat(x),56),pt(CGFloat(x),12+CGFloat(abs(x-100))*0.51)],1,ice)
                }
            }
            line([pt(4,56),pt(100,6),pt(196,56)],w*1.4)
            let shares = [home,tax,max(0,1-home-tax)]
            let first = 170*shares[0]
            let rest = 170-first
            let taxHeight = rest > 0 ? min(84,84*170*shares[1]/rest) : 0
            let rooms = [CGRect(x:15,y:56,width:first,height:84),CGRect(x:15+first,y:56,width:rest,height:taxHeight),CGRect(x:15+first,y:56+taxHeight,width:rest,height:max(0,84-taxHeight))]
            let names = ["TAKE-HOME","TAX","COSTS"]
            let inside = rooms.enumerated().allSatisfy { i,r in
                r.width*u >= (i == 0 ? 77:46) && r.height*u >= 31
            }
            if detail && first > 4 && rest > 4 {
                line([pt(first+15,140),pt(first+15,157)],1,ice)
                line([pt(first+11,157),pt(first+19,149)],1.3,ice)
                if taxHeight > 4 && taxHeight < 80 {
                    line([pt(193,56),pt(193,140)],1,ice)
                    for y in [56,56+taxHeight,140] { line([pt(189,y+3),pt(197,y-3)],1,ice) }
                }
            }
            for (i,r) in rooms.enumerated() where r.width > 0 && r.height > 0 {
                let ink = populated ? paints[i] : ice
                ctx.fill(Path(r),with:.color(ink.opacity(u > 1 ? 0.23:0.76)))
                ctx.stroke(Path(r),with:.color(.white),lineWidth:w)
                if populated && u > 1 && inside {
                    ctx.draw(Text(names[i]).font(drafting(11/u)).foregroundColor(.white),at:pt(r.midX,r.midY-7/u))
                    ctx.draw(Text(amount(shares[i]*100)+"%").font(drafting(13/u)).foregroundColor(ink),at:pt(r.midX,r.midY+7/u))
                }
            }
            if populated && u > 1 && !inside {
                // Narrow rooms use aligned callouts on the drawing.
                for i in 0..<3 {
                    let y = CGFloat(72+i*26)
                    box(41,y-10,118,20,blue)
                    box(41,y-10,3,20,paints[i])
                    ctx.draw(Text(names[i]+" "+amount(shares[i]*100)+"%").font(drafting(11/u)).foregroundColor(.white),at:pt(101,y))
                }
            }
            line([pt(9,140),pt(191,140)],w*1.5)
        }
    }
}

private struct Sheet:View {
    let tile:TileContext?
    let popup:PopupContext?
    @Environment(\.accessibilityReduceMotion) var reduce
    var motion: Animation? { reduce ? nil : .easeOut(duration:0.16) }
    @ObservedObject var store = PlanStore.shared
    var preview:Bool { tile?.isPreview ?? popup?.isPreview ?? false }
    var state:PreviewState? { tile?.previewState ?? popup?.previewState }
    var plans:Plans { preview ? (state == .empty ? Plans():.example) : store.plans }
    var status:String? {
        if preview { return state == .failed ? "Retry" : state == .loading ? "Loading":nil }
        return store.failed ? "Retry":store.ready ? nil:"Loading"
    }
    var result:Estimate? { status == nil ? plans.estimate(plans.second):nil }
    var body:some View {
        Group {
            if let c = tile { face(c) }
            else { editor }
        }.foregroundStyle(.white)
    }
    func face(_ c:TileContext) -> some View {
        let h = c.size.height, w = c.size.width
        let stacked = w < h*1.8
        let wide = !stacked && w >= 196 && h >= 70
        let tiny = stacked && h < 48
        let value = result.map { short($0.day,w:stacked ? w-6:wide ? w*0.49:w-h*0.7-10) } ?? (tiny && status == "Loading" ? "Wait":status) ?? (tiny ? "Edit":plans.blank(plans.second) ? "Set up":"Edit")
        let size = result == nil ? min(14,h*0.32) : min(36,h*(tiny ? 0.45:stacked ? 0.29:0.43))
        let layout = stacked ? AnyLayout(VStackLayout(spacing:0)):AnyLayout(HStackLayout(spacing:2))
        return layout {
            House(result:result).animation(motion,value:result?.split).frame(width:wide ? w*0.46:stacked ? w*0.7:h*0.70,height:wide ? h*0.94:tiny ? h*0.42:stacked ? h*0.41:h*0.77)
            VStack(spacing:0) {
                if !tiny {
                    Text("Day rate").font(.system(size:max(10,min(15,h*0.18)),weight:.medium)).foregroundStyle(ice)
                }
                Text(value).font(.system(size:max(11,size),weight:.bold,design:.rounded)).minimumScaleFactor(0.55)
                if wide, let r = result {
                    Text(short(r.hour,w:w*0.19)+" / h · "+amount(r.days)+" days")
                        .font(.system(size:min(15,h*0.14),weight:.semibold)).foregroundStyle(paints[0]).minimumScaleFactor(0.8)
                }
            }.frame(maxWidth:.infinity)
        }
        .lineLimit(1).padding(.horizontal,tiny ? 2:4).frame(width:w,height:h)
        .background(Paper()).overlay(Color.white.opacity(c.isPressed ? 0.26:c.isHovered ? 0.12:0))
        .clipShape(RoundedRectangle(cornerRadius:h*0.14))
        .overlay(RoundedRectangle(cornerRadius:h*0.14).strokeBorder(c.isPopupOpen ? paints[0]:ice.opacity(0.55),lineWidth:c.isPopupOpen ? 2:0.8))
        .tileValue(result.map { amount($0.day)+" per day" } ?? value)
    }
    func short(_ n:Double,w:CGFloat)->String {
        let a = amount(n)
        if CGFloat(a.count)*6.6 <= w { return a }
        if n < 10000 { return String(format:"%.0f",n) }
        for (unit,suffix) in [(1e12,"T"),(1e9,"B"),(1e6,"M"),(1e3,"K")] where n >= unit && n < unit*1000 {
            return String(format:"%.0f",n/unit)+suffix
        }
        return String(format:"%.0e",n).replacingOccurrences(of:"+",with:"")
    }
    func change(_ edit: (inout Plans)->Void) {
        guard !preview else { return }
        var p = plans
        edit(&p)
        store.update(p)
    }
    func tab(_ b:Bool)->some View {
        let selected = plans.second == b
        return Button { change { $0.second = b } } label:{
            Text(b ? "Plan B":"Plan A").font(drafting(13))
                .frame(width:109,height:30)
                .foregroundStyle(selected ? blue:.white)
                .background(selected ? paints[0]:blue)
                .border(ice.opacity(0.6))
        }.buttonStyle(.plain)
    }
    func field(_ b:Bool,_ i:Int)->some View {
        let invalid = !plans[b,i].isEmpty && plans.value(b,i) == nil
        return TextField("",text:Binding(get:{plans[b,i]},set:{ s in
            change { $0[b,i] = String(s.prefix(128)) }
        }),prompt:Text("—").foregroundColor(ice.opacity(0.65)))
        .textFieldStyle(.plain).font(drafting(14)).multilineTextAlignment(.trailing)
        .padding(.horizontal,8).frame(width:109,height:30)
        .background(blue.opacity(0.85)).border(invalid ? paints[1]:ice.opacity(0.48))
        .accessibilityLabel((b ? "Plan B ":"Plan A ")+Plans.labels[i])
    }
    @GestureState private var costRange: [Bool:Double] = [:]
    func rail(_ b:Bool,_ field:Int)->some View {
        let top = plans.ceiling(b,field)
        let range = field == 1 ? max(top,costRange[b] ?? 0) : top
        let f = min(1,(plans.value(b,field) ?? 0)/range)
        let ink = paints[field == 1 ? 2:field == 2 ? 1:0]
        return ZStack(alignment:.leading) {
            Rectangle().fill(ice.opacity(0.5)).frame(height:2)
            Rectangle().fill(ink).frame(width:95*f,height:3)
            HStack(spacing:0) {
                ForEach(0..<11) { i in
                    Rectangle().fill(ice).frame(width:1,height:i%5 == 0 ? 11:6)
                    if i < 10 { Spacer(minLength:0) }
                }
            }
            Rectangle().fill(ink).frame(width:11,height:17).offset(x:95*f-5)
        }.frame(width:95,height:24).padding(.horizontal,7).contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:0).updating($costRange) { _,ranges,_ in
            if field == 1 && ranges[b] == nil { ranges[b] = top }
        }.onChanged { g in
            let s = plans.dragged(b,field,Double(g.location.x-7)/95.0,frozen:range)
            if plans[b,field] != s { change { $0[b,field] = s } }
        })
        .help(Plans.labels[field]+" up to "+amount(plans.ceiling(b,field)))
    }
    func yearStrip(_ r:Estimate)->some View {
        VStack(spacing:6) {
            GeometryReader { geo in
                HStack(spacing:0) {
                    ForEach(0..<3) { i in
                        Rectangle().fill(paints[i]).frame(width:geo.size.width*CGFloat(r.year[i]/260.0))
                    }
                }.animation(motion,value:r.year)
            }.frame(height:10)
            HStack {
                ForEach(0..<3) { i in
                    Text(["Billable ","Unbilled ","Off "][i]+amount(r.year[i])).foregroundStyle(paints[i])
                    if i < 2 { Spacer() }
                }
            }.font(drafting(11))
        }
    }
    func signed(_ n:Double)->String {
        (n > 0 ? "+" : n < 0 ? "−":"")+short(abs(n),w:49)
    }
    @ViewBuilder var verdict:some View {
        if let a = plans.estimate(false), let b = plans.estimate(true) {
            let d = b.difference(from:a)
            VStack(spacing:4) {
                Text("PLAN B COMPARED WITH A").font(drafting(11)).foregroundStyle(ice)
                Text(signed(d.day)+" / day  ·  "+signed(d.hour)+" / hour").font(drafting(14)).lineLimit(1).minimumScaleFactor(0.76)
                let count = abs(d.days) < 0.5 ? "<1" : amount(abs(d.days))
                Text(abs(d.days) < 0.0000001 ? "Same billable days" : count+(d.days < 0 ? " fewer":" more")+" billable days")
            }.frame(maxWidth:.infinity).padding(.vertical,8).background(blue.opacity(0.7)).border(ice.opacity(0.4))
        }
    }
    func summary(_ b:Bool)->some View {
        let r = plans.estimate(b)
        return VStack(alignment:.trailing,spacing:5) {
            Text(r.map { $0.days.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(0...2))) } ?? plans.issue(b)).font(drafting(12)).foregroundStyle(ice)
            Text(r.map { short($0.day,w:105) } ?? "—").font(drafting(21)).foregroundStyle(paints[0])
            Text(r.map { short($0.hour,w:105) } ?? "—").font(drafting(15))
        }.lineLimit(1).minimumScaleFactor(0.55).frame(width:109,alignment:.trailing).help(r.map { amount($0.day)+" per day · "+amount($0.hour)+" per hour" } ?? plans.issue(b))
    }
    var editor:some View {
        VStack(spacing:12) {
            HStack {
                Text("Rate Blueprint").font(.system(size:22,weight:.bold,design:.rounded))
                Spacer()
                Text("ANNUAL PLAN  /  "+(plans.second ? "B":"A")).font(drafting(12)).foregroundStyle(ice)
            }
            Rectangle().fill(ice).frame(height:1)
            if let status {
                Spacer()
                House(result:nil).frame(width:190,height:150)
                if status == "Retry" {
                    Text("Couldn’t read your plans. Saved data is untouched.")
                    Button("Try again") { store.load() }.buttonStyle(.plain).padding(8).border(ice)
                } else { Text("Opening your plans…") }
                Spacer()
            } else {
                HStack(spacing:18) {
                    VStack(spacing:6) {
                        HStack(spacing:8) {
                            Text("Show on Dock →").foregroundStyle(ice).frame(width:145,alignment:.leading)
                            tab(false)
                            tab(true)
                        }
                        ForEach(0..<7) { i in
                            HStack(spacing:8) {
                                Text(Plans.labels[i]).frame(width:145,alignment:.leading)
                                field(false,i)
                                field(true,i)
                            }
                            if i == 1 || i == 2 || i == 6 {
                                HStack(spacing:8) {
                                    Text("Drag to adjust →").foregroundStyle(ice).frame(width:145,alignment:.leading)
                                    rail(false,i)
                                    rail(true,i)
                                }
                            }
                        }
                        Rectangle().fill(ice.opacity(0.7)).frame(height:1)
                        HStack(spacing:8) {
                            VStack(alignment:.leading,spacing:5) {
                                Text("Billable days / yr").font(.system(size:12))
                                Text("Day rate").font(.system(size:20,weight:.bold)).foregroundStyle(paints[0])
                                Text("Hourly rate").font(.system(size:15))
                            }.frame(width:145,alignment:.leading)
                            summary(false)
                            summary(true)
                        }
                    }.frame(width:379)
                    VStack(spacing:10) {
                        House(result:result).animation(motion,value:result?.split).frame(height:204)
                        if let r = result {
                            HStack {
                                Text("Tax + contributions")
                                Spacer()
                                Text(short(r.tax,w:96)).font(drafting(13))
                            }
                            yearStrip(r)
                            Rectangle().fill(ice).frame(height:1)
                            HStack {
                                Text("Revenue / yr")
                                Spacer()
                                Text(short(r.total,w:96)).font(drafting(14)).lineLimit(1).minimumScaleFactor(0.75)
                            }
                            verdict
                        } else {
                            Text(plans.second ? "Build Plan B":"Build Plan A").font(drafting(17))
                            Text("Use one currency for all amounts. Enter zero for any costs, taxes or days off that don’t apply.").foregroundStyle(ice).multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                        }
                        Spacer(minLength:2)
                        if plans.blank(true) && !plans.blank(false) {
                            Button("Copy Plan A to B") { change { p in for i in 0..<7 { p[true,i] = p[false,i] } } }
                                .buttonStyle(.plain).padding(7).border(ice)
                        } else {
                            Text("52 weeks  ×  5 days").font(drafting(12)).foregroundStyle(ice)
                        }
                    }.padding(12).frame(maxWidth:.infinity).background(blue.opacity(0.45)).border(ice.opacity(0.6))
                }
            }
            HStack {
                Text("Calculation only, not tax advice.")
                Spacer()
                if store.unsaved && !preview {
                    Button("Unsaved · Retry") { store.update(plans) }.buttonStyle(.plain).foregroundStyle(paints[1])
                } else { Text("Inputs up to 2 decimals  ·  Rates rounded to whole units") }
            }.foregroundStyle(ice).font(.system(size:12))
        }.font(.system(size:13,weight:.medium)).padding(18).frame(width:720,height:580).background(Paper())
    }
}
