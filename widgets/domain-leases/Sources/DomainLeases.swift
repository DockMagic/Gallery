import DockMagicKit
import SwiftUI
import AppKit

struct DomainLeases: DockWidget {
    let id = "domain-leases"
    let name = "Domain Leases"
    let symbol = "archivebox"
    var tileChrome:TileChrome { .fullBleed }
    var tileWidth:TileWidth { .extraWide }
    var handlesGlyphTier:Bool { true }
    var refreshInterval:TimeInterval? { 21600 }
    var popupSizing:PopupSizing {
        let size = CGSize(width:474,height:648)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Offline","Manual entry","Past expiry","Calendar","Long names"] }
    func model(_ preview:Bool, _ state:PreviewState?, _ example:String?) -> Drawer {
        guard preview else { return .shared }
        let drawer = Drawer(preview:state == .empty || state == .loading || state == .failed ? Ledger() : Ledger.sample(example),date:Ledger.sampleDay)
        drawer.opened = state != .failed && state != .loading
        drawer.readError = state == .failed
        return drawer
    }
    func tile(_ c:TileContext) -> some View {
        LeaseTile(c:c,drawer:model(c.isPreview,c.previewState,c.previewExample))
    }
    func popup(_ c:PopupContext) -> some View {
        Cabinet(c:c,drawer:model(c.isPreview,c.previewState,c.previewExample))
    }
}

struct LeaseTile:View {
    let c:TileContext
    @ObservedObject var drawer:Drawer
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var lifted = false
    func brief(_ n:Int?,state:String) -> String {
        guard let n else {
            if state == "Add domain" { return "Add" }
            if state == "Check entry" { return "Check" }
            return state == "Read error" ? "Error" : state
        }
        if n == 0 { return "Today" }
        return Term.remaining(n).replacingOccurrences(of:" left",with:"")
    }
    var body:some View {
        let w = c.size.width, h = c.size.height
        let today = drawer.today
        let lease = drawer.book.next(today,excluding:drawer.deleting)
        let n = lease.map { today.until($0.record.expires) } ?? 0
        let term = Term.level(n)
        let active = c.isHovered || c.isPopupOpen || lifted
        let tiny = w < 64
        let wide = w >= h*1.6 && w >= 80
        let tall = h >= 47
        let large = wide && w >= 208 && h >= 74
        let checking = drawer.filing || lease.map { drawer.checking.contains($0.id) } == true
        let state = drawer.readError ? "Read error" : !drawer.opened || drawer.filing ? "Loading" : !drawer.message.isEmpty ? "Check entry" : "Add domain"
        let name = lease?.name ?? (large ? "Your drawer" : w < 100 ? "Domains" : "Domain Leases")
        let age = lease?.record.checked.map { "Checked " + Day.age($0,today:today) } ?? "Entered by hand"
        let problem = lease?.issue
        let condition = checking ? "Checking" : problem == "Offline." ? "Offline" : problem != nil ? "Check failed" : ""
        let status = condition.isEmpty ? age : "\(condition) · \(age)"
        let value = lease == nil ? state : Term.remaining(n)
        let levels = drawer.book.sorted.filter { $0.id != drawer.deleting }.map { Term.level(today.until($0.record.expires)) }
        let color = lease == nil ? Color.enamel : term.tint
        let artWidth = wide ? h*0.91 : min(w*0.71,h*0.69)
        let showArt = wide || (h >= 46 && !tiny)
        let stale = lease != nil && (!condition.isEmpty || (lease?.record.checked.map { Day($0) < today } ?? false))
        let flag = stale && !tall
        let shortName = Domain.distinct(name,among:drawer.book.leases.map(\.name),length:w < 44 ? 3 : 5)
        let available = wide ? w-artWidth-h*0.17-2 : w-7
        let titleWidth = showArt ? available : available-(w < 44 ? 10 : 14)
        let short = !large && (available < 67 || (available < 86 && abs(n) > 99))
        let label = short ? brief(lease == nil ? nil : n,state:state) : value
        let font:CGFloat = large ? h*0.277 : wide && tall ? 18 : tall ? 14 : tiny ? (w < 44 ? 10.5 : 12) : 13
        let art = FileBox(levels:levels,raised:active && !c.isPressed,reduce:reduce)
        let words = VStack(alignment:wide ? .leading : .center,spacing:large ? 4 : 0) {
            if large {
                Text("DOMAIN LEASES").tracking(1.4).font(.system(size:11,weight:.bold)).foregroundStyle(Color.brownInk)
            }
            HStack(spacing:1) {
                if !showArt {
                    art.frame(width:w < 44 ? 10 : 14,height:w < 44 ? 10 : 14)
                }
                Inscription(text:tiny ? (lease == nil ? "Lease" : shortName) : name,room:titleWidth,
                            size:large ? min(19,h*0.18) : tall ? 12 : 10,domain:true)
                    .foregroundStyle(Color.ink)
            }
            Inscription(text:label,room:available,size:lease == nil ? min(15,font) : font)
                .foregroundStyle(lease == nil ? Color.enamel : term.printColor)
            if large, let lease {
                Inscription(text:stale ? status : "\(n < 0 ? "Expired" : "Expires") \(lease.record.expires.label)  ·  \(age)",room:available,size:11,caption:true)
                    .foregroundStyle(Color.brownInk)
            } else if tall && (wide || stale), let lease {
                Inscription(text:stale ? status : lease.record.expires.label,room:available,size:10,caption:true)
                    .foregroundStyle(Color.brownInk)
            }
        }.lineLimit(1).frame(maxWidth:.infinity,alignment:wide ? .leading : .center)
        ZStack {
            RoundedRectangle(cornerRadius:h*0.13).fill(color.gradient)
            RoundedRectangle(cornerRadius:h*0.095).fill(LinearGradient(colors:[.white,Color.vellum,Color(rgb:0xEAC891)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .padding(.leading,showArt ? 2 : 3).padding(.trailing,1).padding(.vertical,h < 32 ? 0.6 : 2)
            if wide {
                HStack(spacing:h*0.04) {
                    art.frame(width:artWidth,height:h*0.92).offset(y:-h*0.025)
                    words
                }.padding(.horizontal,h*0.065)
            } else {
                VStack(spacing:0) {
                    if showArt {
                        art.frame(width:min(artWidth,(h-(stale ? 43 : 32))*1.4),height:max(12,h-(stale ? 45 : 32))).offset(y:-1)
                    }
                    words
                }.padding(.horizontal,3)
            }
            RoundedRectangle(cornerRadius:h*0.13).strokeBorder(c.isPressed ? Color.ink : c.isPopupOpen ? Color.enamel : c.isHovered ? Color.brass : Color.clear,lineWidth:h < 40 ? 1 : 2)
            if flag && c.isHovered {
                VStack(spacing:0) {
                    Inscription(text:status,room:w-5,size:10,caption:true)
                    Inscription(text:label,room:w-5,size:font)
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Color.deep).foregroundStyle(Color.vellum)
            }
        }
        .frame(width:w,height:h)
        .help("\(name) · \(value)" + (lease == nil ? "" : " · \(status)"))
        .tileValue("\(name), \(value)" + (lease == nil ? "" : ", \(status)"))
        .onAppear { if !c.isPreview { drawer.rollDay() } }
        .onChange(of:c.dockVisible) { _,visible in if visible && !c.isPreview { drawer.rollDay() } }
        .task(id:"\(lease?.id.uuidString ?? "")\(n)\(checking)") {
            guard !reduce, !c.isPreview, lease != nil else { return }
            lifted = true
            try? await Task.sleep(for:.milliseconds(500))
            if !Task.isCancelled { lifted = false }
        }
    }
}


// Measure the actual typeface. Shorten names, but never discard digits or the unit.
struct Inscription: View {
    let text:String
    let room:CGFloat
    let size:CGFloat
    var domain = false
    var caption = false
    var body:some View {
        let base = NSFont.systemFont(ofSize:size,weight:caption ? .medium : domain ? .semibold : .heavy)
        let face = base.fontDescriptor.withDesign(domain ? .serif : caption ? .default : .rounded)
        let font = face.flatMap { NSFont(descriptor:$0,size:size) } ?? base
        let width = max(1,room)
        let line = fit(font,width)
        let natural = measure(line,font)
        let ratio = min(1,width/natural)
        Text(line).font(Font(font)).lineLimit(1).fixedSize()
            .scaleEffect(x:ratio,y:1).frame(width:min(width,natural),height:size*1.115)
            .accessibilityLabel(text)
    }
    func measure(_ value:String,_ font:NSFont)->CGFloat {
        ceil((value as NSString).size(withAttributes:[.font:font]).width)+1
    }
    func fit(_ font:NSFont,_ width:CGFloat)->String {
        guard domain, !text.contains("…"), measure(text,font) > width*1.11 else { return text }
        var count = min(text.count-1,Int(width/3))
        while count >= 2 {
            let end = min(3,count/2)
            let name = String(text.prefix(count-end))+"…"+String(text.suffix(end))
            if measure(name,font) <= width*1.15 || count == 2 { return name }
            count -= 1
        }
        return text
    }
}
