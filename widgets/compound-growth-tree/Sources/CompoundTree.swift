import SwiftUI
import DockMagicKit
import Combine

private let paper = Color(red:0.995,green:0.968,blue:0.888)
private let ink = Color(white:0.09)
private let gold = Color(red:0.84,green:0.59,blue:0.14)

struct CompoundTree: DockWidget {
    let id = "compound-tree"
    let name = "Compound Tree"
    let symbol = "tree.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Maximum"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:566,height:558)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { TreeTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Planner(c:c) }
}

struct Plan: Codable, Equatable {
    var start = 5000.0
    var monthly = 250.0
    var rate = 7.0
    var years = 25.0
    var valid: Bool {
        (0...100000).contains(start) && (0...5000).contains(monthly) &&
        (0...15).contains(rate) && (0...50).contains(years) && years.rounded() == years
    }
    func paid(_ year:Double) -> Double { start + monthly * 12 * year }
    func total(_ year:Double) -> Double {
        if rate == 0 { return paid(year) }
        let r = log1p(rate/100)
        return start * exp(r*year) + monthly * expm1(r*year)/expm1(r/12)
    }
    var end:Double { total(years) }
    var growth:Double { 0.45 * years/50 * min(1,end/1000) + 0.55 * log1p(end/1000)/log1p(570451) }
    static let zero = Plan(start:0,monthly:0,rate:0,years:0)
    static let high = Plan(start:100000,monthly:5000,rate:15,years:50)
}
struct Plans: Codable, Equatable {
    var main = Plan()
    var other = Plan(years:35)
    var encoded:String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func decode(_ s:String) -> Plans? {
        guard let p = try? JSONDecoder().decode(Self.self,from:Data(s.utf8)),p.main.valid,p.other.valid else { return nil }
        return p
    }
    static func sample(_ state:PreviewState, _ example:String?) -> Plans {
        if state == .empty { return Plans(main:.zero,other:.zero) }
        return example == "Maximum" ? Plans(main:.high,other:.zero) : Plans()
    }
}
@MainActor final class Grove: ObservableObject {
    static let shared = Grove()
    @Published var plans = Plans()
    @Published var ready = false
    @Published var failed = false
    private var busy = false
    private var pending:String?
    func load() async {
        guard !ready,!busy else {return}
        busy = true
        defer {busy = false}
        do {
            if let s = try await DM.storageGet("plans") {
                guard let p = Plans.decode(s) else {failed=true; return}
                plans = p
            }
            failed = false
            ready = true
        } catch { failed = true }
    }
    func save(_ p:Plans) {
        plans = p
        pending = p.encoded
        guard !busy else {return}
        busy = true
        Task {
            while let s = pending {
                pending = nil
                do { try await DM.storageSet("plans",s); failed = false }
                catch { failed = true }
            }
            busy = false
        }
    }
}
func cash(_ v:Double) -> String {
    "$" + Int(v.rounded()).formatted(.number.locale(Locale(identifier:"en_US")))
}
func shortCash(_ v:Double, tiny:Bool) -> String {
    for (scale,suffix) in [(1e9,"B"),(1e6,"M"),(1e3,"K")] where v >= scale-0.5*scale/1000 {
        let n = v/scale
        let digits = tiny || n >= 9.95 ? 0 : 1
        if digits == 1 && n.rounded() != n { return String(format:"$%.1f",n)+suffix }
        return "$"+String(Int(n.rounded()))+suffix
    }
    return cash(v)
}

