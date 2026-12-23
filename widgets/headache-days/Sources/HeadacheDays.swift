import DockMagicKit
import SwiftUI

struct HeadacheDays: DockWidget {
    let id = "headache-days"
    let name = "Headache Days"
    let symbol = "cloud.rain.fill"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:440,height:606)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View {
        Face(c:c,book:c.isPreview ? LogBook(preview:true,state:c.previewState) : .shared)
    }
    func popup(_ c: PopupContext) -> some View {
        Chart(book:c.isPreview ? LogBook(preview:true,state:c.previewState) : .shared)
    }
}

let ink = Color(red:0.08,green:0.16,blue:0.29)
let sea = Color(red:0.03,green:0.39,blue:0.46)
let mist = Color(red:0.89,green:0.94,blue:0.97)
let sky = LinearGradient(colors:[Color(red:0.67,green:0.82,blue:0.91),mist],startPoint:.topLeading,endPoint:.bottomTrailing)

struct Cloud: View {
    let level: Int
    var gather = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var settled = false
    var body: some View {
        let color = level == 3 ? ink : level == 2 ? Color(red:0.24,green:0.4,blue:0.59) : Color(red:0.48,green:0.66,blue:0.78)
        let moving = gather && !reduce && !settled
        GeometryReader { g in
            let u = min(g.size.width/40,g.size.height/28)
            ZStack {
                Circle().fill(color.opacity(0.55)).frame(width:19*u).offset(x: -6*u,y: -4*u)
                Group {
                    Circle().frame(width:22*u).offset(x:4*u,y: -2*u)
                    Circle().frame(width:15*u).offset(x:(moving ? -18 : -12)*u,y:4*u)
                    Circle().frame(width:14*u).offset(x:(moving ? 18 : 13)*u,y:4.5*u)
                    Rectangle().frame(width:25*u,height:12*u).offset(y:5.5*u)
                }.foregroundStyle(level == 0 ? .white : color)
            }
            .frame(width:g.size.width,height:g.size.height)
            .scaleEffect(moving ? 0.62 : 1)
            .offset(y:moving ? -4*u : 0)
            .onAppear {
                if moving { withAnimation(.spring(response:0.42,dampingFraction:0.72)) { settled = true } }
            }
        }.aspectRatio(40/28.0,contentMode:.fit)
    }
}

struct Face: View {
    let c: TileContext
    @ObservedObject var book: LogBook
    var body: some View {
        let h = c.size.height
        let wide = c.edge == .bottom
        let full = c.tier == .full
        let ready = !book.loading && book.error == nil
        let level = book.journal[book.today] & 3
        let status = book.loading ? "Opening" : book.error != nil ? "Check log" : level > 0 ? "Today marked" : "Today unmarked"
        let count = ready ? String(book.journal.totals(ending:book.today).days) : "–"
        let value = Text(count).font(.system(size:h * (wide ? (full ? 0.48 : 0.52) : (full ? 0.39 : 0.46)),weight:.bold,design:.rounded))
        let cloud = Cloud(level:level).frame(width:h*0.46,height:h*0.33)
        let title = Text("Headache Days").font(.system(size:max(10,min(h*0.185,c.size.width/8)),weight:.bold,design:.rounded))
        Group {
            if wide && full {
                HStack(spacing:h*0.075) {
                    value
                    VStack(alignment:.leading,spacing:1) {
                        title
                        Text("Last 30 days")
                        Text(ready && level == 0 ? "○ Today" : status).bold().foregroundStyle(sea)
                    }.font(.system(size:max(10,h*0.155)))
                    cloud
                }
            } else if full {
                VStack(spacing:0) {
                    Text("Headache days").font(.system(size:h*0.16,weight:.bold)).fontWidth(.condensed)
                    HStack(spacing:4) { value; cloud }
                    Text("Last 30 days").font(.system(size:10))
                    Text(ready ? (level > 0 ? "✓ Today" : "○ Today") : status).font(.system(size:10,weight:.bold)).foregroundStyle(sea)
                }
            } else if wide {
                HStack(spacing:4) {
                    value
                    VStack(alignment:.leading,spacing:0) {
                        Text("Headaches").bold().fontWidth(.condensed)
                        Text(ready ? (level > 0 ? "✓ Today" : "○ Today") : status)
                    }.font(.system(size:max(10,h*0.21),design:.rounded))
                }
            } else {
                VStack(spacing:h < 29 ? -2 : 0) {
                    HStack(spacing:1) {
                        value
                        if ready { Image(systemName:level > 0 ? "checkmark.circle.fill" : "circle").font(.system(size:10)) }
                    }
                    Text(ready ? (h >= 45 ? "Headaches" : "days") : book.loading ? "Load" : "Error").font(.system(size:10,weight:.medium))
                }
            }
        }
        .foregroundStyle(ink).lineLimit(1)
        .frame(width:c.size.width,height:h)
        .background(sky)
        .overlay(c.isPressed ? ink.opacity(0.23) : c.isHovered ? Color.white.opacity(0.25) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius:h*0.22))
        .overlay(RoundedRectangle(cornerRadius:h*0.22).strokeBorder(c.isPopupOpen ? sea : .clear,lineWidth:2))
        .tileValue(ready ? "\(count) headache days in the last 30 days. \(status)" : status)
    }
}
