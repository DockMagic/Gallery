import DockMagicKit
import SwiftUI

let caseColor = Color(red:0.07,green:0.23,blue:0.23)
let ink = Color(red:0.10,green:0.16,blue:0.16)
let paperTint = Color(red:1,green:0.964,blue:0.86)
let stamp = Color(red:0.72,green:0.19,blue:0.09)
let mint = Color(red:0.55,green:0.85,blue:0.75)

struct CosmosWire: DockWidget {
    let id = "cosmos-wire"
    let name = "Cosmos Wire"
    let symbol = "printer.fill"
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 1800 }
    var previewStates: [PreviewState] { [.empty,.failed,.loading] }
    var previewExamples: [String] { ["Sources","All read"] }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width:420,height:510),min:CGSize(width:360,height:340),max:CGSize(width:550,height:660))
    }
    func tile(_ c: TileContext) -> some View { CosmosWireTile(c:c) }
    func popup(_ c: PopupContext) -> some View { CosmosWirePopup(c:c) }
}

extension Roll {
    static func sample(_ state: PreviewState, _ example: String?) -> Roll {
        var r = Roll()
        if state == .empty || state == .loading { return r }
        let titles = ["Lunar lander sends back its first panorama of the south pole",
                      "A new eye on the far side of the Sun",
                      "Two small satellites set sail on a beam of sunlight",
                      "Inside the search for water beneath the Martian surface",
                      "Night launch lights up the Atlantic coast",
                      "A closer look at the rings of a distant planet"]
        let sites = ["Orbit Journal","Launch Desk","Sky Bulletin"]
        for (i,t) in titles.enumerated() {
            r.stories.append(Story(id:i,title:t,source:sites[i%3],link:"",date:Date().addingTimeInterval(-Double([7,25,62,150,398,755][i]*60))))
        }
        r.read = [3,4,5]
        r.checked = Date().addingTimeInterval(state == .failed ? -5400 : -240)
        if example == "All read" { r.markAll() }
        if example == "Sources" { r.muted.insert(sites[1]) }
        return r
    }
}

struct CosmosWireTile: View {
    let c: TileContext
    @ObservedObject var model = Wire.shared
    var body: some View {
        let r = c.isPreview ? Roll.sample(c.previewState,c.previewExample) : model.roll
        let bad = c.isPreview ? c.previewState == .failed : model.failed
        let label = bad && r.checked == nil ? "!" : r.checked == nil && !(c.isPreview && c.previewState == .empty) ? "…" : String(r.unread)
        let s = min(c.size.width,c.size.height) * 0.94
        let small = c.tier == .glyph
        ZStack {
            Canvas { g,_ in
                g.scaleBy(x:s/100,y:s/100)
                func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat,_ color:Color) {
                    g.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:radius),with:.color(color))
                }
                box(2,43,96,17,7,ink)
                box(11,39,78,25,6,caseColor)
                box(small ? 9 : 16,2,small ? 82 : 68,60,5,paperTint)
                if !small {
                    for y in stride(from:CGFloat(9),to:53,by:10) {
                        for x in [20,75] { box(CGFloat(x),y,5,5,2.5,caseColor.opacity(0.45)) }
                    }
                }
                box(4,58,92,40,10,ink)
                box(4,55,92,37,9,Color(red:0.24,green:0.60,blue:0.53))
                box(6,55,88,12,6,mint)
                box(20,53,60,6,3,ink)
                box(12,66,76,22,5,caseColor)
                if small {
                    box(22,72,56,9,4,paperTint)
                } else {
                    for i in 0..<7 { box(17+CGFloat(i)*9.8,69,6.8,6.8,3.4,i == 6 ? .orange : paperTint) }
                    box(29,79,42,5,2,paperTint)
                }
                if bad { box(78,56,14,14,7,.orange) }
            }
            Text(label).font(.system(size:s*(small ? 0.49 : 0.45),weight:.black,design:.monospaced))
                .foregroundStyle(r.unread == 0 && !bad ? ink : stamp)
                .minimumScaleFactor(0.68).frame(width:s*(small ? 0.8 : 0.51)).offset(y:-s*0.226)
        }
        .frame(width:s,height:s)
        .tileValue("\(r.unread) unread stories" + (bad ? ", update failed" : ""))
        .dmRefresh { if !c.isPreview { await model.load() } }
    }
}