struct Sapling: View, Animatable {
    var growth:Double
    var small = false
    var animatableData:Double {
        get {growth}
        set {growth = newValue}
    }
    var body:some View {
        Canvas { ctx,size in
            let g = min(1,max(0,growth))
            let unit = min(size.width/(small ? 218 : 220+68*g*g),size.height/200)
            ctx.translateBy(x:size.width/2,y:small ? size.height/2+unit*78 : size.height*0.95)
            ctx.scaleBy(x:unit,y:unit)
            let depth = small ? 3.5 + g*0.7 : 1.2 + 6.8*sqrt(g)
            func branch(_ base:CGPoint,_ angle:Double,_ length:Double,_ level:Int,_ seed:Int) {
                let n = Double(level)
                let f = min(1,max(0,depth-n))
                let a = angle + sin(Double(seed)*7)*0.11
                let l = length*f
                let tip = CGPoint(x:base.x+sin(a)*l,y:base.y-cos(a)*l)
                let bend = cos(Double(seed)*13)*l*0.16
                let mid = CGPoint(x:(base.x+tip.x)/2+bend*cos(a),y:(base.y+tip.y)/2+bend*sin(a))
                var line = Path()
                line.move(to:base)
                line.addQuadCurve(to:tip,control:mid)
                ctx.stroke(line,with:.color(ink),style:StrokeStyle(lineWidth:max(small ? 6:1, (small ? 14:9)*pow(0.68,n))*f,lineCap:.round))
                if depth>n+1 {
                    branch(tip,a*0.78-0.56,length*0.76,level+1,seed*2)
                    branch(tip,a*0.78+0.59,length*0.74,level+1,seed*2+1)
                }
                let leaf = f * min(1,max(0,n+2-depth))
                if leaf>0 {
                    var copy = ctx
                    copy.translateBy(x:tip.x,y:tip.y)
                    copy.rotate(by:.radians(a+sin(Double(seed))*0.55))
                    let h = leaf*(small ? 29 : 17-n*0.85)
                    var p = Path()
                    p.move(to:.zero)
                    p.addQuadCurve(to:CGPoint(x:0,y:-h),control:CGPoint(x:-h*0.55,y:-h*0.6))
                    p.addQuadCurve(to:.zero,control:CGPoint(x:h*0.55,y:-h*0.4))
                    copy.fill(p,with:.linearGradient(Gradient(colors:[Color(red:0.61,green:0.36,blue:0.03),gold,Color(red:1,green:0.84,blue:0.37)]),startPoint:.zero,endPoint:CGPoint(x:0,y:-h)))
                }
            }
            branch(.zero,-0.08,small ? 55:44+g*9,0,1)
            ctx.fill(Path(ellipseIn:CGRect(x:-32,y:-2,width:64,height:4)),with:.color(ink))
        }
    }
}
struct TreeTile:View {
    let c:TileContext
    @ObservedObject var model = Grove.shared
    var body:some View {
        let p = c.isPreview ? Plans.sample(c.previewState,c.previewExample).main : model.plans.main
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        let error = c.isPreview ? c.previewState == .failed : model.failed && !model.ready
        let w = c.size.width, h = c.size.height
        let side = w/h < 1.7
        let label = error ? "Retry" : loading ? "Plan" : shortCash(p.end,tiny:w<74)
        let shape = RoundedRectangle(cornerRadius:min(w,h)*0.21)
        ZStack {
            shape.fill(c.isPressed ? gold : c.isHovered ? Color(red:1,green:0.91,blue:0.68) : paper)
            shape.strokeBorder(c.isPopupOpen ? gold : ink.opacity(0.15),lineWidth:c.isPopupOpen ? 2:1)
            let amount = Text(label).font(.system(size:max(11,min(h*0.39,w*0.31)),weight:.bold,design:.default)).fontWidth(.condensed).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.76)
            if side && h>=30 {
                VStack(spacing:0) {
                    Sapling(growth:p.growth,small:true)
                    amount.frame(height:h*0.43)
                }.padding(4)
            } else if w>=55 {
                HStack(spacing:1) {
                    Sapling(growth:p.growth,small:true).frame(width:w*0.28)
                    amount.frame(maxWidth:.infinity)
                }.padding(4)
            } else {
                amount.padding(3)
            }
        }.frame(width:w-2,height:h-2).padding(1).tileValue(error ? "Retry" : loading ? "Loading plan" : cash(p.end))
        .task { if !c.isPreview {await model.load()} }
    }
}

struct GrowthPlot:View {
    let plan:Plan
    var body:some View {
        Canvas { ctx,size in
            let w = Double(size.width)-4, h = Double(size.height)-4
            let top = max(1,plan.end)
            for earned in [true,false] {
                var curve = Path()
                for i in 0...100 {
                    let t = Double(i)/100
                    let y = plan.years*t
                    let v = earned ? plan.total(y):plan.paid(y)
                    let point = CGPoint(x:2+w*t,y:2+h*(1-v/top))
                    if i==0 {curve.move(to:point)} else {curve.addLine(to:point)}
                }
                let color = earned ? gold:ink
                ctx.stroke(curve,with:.color(color),lineWidth:2)
                curve.addLine(to:CGPoint(x:w+2,y:h+2))
                curve.addLine(to:CGPoint(x:2,y:h+2))
                ctx.fill(curve,with:.color(color))
            }
        }
    }
}

