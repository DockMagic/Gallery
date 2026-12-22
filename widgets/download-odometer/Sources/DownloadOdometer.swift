import DockMagicKit
import SwiftUI

let ivory = Color(red:1,green:0.93,blue:0.74)
let mint = Color(red:0.49,green:0.89,blue:0.78)
let brass = Color(red:1,green:0.71,blue:0.32)
let leather = Color(red:0.045,green:0.123,blue:0.128)
let chrome = LinearGradient(colors:[.white,.gray,.white,.black,.gray,.white],startPoint:.top,endPoint:.bottom)

struct DownloadOdometer: DockWidget {
    let id = "download-odometer"
    let name = "Download Odometer"
    let symbol = "gauge.with.dots.needle.50percent"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var refreshInterval: TimeInterval? { 21600 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:446,height:544)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { MeterTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}

func compact(_ value:Int, limit:Int) -> (Int,String) {
    var n = value
    let suffix = ["","K","M","B","T","Q"]
    var index = 0
    while (index > 0 || String(n).count > limit) && n >= 1000 && index < suffix.count-1 {
        index += 1
        n /= 1000
    }
    return (n,suffix[index])
}

struct Drum: View, Animatable {
    var phase: Double
    var font: CGFloat
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        GeometryReader { g in
            let whole = floor(phase)
            ForEach(0..<2,id:\.self) { i in
                let delta = whole + Double(i) - phase
                Text(String(((Int(whole)+i)%10+10)%10))
                    .font(.system(size:font,weight:.bold,design:.rounded)).monospacedDigit()
                    .foregroundStyle(ivory)
                    .scaleEffect(x:1,y:1-abs(delta)*0.43)
                    .opacity(1-abs(delta)*0.65)
                    .position(x:g.size.width/2,y:g.size.height*(0.5+delta))
            }
        }.clipped()
    }
}
struct Wheel: View {
    let quotient:Int
    let font:CGFloat
    let place:Int
    @State private var phase:Double
    init(quotient:Int,font:CGFloat,place:Int) {
        self.quotient = quotient
        self.font = font
        self.place = place
        _phase = State(initialValue:Double(quotient%10))
    }
    @Environment(\.accessibilityReduceMotion) var reduce
    static func travel(_ diff:Int) -> Int {
        abs(diff) < 10 ? diff : diff%10 + (diff > 0 ? 10 : -10)
    }
    var body: some View {
        Drum(phase:phase,font:font)
            .background(LinearGradient(colors:[.black,Color(white:0.21),Color(white:0.09),.black],startPoint:.top,endPoint:.bottom))
            .clipShape(RoundedRectangle(cornerRadius:2))
            .onChange(of:quotient) { old,new in
                let target = phase + Double(Self.travel(new-old))
                withAnimation(reduce ? nil : .easeInOut(duration:0.63).delay(Double(place)*0.038)) { phase = target }
            }
    }
}
struct Wheels: View {
    let value:Int
    var slots:Int = 7
    var suffix = ""
    var maxFont:CGFloat = 38
    var body: some View {
        GeometryReader { g in
            let count = max(slots,String(value).count)
            let width = g.size.width / CGFloat(count + suffix.count)
            let font = max(10,min(maxFont,width*1.22,g.size.height*0.79))
            HStack(spacing:0) {
                ForEach((0..<count).reversed(),id:\.self) { i in
                    Wheel(quotient:value/Int(pow(10.0,Double(i))),font:font,place:i)
                        .padding(.horizontal,width < 9 ? 0.2 : 0.65).frame(width:width)
                }
                if !suffix.isEmpty {
                    Text(suffix).font(.system(size:max(10,font*0.73),weight:.bold)).foregroundStyle(brass).frame(width:width)
                }
            }
        }.padding(2).background(.black,in:RoundedRectangle(cornerRadius:5))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(chrome,lineWidth:1.4))
            .accessibilityElement(children:.ignore).accessibilityLabel(String(value)+suffix)
    }
}
struct MeterTile: View {
    let c:TileContext
    @ObservedObject var model = Dashboard.shared
    var body: some View {
        let g = c.isPreview ? Garage.sample : model.garage
        let empty = c.isPreview ? c.previewState == .empty : model.ready && g.meters.isEmpty
        let failed = c.isPreview ? c.previewState == .failed : model.storageError || g.meters.contains { $0.error != nil }
        let loading = c.isPreview ? c.previewState == .loading : !model.ready || g.meters.contains { $0.report == nil && $0.error == nil }
        let data = c.isPreview ? !(empty || failed || loading) : g.meters.contains { $0.report != nil }
        let w = c.size.width, h = c.size.height
        let label = h >= 43 && w >= 54
        let inset:CGFloat = w < 40 && data ? 1 : w < 54 ? 3 : 5
        let limit = max(4,Int((w-2*inset-4)/(h >= 60 ? 14 : 10)))
        let (number,unit) = compact(g.total,limit:limit)
        let title = failed ? "Check data" : loading ? "Loading" : "Add package"
        let icon = failed ? "exclamationmark.triangle.fill" : loading ? "hourglass" : "shippingbox.fill"
        let radius = min(13,h*0.24)
        VStack(spacing:2) {
            if data {
                if label {
                    Text(failed ? "Saved" : loading ? "Updating" : w >= 144 ? "WEEKLY DOWNLOADS" : "Weekly")
                        .font(.system(size:w >= 170 ? 12 : 10,weight:.bold)).foregroundStyle(failed ? brass : mint)
                }
                Wheels(value:number,slots:unit.isEmpty ? min(limit,5) : 1,suffix:unit)
                    .frame(maxHeight:52)
                    .overlay(alignment:.topTrailing) {
                        if failed && !label { Circle().fill(brass).frame(width:5,height:5).offset(x:2,y:-2) }
                    }
            } else {
                let show = w >= 46 || label
                if label && w >= 70 {
                    Image(systemName:icon).font(.system(size:min(29,h*0.38))).foregroundStyle(brass)
                    Text(title).font(.system(size:w < 116 ? 10 : min(17,h*0.27),weight:.bold))
                } else if show {
                    HStack(spacing:4) {
                        if w >= 75 || (w >= 48 && (empty || loading)) { Image(systemName:icon).foregroundStyle(brass) }
                        Text(w >= 95 ? title : loading ? (w < 54 ? "Wait" : "Loading") : failed ? "Error" : "Add")
                    }.font(.system(size:w >= 95 ? 11 : 10,weight:.bold))
                } else {
                    Image(systemName:icon).font(.system(size:min(w,h)*0.49)).foregroundStyle(brass)
                }
            }
        }.foregroundStyle(ivory).frame(maxWidth:.infinity,maxHeight:.infinity).padding(inset)
            .background(LinearGradient(colors:[leather.opacity(0.94),Color(white:0.035)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:radius))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(chrome,lineWidth:2))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(c.isPopupOpen ? brass : c.isHovered ? mint : .clear,lineWidth:2))
            .scaleEffect(c.isPressed ? 0.91 : 1).brightness(c.isHovered ? 0.09 : 0)
            .tileValue(data ? "\(g.total) weekly downloads" : title)
            .dmRefresh { if !c.isPreview { await model.refresh() } }
    }
}
