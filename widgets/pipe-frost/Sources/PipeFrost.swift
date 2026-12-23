import SwiftUI
import DockMagicKit

struct PipeFrost:DockWidget {
    let id="pipe-frost",name="Pipe Frost",symbol="thermometer.snowflake"
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var tileWidth:TileWidth {.extraWide}
    var refreshInterval:TimeInterval? {3600}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Old forecast","Light frost","Deep frost"]}
    var popupSizing:PopupSizing {
        let s=CGSize(width:420,height:618)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View {
        FrostTile(c:c,m:c.isPreview ? Store.example(c.previewState,c.previewExample):Store.shared)
    }
    func popup(_ c:PopupContext)->some View {
        Panel(c:c,m:c.isPreview ? Store.example(c.previewState,c.previewExample):Store.shared)
    }
}
extension Store {
    var now:Date {preview ? data.fetched ?? Date():Date()}
    var week:[Night] {data.week(now)}
    var low:Night? {week.min{$0.low<$1.low}}
    var frost:Frost { Frost(depth:max(0,-(low?.low ?? 0)),limit:data.limit) }
    var warning:Bool {(low?.low ?? 100)<Double(data.limit)}
    var stale:Bool {low != nil && data.old(now)}
    var status:String {
        if !storage.isEmpty && !ready{return "Error"}
        if !ready || busy && low==nil{return "Loading"}
        if data.place==nil{return "Set place"}
        if low==nil{return data.failed ? "Retry":"Loading"}
        return stale ? "Old":warning ? "Warning":"Low"
    }

}
struct FrostTile:View {
    let c:TileContext
    @ObservedObject var m:Store
    var body:some View {
        let deadline = m.preview ? nil : m.data.nextChange(after: Date())
        return face
            .task(id: deadline) {
                guard let deadline else { return }
                // One wake for the shared forecast, even with the popup open.
                do {
                    try await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
                    try Task.checkCancellation()
                    m.objectWillChange.send()
                } catch { return }
            }
            .dmRefresh{await m.refresh()}
    }
    var face:some View {
        let h=c.size.height,w=c.size.width
        let full=c.tier == .full
        let side=c.edge != .bottom
        let narrow=w<66
        let tiny=w<43
        let low=m.low
        let value=low.map{degrees($0.low)} ?? (tiny ? (m.status=="Set place" ? "Set" : m.status=="Loading" ? "Wait":m.status):m.status)
        let tint=m.warning ? coral:Color.white
        let day=low.map{m.data.label($0.start,"EEE d")} ?? "Pipe Frost"
        return ZStack {
            Glass(frost:m.frost,context:.tile(c))
            Color.black.opacity(c.isPressed ? 0.48:0.08)
            HStack(spacing:side ? 1:4){
                Thermometer(low:low?.low).frame(width:h*(side ? 0.24:0.32),height:h*0.86)
                VStack(spacing:full && !side ? -h*0.025:0){
                    if full {
                        Text("Pipe Frost")
                            .font(.system(size:side ? 11:h*0.19,weight:.bold))
                            .foregroundStyle(m.warning ? coral:ice)
                    }
                    HStack(spacing:tiny ? 0:3){
                        if !full && !narrow && low != nil && (m.stale || m.warning) {
                            Text(m.stale ? "Old":"!").font(.system(size:11,weight:.heavy))
                        }
                        if tiny, low != nil {
                            Text(value).font(.system(size:11.5,weight:.bold)).fontWidth(.compressed)
                                .fixedSize().scaleEffect(x:value.count>5 ? 0.77:0.91,y:1)
                                .frame(width:w-9,height:11).foregroundStyle(tint)
                        }else{
                        Text(value).font(.system(size:low==nil ? min(14,max(10,h*0.23)):h*(full ? 0.39:0.54),weight:.bold,design:.rounded))
                            .fontWidth(narrow ? .compressed:.standard).foregroundStyle(tint)
                        }
                    }
                    if full && low != nil {
                        Text(side ? (m.stale ? "Old":m.warning ? "Warning":day):"\(day)  ·  \(m.status)")
                            .font(.system(size:side ? 10.5:max(10,h*0.165),weight:.semibold))
                    }else if narrow && low != nil && (m.stale || m.warning){
                        Text(m.stale ? "Old":"Alert").font(.system(size:10,weight:.semibold)).fontWidth(.compressed).frame(height:tiny ? 9:12)
                    }
                }.lineLimit(1).minimumScaleFactor(0.49).shadow(color:navy,radius:2).offset(y:full && !side ? -h*0.018:0)
                if full && !side {Spacer(minLength:0)}
            }.foregroundStyle(.white).padding(.horizontal,tiny ? 1:side ? 3:5)
        }
        .frame(width:w,height:h)
        .clipShape(RoundedRectangle(cornerRadius:9))
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(c.isPopupOpen ? coral:c.isHovered ? .white:.clear,lineWidth:2))
        .tileValue("\(value) \(m.status) \(day)")
    }
}
