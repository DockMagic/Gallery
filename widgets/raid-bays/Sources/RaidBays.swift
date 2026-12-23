import SwiftUI
import DockMagicKit

let mintLED = Color(red: 0.41, green: 1, blue: 0.79)
let amber = Color(red: 1, green: 0.68, blue: 0.29)
let fault = Color(red: 1, green: 0.46, blue: 0.38)
func steel(_ v: Double) -> Color { Color(red:v*0.89, green:v*0.95, blue:v) }
func bevel(_ a: Double, _ b: Double) -> LinearGradient {
    LinearGradient(colors:[steel(a),steel(b)], startPoint:.top,endPoint:.bottom)
}
struct RaidBays: DockWidget {
    let id = "raid-bays"
    let name = "Raid Bays"
    let symbol = "externaldrive"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 540,height: 627)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Mirror lost","Odd count","Degraded","Mirror survives"] }
    func tile(_ c: TileContext) -> some View { RackTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}
let samples = [4000,8000,4000,12000,6000,8000].map { Drive(gb:$0) }
func example(_ state: PreviewState?, _ name: String?) -> Plan {
    if state == .empty || state == .loading || state == .failed { return Plan() }
    var p = Plan(drives:samples)
    if name != nil && name != "Degraded" { p.level = .pairs }
    if name == "Mirror lost" { p.drives[2].out = true; p.drives[3].out = true }
    if name == "Odd count" { p.drives.removeLast() }
    if name == "Degraded" || name == "Mirror survives" { p.drives[1].out = true }
    return p
}

struct Sled: View {
    var gb: Int
    var light = mintLED
    var body: some View {
        Canvas { ctx,size in
            let w = size.width, h = size.height
            func block(_ x: CGFloat,_ y: CGFloat,_ width: CGFloat,_ height: CGFloat,_ top: Color,_ bottom: Color) {
                let rect = CGRect(x:x*w,y:y*h,width:width*w,height:height*h)
                ctx.fill(Path(roundedRect:rect,cornerRadius:min(rect.width,rect.height)*0.2),with:.linearGradient(Gradient(colors:[top,bottom]),startPoint:CGPoint(x:0,y:rect.minY),endPoint:CGPoint(x:0,y:rect.maxY)))
            }
            block(0,0,1,1,steel(0.94),steel(0.2))
            block(0.04,0.03,0.92,0.92,steel(0.57),steel(0.29))
            block(0.12,0.075,0.76,0.52,.black,steel(0.17))
            let rows = max(1,Int(h/12))
            for r in 0..<rows {
                let y = 0.1+CGFloat(r)*0.46/CGFloat(rows)
                block(0.2,y,0.6,0.22/CGFloat(rows),steel(0.37),steel(0.18))
            }
            let bar = min(0.74,0.19+log2(1+Double(gb)/1000)*0.13)
            block(0.13,0.63,0.74,0.09,.black,steel(0.12))
            block(0.13,0.63,bar,0.09,light,.init(light.opacity(0.74)))
            block(0.09,0.76,0.82,0.2,.black,steel(0.13))
            block(0.14,0.76,0.72,0.14,light == mintLED ? steel(0.94) : light,light == mintLED ? steel(0.48) : light.opacity(0.62))
            if w > 20 {
                for x in [0.22,0.7] { block(x,0.805,0.08,0.04,steel(0.12),steel(0.35)) }
            }
        }
    }
}
struct Socket: View {
    var drive: Drive?
    var travel: CGFloat
    var light = mintLED
    var tile = false
    var entering = false
    @State private var seated = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius:3).fill(bevel(0.03,0.14))
                .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(steel(0.38)))
            if let d = drive {
                if d.out { Image(systemName:"xmark").foregroundStyle(fault).font(.system(size:min(16,travel*0.6),weight:.bold)).offset(y:tile ? -travel*0.94 : -travel*0.60) }
                Sled(gb:d.gb,light:light)
                    .scaleEffect(x:1,y:tile && (d.out || entering && !seated && !reduced) ? 0.66 : 1,anchor:.top)
                    .offset(y:d.out ? travel : entering && !seated && !reduced ? (travel > 40 ? 36 : travel) : 0)
                    .onAppear { withAnimation(reduced ? nil : .easeOut(duration:0.3)) { seated = true } }
                    .id(d.id)
                    .transition(.offset(y:travel))
            }
        }
        .animation(reduced ? nil : .easeInOut(duration:0.3),value:drive)
    }
}
struct BayBar: View {
    let drive: Drive?
    let light: Color
    let height: CGFloat
    let entering: Bool
    @State private var seated = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let down = drive?.out == true || (entering && !seated && !reduced)
        ZStack(alignment:.top) {
            Capsule().fill(steel(0.12)).overlay(Capsule().strokeBorder(steel(0.5),lineWidth:0.5))
            if drive != nil {
                Capsule().fill(light.gradient)
                    .frame(height:down ? height*0.55 : height)
                    .offset(y:down ? height*0.45 : 0)
            }
        }
        .frame(maxWidth:5).frame(height:height)
        .animation(reduced ? nil : .easeInOut(duration:0.3),value:down)
        .onAppear { seated = true }
    }
}

