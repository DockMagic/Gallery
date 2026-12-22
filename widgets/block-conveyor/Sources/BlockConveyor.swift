import DockMagicKit
import SwiftUI

struct BlockConveyor: DockWidget {
    let id = "block-conveyor"
    let name = "Block Conveyor"
    let symbol = "shippingbox.fill"
    var refreshInterval: TimeInterval? { 60 }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:600, height:432)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { BlockConveyorTile(c:c) }
    func popup(_ c: PopupContext) -> some View { BlockConveyorPopup(c:c) }
}

struct Face {
    let value: Reading?
    let issue: String?
    let loading: Bool
    init(_ model: Plant, preview: Bool, state: PreviewState?, now: Date) {
        if preview {
            loading = state == .loading
            issue = state == .failed ? "Offline" : nil
            value = loading || issue != nil || state == .empty ? nil : .demo(now)
        } else {
            value = model.reading
            issue = model.issue ?? (now.timeIntervalSince(model.reading?.fetched ?? now) > 150 ? "Last update" : nil)
            loading = model.busy
        }
    }
}

struct BlockConveyorTile: View {
    let c: TileContext
    @ObservedObject private var model = Plant.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let face = Face(model,preview:c.isPreview,state:c.previewState,now:tick.date)
            let w = c.size.width, h = c.size.height
            let radius = min(w,h)*0.23
            let fee = face.value.map { Display.fee($0.fees.halfHourFee) }
            let full = w >= 77 && h >= 45
            let compact = w >= 58 && h >= 36
            let label = face.issue != nil ? (face.issue == "Offline" ? "Offline" : "No data") : face.loading ? "Loading" : "Fees"
            let value = face.value.map { Display.tileFee($0.fees.halfHourFee,width:w) }
            let saved = face.issue != nil && fee != nil
            let unit = saved ? "Saved" : full ? "sat/vB" : "Fee"
            let inset: CGFloat = full ? 6 : 4
            let reserve: CGFloat = fee == nil ? 55 : max(48,14 + CGFloat(value?.count ?? 0)*11.6)
            let artwork = min(h - 2*inset,w * (full ? 0.44 : 0.42),full ? max(24,w-reserve) : w)
            let space = w - 2*inset
            let count = value?.count ?? 0
            let caption = full ? max(10,min(16,h*0.205,w*0.121)) : 10
            let fit = compact && space-artwork-2 >= max(CGFloat(count)*(full ? 11.6 : 9.0), saved || full ? 33 : 18)
            let showBelt = fee == nil || fit || (!compact && w >= 46 && count <= 2 && !saved)
            let valueWidth = space - (showBelt ? artwork+2 : 0) - (saved && !compact ? 6 : 0)
            let preferred = full ? min(44,h*0.45) : compact ? max(14,h*0.41) : max(12,h*0.54)
            let fontSize = min(preferred,valueWidth/(0.665*CGFloat(max(1,count))))
            let border = c.isPopupOpen ? Ink.mint : c.isHovered ? Ink.gold : Color.white.opacity(0.16)
            ZStack {
                RoundedRectangle(cornerRadius:radius)
                    .fill(LinearGradient(colors:[c.isHovered ? Color(0x426071) : Ink.panel,Ink.base],startPoint:.top,endPoint:.bottom))
                RoundedRectangle(cornerRadius:radius).strokeBorder(border,lineWidth:c.isPopupOpen ? 2 : 1)
                HStack(spacing:2) {
                    if showBelt {
                        Factory(mini:true,reading:face.value,event:model.cycle)
                            .frame(width:fee == nil && !full ? space : artwork)
                    }
                    if let value {
                        VStack(spacing:0) {
                            Text(value)
                                .font(.system(size:max(11,fontSize),weight:.bold,design:.rounded))
                                .monospacedDigit().foregroundStyle(saved ? Ink.muted : Ink.gold)
                                .minimumScaleFactor(0.94)
                            if compact {
                                Text(unit).font(.system(size:min(caption,max(10,valueWidth/3.12)),weight:.medium)).foregroundStyle(Ink.muted)
                                    .fixedSize()
                            }
                        }.frame(maxWidth:.infinity).padding(.trailing,saved && !compact ? 6 : 0)
                    } else if full {
                        Text(label).font(.system(size:max(10,min(17,w*0.11)),weight:.semibold))
                            .foregroundStyle(Ink.text).minimumScaleFactor(0.9).frame(maxWidth:.infinity)
                    }
                }.padding(inset)
                if face.issue != nil && (!compact || (fee == nil && !full)) {
                    Circle().fill(Ink.orange).frame(width:5,height:5)
                        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topTrailing).padding(4)
                }
            }
            .lineLimit(1)
            .frame(width:w,height:h)
            .scaleEffect(c.isPressed ? 0.92 : 1)
            .tileValue(fee.map { "Normal fee, " + $0 + " satoshis per virtual byte" } ?? label)
        }.task { if !c.isPreview { await model.load() } }
    }

}

