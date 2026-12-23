import DockMagicKit
import SwiftUI

struct TriggerHunt: DockWidget {
    let id = "trigger-hunt"
    let name = "Trigger Hunt"
    let symbol = "fork.knife"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 516, height: 610)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Waiting","Long food","Time","Hour","Gathering","Window","No matches","Log","Meal","Symptom"] }
    func tile(_ c: TileContext) -> some View {
        HuntTile(c:c,file:CaseFile.forView(c.isPreview,c.previewState,c.previewExample))
    }
    func popup(_ c: PopupContext) -> some View {
        HuntPopup(c:c,file:CaseFile.forView(c.isPreview,c.previewState,c.previewExample))
    }
}

struct Face {
    let stats: Findings
    let state: FileState
    var live: Bool { state == .ready && stats.days > 0 }
    var title: String {
        switch state {
        case .loading: return "Opening"
        case .failed: return "Check log"
        case .unsaved,.full: return "Save failed"
        case .ready:
            if let top = stats.leader { return top.name }
            if !stats.results.isEmpty { return "No links" }
            return stats.closest?.name ?? "Log a meal"
        }
    }
    var small: String {
        switch state {
        case .loading: return "Wait"
        case .failed,.unsaved,.full: return "Retry"
        case .ready: return stats.days == 0 || stats.meals + stats.waiting == 0 ? "Meals" : title
        }
    }
    var detail: String {
        if !live { return "Trigger Hunt" }
        if let top = stats.leader { return top.percent + " after" }
        if !stats.results.isEmpty { return "\(stats.results.count) " + (stats.results.count == 1 ? "food":"foods") }
        if let food = stats.closest, food.waiting > 0 {
            return food.waiting > 999 ? "Waiting" : "\(food.waiting) waiting"
        }
        return "\(stats.needed) more " + (stats.needed == 1 ? "meal":"meals")
    }
    var progressText: String {
        if let food = stats.closest, food.waiting > 0 { return "Waiting" }
        return "\(stats.needed) more"
    }
    var amount: Double? {
        guard live else { return nil }
        if let top = stats.leader { return top.rate }
        return stats.results.isEmpty ? Double(stats.closest?.meals ?? 0)/5 : 0
    }
}

struct HuntTile: View {
    let c: TileContext
    @ObservedObject var file: CaseFile
    var face: Face { Face(stats:file.stats,state:file.state) }
    var body: some View {
        let w = c.size.width, h = c.size.height
        let wide = c.edge == .bottom
        let tiny = c.tier == .glyph
        let full = c.tier == .full
        let r = min(10,h*0.17)
        let progress = face.live && file.stats.results.isEmpty && file.stats.closest != nil
        let linked = file.stats.leader != nil && face.live
        let picture = Evidence(amount:face.amount,linked:linked,surface:.tile(c))
            .id("\(face.title)-\(face.amount ?? -1)-\(c.isHovered)")
        ZStack {
            Cork(radius:r,frame:full ? 2.5:1.5)
            if wide {
                HStack(spacing:1) {
                    picture.frame(width:w*(tiny ? 0.35:0.40))
                    VStack(spacing:0) {
                        if full && face.live {
                            ViewThatFits(in:.horizontal) {
                                if let top = file.stats.leader, w > 260 {
                                    Text("\(top.matches) of \(top.meals) meals · \(top.percent)").fixedSize()
                                }
                                Text(face.detail)
                            }.font(.system(size:min(15,max(10,h*0.18)),weight:.bold,design:.rounded)).foregroundColor(.rust)
                        }
                        BoardName(name:(!full && !face.live) ? face.small:face.title,
                                  size:face.live ? min(30,max(11,h*0.33)) : min(15,max(10,h*0.26)))
                        if !tiny && !full, let top = file.stats.leader, face.live {
                            AfterRate(top:top)
                        } else if !tiny && face.live {
                            Text(progress && !full ? face.progressText : file.stats.daysLabel + (full && file.stats.days < 100 ? " logged" : ""))
                                .font(.system(size:max(10,min(15,h*0.19)),weight:.bold)).foregroundColor(.sea)
                                .minimumScaleFactor(0.91)
                        } else if full {
                            Text(face.detail).font(.system(size:11,weight:.medium,design:.monospaced)).foregroundColor(.faded)
                        }
                    }
                    .padding(.horizontal,2)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(Paper(radius:2,depth:1))
                }.padding(full ? 5:3)
            } else {
                let short = h < 41
                let roomForProgress = full || (w >= 65 && h >= 42)
                VStack(spacing:0) {
                    if short && !tiny && linked, let top = file.stats.leader {
                        HStack(spacing:1) {
                            picture.frame(maxWidth:.infinity)
                            Text(top.percent).font(.system(size:10,weight:.heavy)).fontWidth(.condensed)
                                .foregroundColor(.rust).fixedSize().padding(.horizontal,1)
                                .background(Paper(radius:1,depth:0.5))
                        }.frame(height:13)
                    } else if tiny || short {
                        MiniString(linked:linked,surface:.tile(c),amount:face.amount)
                            .frame(height:max(8,h*0.30))
                            .id("\(face.title)-\(c.isHovered)")
                    } else {
                        picture.frame(height:full ? h*(linked ? 0.31:0.39) : (face.live ? h*0.34:h*0.50))
                            .overlay {
                                if progress && roomForProgress && file.stats.closest?.waiting == 0 {
                                    Text("\(file.stats.needed) left").font(.system(size:10,weight:.heavy))
                                        .padding(2).background(Color.gold,in:RoundedRectangle(cornerRadius:2))
                                }
                            }
                    }
                    VStack(spacing:0) {
                        BoardName(name:tiny || !full && !face.live ? face.small:face.title,
                                  size:tiny ? 11 : full ? (face.live ? min(23,h*0.26):13):13)
                        if !short && !tiny && face.live {
                            if let top = file.stats.leader {
                                AfterRate(top:top,size:full ? 11:10)
                            }
                            if full || !linked {
                                let showProgress = progress && (!roomForProgress || (file.stats.closest?.waiting ?? 0) > 0)
                                Text(showProgress ? face.progressText : file.stats.daysLabel)
                                    .font(.system(size:max(10,min(15,h*(linked ? 0.15:0.17))),weight:.bold)).foregroundColor(.sea)
                                    .minimumScaleFactor(0.92)
                            }
                        }
                    }
                    .padding(.horizontal,1)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(Paper(radius:2,depth:0.8))
                }.padding(.horizontal,3).padding(.bottom,tiny ? 2:3).padding(.top,1)
            }
            RoundedRectangle(cornerRadius:r)
                .strokeBorder(c.isPopupOpen ? Color.gold : c.isPressed ? Color.rust : c.isHovered ? .white.opacity(0.9):.clear,lineWidth:c.isPopupOpen ? 2.6:1.6)
            if c.isPressed { RoundedRectangle(cornerRadius:r).fill(Color.black.opacity(0.18)) }
        }
        .lineLimit(1).foregroundColor(.ink)
        .frame(width:w,height:h)
        .tileValue(face.live ? "\(face.title), \(face.detail), \(file.stats.daysLabel) logged" : face.title)
        .onChange(of:c.dockVisible) { _, visible in if visible { file.refreshIfDue() } }
        .task { if !c.isPreview { await file.load() } }
    }
}

