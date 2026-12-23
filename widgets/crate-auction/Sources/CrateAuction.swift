import DockMagicKit
import SwiftUI

struct CrateAuction: DockWidget {
    let id = "crate-auction"
    let name = "Crate Auction"
    let symbol = "shippingbox.fill"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var tileWidth:TileWidth { .extraWide }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Reveal"] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:500,height:566)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { AuctionTile(c:c) }
    func popup(_ c:PopupContext) -> some View { AuctionRoom(c:c) }
}

struct AuctionTile:View {
    let c:TileContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @ObservedObject var book = Ledger.shared
    var body:some View {
        let face = book.face.display(c.isPreview,c.previewState,c.previewExample)
        let sale = face.sale
        let h = c.size.height, w = c.size.width
        let wide = w > 2*h
        let full = c.tier == .full
        let title = face == .loading ? "Opening" : face == .failed ? "Retry" : "Play"
        let turning = book.phase == .turning && !reduce
        let amount = turning ? sale?.openingCoins.first : sale?.coins.first
        let label = face == .loading && !wide ? "Wait" : title
        let stamp = PurseStamp(amount:amount,title:label,wide:wide,full:full,h:h)
        let printed = Turn(angle:sale?.winner == nil ? 0 : 180,back:stamp,front:stamp)
            .animation(turning ? .easeInOut(duration:0.53) : nil,value:sale?.winner != nil)
        let open = sale?.winner != nil && !turning
        ZStack {
            Timber()
            if wide {
                HStack(spacing:0) {
                    Cargo(amount:amount,open:open,animate:!reduce && book.phase != .idle).frame(width:h*0.92)
                    printed.padding(.vertical,h*0.12).padding(.trailing,h*0.09)
                }
            } else if full {
                VStack(spacing:1) {
                    HStack(spacing:1) {
                        Cargo(amount:amount,open:open,animate:!reduce && book.phase != .idle).frame(width:h*0.46)
                        Text("Crate\nAuction").lineLimit(2).font(.system(size:10,weight:.black)).fontWidth(.condensed)
                            .multilineTextAlignment(.center).foregroundStyle(ink).modifier(Weathering(stencil:true))
                            .frame(maxWidth:.infinity,maxHeight:.infinity).background(StampedWood())
                    }
                    printed.frame(height:h*0.36)
                }.padding(4)
            } else {
                HStack(spacing:0) {
                    Timber(brace:true).frame(width:max(10,w*0.34))
                    printed
                }
            }
        }.foregroundStyle(cream).overlay(RoundedRectangle(cornerRadius:4).strokeBorder(c.isPressed ? .white : c.isPopupOpen ? gold : c.isHovered ? cream : ink,lineWidth:c.isPressed ? 3 : 1.5))
        .brightness(c.isHovered ? 0.08 : 0).scaleEffect(c.isPressed ? 0.94 : 1)
        .padding(1)
        .tileValue(amount.map(money) ?? title)
        .task { if !c.isPreview { await book.load() } }
    }
}