struct BlockConveyorPopup: View {
    let c: PopupContext
    @ObservedObject private var model = Plant.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let now = tick.date
            let face = Face(model,preview:c.isPreview,state:c.previewState,now:now)
            VStack(spacing:14) {
                HStack(spacing:10) {
                    Image(systemName:"shippingbox.fill").font(.system(size:20)).foregroundStyle(Ink.gold)
                    Text("Block Conveyor").font(.system(size:20,weight:.bold,design:.rounded))
                    Spacer()
                    Circle().fill(face.issue == nil ? Ink.mint : Ink.orange).frame(width:7,height:7)
                    Text(status(face,now)).font(.system(size:12,weight:.medium)).foregroundStyle(Ink.muted)
                    Button { Task { await model.load() } } label: {
                        Image(systemName:"arrow.clockwise").font(.system(size:13,weight:.semibold))
                            .frame(width:28,height:28).background(Ink.panel,in:Circle())
                    }.buttonStyle(.plain).disabled(face.loading).help("Refresh now").accessibilityLabel("Refresh now")
                }.frame(height:30)
                if let r = face.value {
                    production(r,now)
                    HStack(spacing:12) {
                        rates(r.fees)
                        difficulty(r.change,now)
                    }.frame(height:121)
                } else {
                    idle(face)
                }
            }
            .foregroundStyle(Ink.text)
            .padding(16)
            .frame(width:c.size.width,height:c.size.height)
            .background(LinearGradient(colors:[Color(0x1b2e3a),Color(0x101c26)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .environment(\.locale, Locale(identifier:"en_US"))
        }
    }
    func status(_ face: Face,_ now: Date) -> String {
        if face.loading { return "Checking network" }
        guard let r = face.value else { return face.issue ?? "Waiting for data" }
        return (face.issue.map { $0 + " · " } ?? "Updated ") + Display.age(now.timeIntervalSince(r.fetched)).lowercased()
    }

    func idle(_ face:Face) -> some View {
        VStack(spacing:12) {
            Factory(mini:true,reading:nil,event:0).frame(width:126,height:116)
            Text(face.issue != nil ? "No block data yet" : face.loading ? "Checking the latest blocks" : "Ready for the first block update")
                .font(.system(size:19,weight:.semibold,design:.rounded))
            Text(face.issue != nil ? "Check your network access, then try refreshing." :
                    "Pending blocks, recent blocks and fee estimates will appear here.")
                .font(.system(size:14)).foregroundStyle(Ink.muted)
            if !face.loading {
                Button("Refresh now") { Task { await model.load() } }.buttonStyle(.bordered).tint(Ink.mint)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Ink.panel.opacity(0.6),in:RoundedRectangle(cornerRadius:15))
    }

    func production(_ r: Reading,_ now: Date) -> some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                Text("Pending").foregroundStyle(Ink.gold)
                Text("Median sat/vB").font(.system(size:12)).foregroundStyle(Ink.muted)
                    .help("Up to two projected blocks. Blue is below the slow fee, amber is between slow and normal, and coral is above normal.")
                Spacer()
            }.frame(width:207)
            .frame(maxWidth:.infinity,alignment:.leading)
            .overlay(alignment:.leading) {
                HStack {
                    Text("Recently mined").foregroundStyle(Ink.mint)
                    Spacer()
                    Text("Newest first").font(.system(size:12)).foregroundStyle(Ink.muted)
                }.padding(.leading,228)
            }
            .font(.system(size:15,weight:.semibold)).padding(.horizontal,16).padding(.top,13)
            Factory(mini:false,reading:r,event:model.cycle).frame(width:560,height:120)
            HStack(spacing:0) {
                if r.queue.isEmpty {
                    Text("Queue empty").frame(width:212).foregroundStyle(Ink.muted)
                } else {
                    ForEach([1,0],id:\.self) { i in
                        if i < r.queue.count {
                            let load = r.queue[i]
                            details(Display.fee(load.medianFee),load.nTx,i == 0 ? "Next" : "Second",
                                    Paint.pending(load.medianFee,fees:r.fees).top)
                        } else { Color.clear.frame(width:106,height:1) }
                    }
                }
                Spacer().frame(width:27)
                ForEach(0..<3,id:\.self) { i in
                    if i < r.blocks.count {
                        let b = r.blocks[i]
                        details("#"+String(b.height), b.tx_count,Display.age(now.timeIntervalSince1970-b.timestamp),Ink.text)
                            .help("Block " + String(b.height) + " · " + Display.localTime(Date(timeIntervalSince1970:b.timestamp)))
                    } else { Color.clear.frame(width:106,height:1) }
                }
            }.padding(.top,4)
            Spacer(minLength:0)
        }.frame(width:568,height:221)
            .background(LinearGradient(colors:[Color(0x203744),Color(0x1a2b38)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:14))
            .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(.white.opacity(0.08)))
    }

    func details(_ title:String,_ count:Int,_ age:String,_ color:Color) -> some View {
        VStack(spacing:3) {
            Text(title).font(.system(size:15,weight:.bold,design:.rounded)).foregroundStyle(color)
            Text("\(count) tx").font(.system(size:12,weight:.medium)).foregroundStyle(Ink.muted)
                .accessibilityLabel("\(count) transactions")
            Text(age).font(.system(size:11)).foregroundStyle(Ink.muted)
        }.monospacedDigit().lineLimit(1).frame(width:106)
    }
    func rates(_ fees: Rates) -> some View {
        VStack(spacing:13) {
            HStack {
                Text("Recommended fees").font(.system(size:15,weight:.semibold))
                Spacer()
                Text("sat/vB").font(.system(size:12)).foregroundStyle(Ink.muted)
            }
            HStack(spacing:6) {
                ForEach(0..<3,id:\.self) { i in
                    let color = [Ink.mint,Ink.gold,Ink.orange][i]
                    VStack(spacing:5) {
                        Text(Display.fee(fees.values[i])).font(.system(size:24,weight:.bold,design:.rounded))
                            .foregroundStyle(color).minimumScaleFactor(0.55).lineLimit(1)
                        HStack(spacing:4) {
                            Image(systemName:["tortoise.fill","hare.fill","bolt.fill"][i])
                                .font(.system(size:10,weight:.bold)).foregroundStyle(color)
                            Text(["Slow","Normal","Fast"][i]).font(.system(size:12,weight:.medium))
                        }
                    }.frame(maxWidth:.infinity)
                        .help(["About one hour", "About half an hour", "Next block"][i] + " · satoshis per virtual byte")
                }
            }
        }.padding(14).frame(maxWidth:.infinity,maxHeight:.infinity).background(Ink.panel,in:RoundedRectangle(cornerRadius:14))
    }
    func difficulty(_ change:Adjustment,_ now:Date) -> some View {
        VStack(spacing:11) {
            HStack {
                Text("Difficulty change").font(.system(size:15,weight:.semibold))
                Spacer()
                let delta = String(format:"%+.2f%%",locale: Locale(identifier:"en_US"),change.difficultyChange)
                Text("Est. "+delta).font(.system(size:12,weight:.semibold)).foregroundStyle(Ink.mint)
            }
            HStack(alignment:.lastTextBaseline) {
                Text(Display.countdown(change.date.timeIntervalSince(now))).font(.system(size:21,weight:.bold,design:.rounded))
                Spacer()
                Text(change.remainingBlocks == 1 ? "1 block left" : "\(change.remainingBlocks) blocks left").font(.system(size:12)).foregroundStyle(Ink.muted)
            }.lineLimit(1).minimumScaleFactor(0.85)
            GeometryReader { geo in
                ZStack(alignment:.leading) {
                    Capsule().fill(Ink.base)
                    Capsule().fill(Ink.mint).frame(width:geo.size.width*change.progress)
                }
            }.frame(height:8)
                .help("Estimated adjustment · " + Display.localTime(change.date))
        }.padding(14).frame(maxWidth:.infinity,maxHeight:.infinity).background(Ink.panel,in:RoundedRectangle(cornerRadius:14))
    }
}