struct AfterRate: View {
    let top: FoodResult
    var size: CGFloat = 10
    var body: some View {
        ViewThatFits(in:.horizontal) {
            Text(top.percent + " after").fixedSize()
            Text(top.percent).fixedSize()
        }.font(.system(size:size,weight:.heavy,design:.rounded)).foregroundStyle(Color.rust)
    }
}

struct MiniString: View {
    let linked: Bool
    let surface: ThreadSurface
    let amount: Double?
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width,h = geo.size.height
            let paper = min(14,w*0.33)
            let inset = paper*0.78
            ForEach(0..<2,id:\.self) { i in
                Stamp(stomach:i==1,amount:i==0 ? amount:nil)
                    .padding(.leading,i==1 ? 2:0)
                    .padding(.trailing,i==0 ? 2:0)
                    .frame(width:paper,height:h*0.86)
                    .background(Paper(radius:1,depth:0.4))
                    .rotationEffect(.degrees(i==0 ? -6:6))
                    .position(x:i==0 ? paper*0.5:w-paper*0.5,y:h*0.5)
            }
            if linked {
                let thread = Path { p in
                    p.move(to:.init(x:inset,y:3))
                    p.addQuadCurve(to:.init(x:w-inset,y:3),control:.init(x:w/2,y:h-0.6))
                }
                BoardThread(surface:surface,path:thread,thickness:2.1,miniature:true)
            }
            ForEach(0..<2,id:\.self) { i in
                Tack().frame(width:4,height:4).position(x:i==0 ? inset:w-inset,y:3)
            }
        }
    }
}

// Keep the original tag in the journal, table and accessibility description.
// Prefer the first complete word to cutting through it on a narrow card.
struct BoardName: View {
    let name: String
    let size: CGFloat
    var body: some View {
        let word = String(name.prefix(50).prefix(while: { !$0.isWhitespace }))
        let label = Self.shortened(name, limit:80)
        ViewThatFits(in:.horizontal) {
            Text(label).font(.system(size:size,weight:.heavy,design:.serif)).fixedSize()
            Text(label).font(.system(size:max(10,size*0.84),weight:.bold)).fontWidth(.condensed).fixedSize()
            Text(word + (word == name ? "" : "…")).font(.system(size:max(10,size*0.78),weight:.bold)).fontWidth(.condensed).fixedSize()
            Text(Self.shortened(name,limit:word.count)).font(.system(size:max(10,size*0.68),weight:.bold)).fontWidth(.compressed).fixedSize()
            abbreviated(word, 8)
            abbreviated(word, 6)
            abbreviated(word, 5)
            abbreviated(word, 4)
            abbreviated(word, 3)
            abbreviated(word, 2)
            abbreviated(word, 1)
        }.lineLimit(1).accessibilityLabel(name)
    }
    static func shortened(_ value:String, limit:Int) -> String {
        let prefix = String(value.prefix(max(0,limit)))
        return prefix == value ? value : prefix + "…"
    }
    private func abbreviated(_ word:String,_ n:Int) -> some View {
        Text(String(word.prefix(n))+"…").font(.system(size:max(10,size*0.76),weight:.bold)).fontWidth(.condensed).fixedSize()
    }
}