struct Planner:View {
    let c:PopupContext
    @ObservedObject var model = Grove.shared
    @State private var other = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var plans:Plans { c.isPreview ? Plans.sample(c.previewState,c.previewExample):model.plans }
    var p:Plan { other ? plans.other:plans.main }
    func control(_ title:String,_ key:WritableKeyPath<Plan,Double>,_ limit:Double,_ step:Double,_ value:String) -> some View {
        VStack(spacing:4) {
            HStack {
                Text(title)
                Spacer()
                Text(value).bold().monospacedDigit()
            }
            Slider(value:Binding(get:{p[keyPath:key]},set:{ v in
                var pair = plans
                if other { pair.other[keyPath:key] = (v/step).rounded()*step } else { pair.main[keyPath:key] = (v/step).rounded()*step }
                if pair != plans { model.save(pair) }
            }),in:0...limit).accessibilityLabel(title)
        }.frame(maxWidth:.infinity)
    }
    func item(_ title:String,_ value:String,_ color:Color) -> some View {
        HStack(spacing:6) {
            Circle().fill(color).frame(width:9,height:9)
            Text(title)
            Spacer()
            Text(value).monospacedDigit().bold()
        }
    }
    func row(_ title:String,_ plan:Plan) -> some View {
        GridRow {
            Text(title).bold()
            Text("\(Int(plan.years))")
            Text(cash(plan.paid(plan.years)))
            Text(cash(plan.end-plan.paid(plan.years)))
            Text(cash(plan.end)).bold()
        }
    }
    var body:some View {
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        let error = c.isPreview ? c.previewState == .failed : model.failed
        VStack(spacing:13) {
            HStack {
                Text("Compound Tree").font(.system(size:25,weight:.semibold,design:.serif))
                Spacer()
                Picker("Edit plan",selection:$other) {
                    Text("Main plan").tag(false)
                    Text("Alternative").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width:218)
            }
            Divider()
            if loading || (error && c.isPreview) {
                Spacer()
                Sapling(growth:0.34).frame(height:160)
                Text(error ? "Couldn’t open your plans" : "Opening your plans").font(.headline)
                if error { Button("Try again") { Task {await model.load()} } }
                Spacer()
            } else {
                HStack(spacing:20) {
                    Sapling(growth:p.growth).animation(reduced ? nil:.easeOut(duration:0.38),value:p.growth)
                    VStack(alignment:.leading,spacing:5) {
                        Text("Estimated balance in US dollars").font(.system(size:13))
                        Text(cash(p.end)).font(.system(size:35,weight:.bold,design:.serif)).lineLimit(1).minimumScaleFactor(0.72)
                        item("Paid in",cash(p.paid(p.years)),ink)
                        item("Earned",cash(p.end-p.paid(p.years)),gold)
                        GrowthPlot(plan:p)
                        HStack {
                            Text("Today")
                            Spacer()
                            Text("Year \(Int(p.years))")
                        }.font(.system(size:12))
                    }.frame(width:270)
                }.frame(maxHeight:.infinity)
                Divider()
                HStack(spacing:30) {
                    control("Starting amount",\.start,100000,500,cash(p.start))
                    control("Monthly saving",\.monthly,5000,25,cash(p.monthly))
                }
                HStack(spacing:30) {
                    control("Yearly return",\.rate,15,0.25,String(format:"%.2f%%",p.rate))
                    control("Years",\.years,50,1,String(Int(p.years)))
                }
                Divider()
                Grid(alignment:.trailing,horizontalSpacing:12,verticalSpacing:5) {
                    GridRow {
                        Text("Plan").gridColumnAlignment(.leading).frame(maxWidth:.infinity,alignment:.leading)
                        Text("Years")
                        Text("Paid in")
                        Text("Earned")
                        Text("Final balance")
                    }.foregroundStyle(ink.opacity(0.72))
                    row("Main",plans.main)
                    row("Alternative",plans.other)
                }.font(.system(size:13)).monospacedDigit()
            }
            VStack(spacing:4) {
                if error && !loading && !c.isPreview {
                    Button("Changes unsaved · Retry") {model.save(plans)}
                } else {
                    Text("Effective annual return, compounded monthly. Savings added at month’s end.")
                }
                Text("Illustration only. Not financial advice.").bold()
            }.font(.system(size:12))
        }.font(.system(size:14)).foregroundStyle(ink).tint(ink)
        .padding(22).frame(width:c.size.width,height:c.size.height)
        .background(paper).environment(\.colorScheme,.light)
        .task {if !c.isPreview {await model.load()}}
    }
}
