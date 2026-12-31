import DockMagicKit
import SwiftUI

struct GridLocator: DockWidget {
    let id = "grid-locator"
    let name = "Grid Locator"
    let symbol = "antenna.radiowaves.left.and.right"
    var tileChrome: TileChrome { .fullBleed }
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width:680,height:580)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["World grid","Log","First contact","Calendar","Long call","Short contact"] }

    func tile(_ c: TileContext) -> some View {
        Face(c:c,model:sample(c.isPreview,c.previewState,c.previewExample))
    }
    func popup(_ c: PopupContext) -> some View {
        Desk(model:sample(c.isPreview,c.previewState,c.previewExample),example:c.previewExample ?? "")
    }
    private func sample(_ preview: Bool, _ state: PreviewState?, _ example: String?) -> Journal {
        guard preview else { return Journal.shared }
        var book = Book()
        if state == .loading { return Journal(preview:book,state:.loading) }
        if state == .failed { return Journal(preview:book,state:.failed) }
        if state != .empty {
            book.home = "IO91wm"
            if example != "First contact" {
                book.contacts = [
                    Contact(grid:"FN31pr",call:"W1QSL",band:"20 m",date:"2026-04-23"),
                    Contact(grid:"PM95uq",call:"JA1DX",band:"15 m",date:"2026-04-22"),
                    Contact(grid:"QF56od",call:"VK2CQ",band:"40 m",date:"2026-04-21"),
                    Contact(grid:"JF96fb",call:"ZS1HF",band:"10 m",date:"2026-04-18"),
                    Contact(grid:"FN20",call:"K3DX",band:"6 m",date:"2026-04-16")]
                if example == "Short contact" {
                    book.contacts[0].call = "GM1QSL"
                    book.contacts[0].grid = "IO85jw"
                } else if example == "Long call" {
                    book.contacts[0].call = "VK2/SPECIAL2026/P"
                    book.contacts[0].grid = "RE78aa00"
                }
            }
        }
        return Journal(preview:book)
    }
}

struct Face: View {
    let c: TileContext
    @ObservedObject var model: Journal
    @State private var entering = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var contact: Contact? { model.book.contacts.first }
    var route: Route? { contact?.path(from:model.book.station) }
    var status: String {
        if model.phase == .loading { return "Opening log" }
        if model.phase == .failed { return "Log unavailable" }
        return model.book.home.isEmpty ? "Set your grid" : "Log a contact"
    }
    var smallStatus: String {
        if model.phase == .loading { return "Loading" }
        if model.phase == .failed { return "Log error" }
        return model.book.home.isEmpty ? "Set grid" : "Log call"
    }
    func label(_ string:String,_ font:Font,_ color:Color = .ink) -> some View {
        Text(string).font(font).foregroundStyle(color).truncationMode(.middle).lineLimit(1)
    }
    @ViewBuilder func content(_ w: CGFloat,_ h: CGFloat) -> some View {
        let side = c.edge != .bottom
        let large = h>=94 && !side
        let full = c.tier == .full
        let origin = model.book.station
        if side && h >= 29 && h < 42, let contact, let route {
            VStack(spacing:0) {
                HStack(spacing:2) {
                    if let heading = route.heading {
                        Needle(angle:entering ? 0:heading).frame(width:12,height:12).background(Circle().fill(Color.ink))
                    } else {
                        Dial(home:nil,route:nil,diameter:12)
                    }
                    label(contact.call,display(10),.brick)
                }
                label(route.distance,display(13)).minimumScaleFactor(0.8)
            }.padding(.horizontal,2)
        } else if side && h < 42 {
            VStack(spacing:-1) {
                if let route {
                    label(String(route.distance.dropLast(3)),display(h<28 ? 11:13)).minimumScaleFactor(0.86)
                    HStack(spacing:2) {
                        if let heading = route.heading {
                            Needle(angle:entering ? 0:heading).frame(width:h*0.43,height:h*0.42)
                                .background(Circle().fill(Color.ink))
                        } else { Dial(home:nil,route:nil,diameter:h*0.42) }
                        label("km",display(10))
                    }
                } else {
                    Dial(home:nil,route:nil,diameter:h*0.45)
                    label(smallStatus,display(10)).minimumScaleFactor(0.88)
                }
            }.padding(.horizontal,1)
        } else if side {
            VStack(spacing:0) {
                HStack(spacing:3) {
                    Dial(home:origin,route:route,diameter:h*0.46,sweep:entering)
                    VStack(spacing:1) {
                        if let route, let contact {
                            label(contact.call,display(11),.brick).minimumScaleFactor(0.92)
                            if route.heading != nil { label(route.bearing,display(12)) }
                        } else { label("QSL",display(14),.brick) }
                    }
                }
                if let route { label(route.distance,display(full ? 17:14)).minimumScaleFactor(0.8) }
                else { label(full ? status:smallStatus,display(12)).minimumScaleFactor(0.85) }
            }.padding(.horizontal,4)
        } else {
            HStack(spacing:h*0.08) {
                Dial(home:origin,route:route,diameter:h*0.8,sweep:entering)
                VStack(alignment:.leading,spacing:0) {
                    if let route, let contact {
                        HStack(spacing:4) {
                            label(contact.call,display(max(10,h*0.17)),.brick)
                            Spacer(minLength:0)
                            if route.heading != nil { label(route.bearing,display(max(10,h*0.17))).fixedSize() }
                        }
                        label(route.distance,display(max(13,h*0.34))).minimumScaleFactor(0.8)
                        if large {
                            label(Days.label(contact.date),type(12))
                            if route.heading != nil {
                                label("Ring " + ContactArc(km:route.km).rangeLabel,type(10),.sea)
                            }
                        }
                    } else {
                        label(full ? "Grid Locator":"Radio",display(max(10,h*0.22)),.brick)
                        label(full ? status:smallStatus,display(max(11,h*0.21)))
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
                if large {
                    VStack(spacing:4) {
                        label("QSL",display(14),.brick).italic()
                        PrintScene().frame(height:h*0.31)
                        if let contact { label(contact.band,type(11)).truncationMode(.middle) }
                    }.frame(width:w*0.21)
                    .overlay(alignment:.topTrailing) { Pin(size:11).offset(y:-5) }
                }
            }.padding(.horizontal,h*0.11)
        }
    }
    var body: some View {
        let w=c.size.width,h=c.size.height
        let shape = RoundedRectangle(cornerRadius:min(9,h*0.15))
        ZStack {
            shape.fill(Color.sea)
            ZStack {
                Paper(stripe:max(1,h*0.055)).clipShape(shape)
                content(w,h)
            }.frame(width:w,height:h)
                .scaleEffect(entering ? 0.46:1,anchor:.leading)
                .offset(x:entering ? w*0.53:0)
            shape.strokeBorder(c.isPressed ? Color.brick:c.isPopupOpen ? .sea:c.isHovered ? .brass:.clear,lineWidth:h<40 ? 1:2.5)
        }.frame(width:w,height:h)
        .brightness(c.isPressed ? -0.1:c.isHovered ? 0.045:0)
        .tileValue(route.map { "\(contact?.call ?? "") · \($0.distance) · \($0.pointer) · \(Days.label(contact?.date ?? ""))" } ?? status)
        .onChange(of:contact) { _,new in if new != nil { travel() } }
    }
    func travel() {
        guard !reduce, !c.isPreview, !entering else { return }
        entering = true
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(25))
            withAnimation(.easeInOut(duration:0.6)) { entering = false }
        }
    }
}