struct Brass:ButtonStyle {
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:16,weight:.heavy,design:.serif)).foregroundStyle(ink)
            .padding(.horizontal,15).frame(height:38)
            .background(RoundedRectangle(cornerRadius:5).fill(LinearGradient(colors:[cream,gold,Color(0xca843a)],startPoint:.top,endPoint:.bottom)).shadow(color:.black.opacity(0.65),radius:1,y:3))
            .opacity(enabled ? 1 : 0.54).offset(y:configuration.isPressed ? 2 : 0)
    }
}
struct AuctionRoom:View {
    let c:PopupContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @ObservedObject var book = Ledger.shared
    @State var confirm = false
    var moving:Bool { !reduce && !c.isPreview && book.phase != .idle }
    var opened:Bool { face.sale?.winner != nil && (!moving || book.phase != .turning) }
    var paid:Bool { opened && (!moving || book.phase != .opening) }
    var face:Face { book.face.display(c.isPreview,c.previewState,c.previewExample) }
    var body:some View {
        VStack(spacing:0) {
            ZStack(alignment:.top) {
                Harbor()
                Text("Crate Auction").font(.system(size:32,weight:.black,design:.serif)).padding(.top,9)
                LotCrate(sale:face.sale,open:opened,raised:paid,animate:moving)
            }
            VStack(spacing:12) {
                if let s = face.sale { board(s) }
                else {
                    Text(face == .empty ? "Eight crates. Richest trader wins." : face == .failed ? "Couldn’t open the ledger" : "Opening the ledger")
                        .font(.custom("ChalkboardSE-Bold",size:21))
                    if face == .empty {
                        Text("Each trader sees one number from 1 to 10.\nThe three numbers add up to the crate’s value.\nEveryone starts with 50 coins.")
                        Text("Highest bid pays and collects the value.\nTied bids draw lots. Tied leaders share the win.").foregroundStyle(gold)
                        Button("Start auction") { book.save(Sale()) }
                    } else if face == .failed {
                        Text("The saved game has been kept.")
                        Button("Retry") { Task { await book.load() } }
                    }
                }
            }.multilineTextAlignment(.center).frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(RadialGradient(colors:[Color(0x264644),slate],center:.center,startRadius:10,endRadius:295))
            .overlay(Rectangle().strokeBorder(gold.opacity(0.5),lineWidth:1).padding(6))
        }.foregroundStyle(cream).font(.system(size:15,weight:.medium,design:.serif))
        .buttonStyle(Brass()).task { if !c.isPreview { await book.load() } }
    }

    @ViewBuilder func board(_ s:Sale) -> some View {
        HStack(spacing:10) {
            ForEach(0..<3,id:\.self) { i in
                BidSlate(sale:s,index:i,paid:paid,animate:moving)
            }
        }.padding(.vertical,6)
        Rectangle().fill(cream.opacity(0.35)).frame(width:430,height:1)
        if moving && !paid {
            Text(opened ? "Opening the crate…" : "Bids on the board")
                .font(.custom("ChalkboardSE-Bold",size:18)).frame(height:98)
        } else if confirm {
            Text("Discard this auction and its bids?")
            HStack {
                Button("Keep playing") { confirm = false }
                Button("Discard & restart") { confirm = false; book.save(Sale()) }
            }
        } else if let i = s.winner, let b = s.bids {
            let delta = s.value-b[i]
            Text("\(Sale.names[i]) won\(b.filter{$0 == b[i]}.count > 1 ? " by lot" : "")  ·  \(delta >= 0 ? "+" : "")\(money(delta))")
            Text(s.done ? "Top purse  ·  "+s.leaders : "\(s.clues[0]) + \(s.clues[1]) + \(s.clues[2]) = \(s.value) coins").foregroundStyle(gold)
            Button(s.done ? "New auction" : "Next crate") {
                var n = s
                n.next()
                book.save(s.done ? Sale() : n)
            }.disabled(moving)
        } else {
            Text("Possible value  ·  \(s.clues[0]+2) to \(s.clues[0]+20) coins")
            HStack(spacing:7) {
                Button("−5") { adjust(-5) }.disabled(s.draft == 0)
                Button("−1") { adjust(-1) }.disabled(s.draft == 0)
                Text(money(s.draft)).font(.custom("ChalkboardSE-Bold",size:21)).frame(width:116)
                Button("+1") { adjust(1) }.disabled(s.draft == s.coins[0])
                Button("+5") { adjust(5) }.disabled(s.draft == s.coins[0])
                Button("Seal bid") { book.seal(s,instant:reduce) }
            }
            HStack(spacing:32) {
                Button("Clear bid") { adjust(-s.draft) }.disabled(s.draft == 0)
                Button("Restart auction") { confirm = true }
            }.buttonStyle(.plain).font(.system(size:13,weight:.semibold))
        }
    }
    func adjust(_ by:Int) {
        guard var n = face.sale else { return }
        n.step(by)
        book.save(n)
    }
}