struct RackTile: View {
    let c: TileContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @ObservedObject var store = Store.shared
    var body: some View {
        let p = c.isPreview ? example(c.previewState,c.previewExample) : store.plan
        let lamps = c.isPreview || reduced ? p.lamps : store.lights
        let failed = c.isPreview ? c.previewState == .failed : store.error
        let waiting = c.isPreview ? c.previewState == .loading : !store.ready
        let valid = p.level.valid(p.n)
        let lost = valid && !p.survives(p.level)
        let status = failed ? "Error" : waiting ? "Loading" : p.n == 0 ? "Add drives" : !valid ? "Add drive" : lost ? "Data lost" : capacity(p.usable(p.level))
        let color = failed || lost ? fault : p.pulled > 0 || !valid ? amber : mintLED
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let middle = side && h >= 48 && h < 59
        let fullSide = side && h >= 59
        let bars = side && c.tier == .glyph
        let small = h < 48
        let tiny = h < 34
        let stacked = side
        let large = !side && h > 85
        let count = p.n == 0 ? 3 : p.n
        let width = middle ? w-48 : side ? w-(small ? 6 : 12) : w*(large ? 0.46 : 0.39)
        let height = bars ? max(7,h-18) : middle ? h-39 : side ? (small ? max(6,h-19) : min(h*0.46,h-36)) : h-12
        let pitch: CGFloat = middle ? 4 : side ? (tiny ? 7 : 9) : small ? 5 : 8
        let overflow = bars ? count > 6 : CGFloat(count)*pitch > width
        let allowance: CGFloat = overflow ? CGFloat(String(count).count+1)*6+1 : 0
        let shown = bars ? min(count,6) : min(count,max(1,Int((width-allowance)/pitch)))
        let more = count-shown
        let focus = p.drives.firstIndex { $0.id == store.changed }
        let first = p.level == .pairs && shown >= 2 ? (focus ?? p.n)/2*2 : focus ?? p.n
        let start = min(max(0,p.n-shown),first)
        let short = side && small
        let mini = failed ? "Error" : waiting ? "Wait" : p.n == 0 ? "Add" : !valid ? "Add" : lost ? "Lost" : status.replacingOccurrences(of:" ",with:"")
        let tolerance = p.level == .pairs ? "1 per pair" : "\(p.tolerance(p.level)) failure" + (p.tolerance(p.level) == 1 ? "" : "s")
        let label = failed || waiting || p.n == 0 ? "Raid Bays" : p.level.title
        let remaining = p.margin(p.level)
        let detail = !valid ? (p.n == 0 || failed || waiting ? "" : p.level == .pairs ? "Even, 4+" : "Min \(p.level.minimum) drives") : lost ? "\(p.pulled) out" : remaining.map { large ? p.simulation(p.level) : $0 } ?? tolerance
        let layout = stacked ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:large ? 18 : small ? 3 : 8))
        layout {
            HStack(spacing:2) {
                if middle {
                    Text(label).font(.system(size:10,weight:.bold)).foregroundStyle(steel(0.83))
                        .frame(width:34)
                }
                HStack(spacing:1) {
                ForEach(0..<shown,id:\.self) { i in
                    let index = start+i
                    let drive = p.drives.indices.contains(index) ? p.drives[index] : nil
                    let light = lamps.indices.contains(index) ? lamps[index].color : mintLED
                    let entering = !c.isPreview && drive != nil && drive?.id == store.added
                    if bars {
                        BayBar(drive:drive,light:light,height:height,entering:entering)
                            .id(drive?.id)
                    } else {
                        Socket(drive:drive,travel:height*0.34,light:light,tile:true,entering:entering)
                            .id(drive?.id)
                            .frame(maxWidth:max(5,height*0.68)).frame(height:height)
                    }
                }
                if more > 0 && p.n > 0 { Text("+\(more)").font(.system(size:10,weight:.medium)).frame(maxWidth:allowance) }
                            }.frame(width:width,height:height)
            }.padding(.top,side ? 5 : 0)
            VStack(alignment:stacked || large ? .center : .leading,spacing:large ? 3 : 0) {
                if fullSide {
                    HStack(spacing:3) {
                        Text(label).font(.system(size:10,weight:.bold)).foregroundStyle(steel(0.83))
                        Text(mini).font(.system(size:13,weight:.bold,design:.rounded)).foregroundStyle(color)
                    }
                } else {
                if !short && !middle { Text(label).font(.system(size:large ? 18 : small ? 10 : 11,weight:.bold)).foregroundStyle(steel(0.83)) }
                Text(short ? mini : status).font(.system(size:short ? (h > 31 ? 14 : 11) : valid ? (large ? 39 : tiny ? 12 : small ? 14 : middle ? 14 : stacked ? 16 : 20) : small ? 11 : 14,weight:.bold,design:.rounded)).foregroundStyle(color)
                }
                if !detail.isEmpty && !tiny && !short {
                    Text(detail).font(.system(size:large ? 18 : small || stacked ? 10 : 12,weight:.medium))
                        .foregroundStyle(lost ? fault : remaining == nil ? Color.white : amber)
                }
            }.frame(maxWidth:.infinity,alignment:stacked || large ? .center : .leading)
                .frame(height:side ? h-height-5-(small ? 1 : 3) : nil)
                .padding(.bottom,side ? (small ? 1 : 3) : 0)
        }
        .lineLimit(1).minimumScaleFactor(0.45).foregroundStyle(.white)
        .padding(.horizontal,side ? (small ? 3 : fullSide ? 4 : 6) : 6)
        .frame(width:w,height:h)
        .background(bevel(c.isPressed ? 0.12 : c.isHovered ? 0.34 : 0.23,0.075),in:RoundedRectangle(cornerRadius:9))
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(c.isPopupOpen ? mintLED : steel(c.isHovered ? 0.8 : 0.42)))
        .tileValue("\(label) \(status) \(detail)")
        .task { if !c.isPreview { await store.load() } }
    }
}
