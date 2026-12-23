import DockMagicKit
import SwiftUI

struct SeedTin: DockWidget {
    let id = "seed-tin"
    let name = "Seed Tin"
    let symbol = "leaf.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size=CGSize(width:480,height:544)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Edit","Full tin","Test first","Mid-flick"] }
    func tile(_ c: TileContext) -> some View {
        TinTile(c:c, model:c.isPreview ? .sample(c.previewState,c.previewExample) : .shared)
    }
    func popup(_ c: PopupContext) -> some View {
        TinPopup(c:c, model:c.isPreview ? .sample(c.previewState,c.previewExample) : .shared)
    }
}

struct TinTile: View {
    let c: TileContext
    @ObservedObject var model: TinModel
    var tin: Inventory { model.tin }
    var due: Int { tin.count(.due,model.year) }
    var tests: Int { tin.count(.test,model.year) }
    var message: String? {
        if model.phase == .loading { return "Opening" }
        if model.phase == .failed { return "Can’t load" }
        if !model.warning.isEmpty { return "Unsaved" }
        if tin.packets.isEmpty { return "Empty" }
        return nil
    }
    var body: some View {
        let w=c.size.width, h=c.size.height
        let wide=w>h*1.8
        let big=h>=58
        let micro=h<38
        let color:Color = message != nil ? .pine : due>0 ? .rust : .pine
        let shape=RoundedRectangle(cornerRadius:min(14,h*0.24),style:.continuous)
        let compactMessage=message=="Can’t load" ? "Error" : message=="Opening" ? "Loading" : message
        let detail=tests>0 ? "\(tests) to test" : Crops.packets(tin.packets.count)
        let count=message ?? "\(due) due"
        let more=max(0,tin.packets.count-5)
        let scene=TinScene(items:tin.packets,tin:tin,year:model.year,selected:model.selected,tiny:!(wide && h>=82),hover:c.isHovered && !c.isPopupOpen,allowFlip: !c.isPopupOpen,externalOverflow: !wide && !big,previewTip:c.isPreview && c.previewExample=="Mid-flick")
        ZStack {
            shape.fill(LinearGradient(colors:c.isPressed ? [Color(0xe0c395),Color(0xd6be89)] : c.isHovered ? [.white,.cream] : [Color(0xfff6db),Color(0xefd69f)],startPoint:.top,endPoint:.bottom))
            shape.strokeBorder(c.isPopupOpen ? Color.pine : c.isHovered ? .ochre : Color(0x997a47).opacity(0.6),lineWidth:c.isPopupOpen ? 3:1)
            if wide {
                HStack(spacing:h>=82 ? 9:0) {
                    scene.frame(width:w*0.43,height:h-5)
                    VStack(alignment:.leading,spacing:0) {
                        Text("Seed Tin").font(.system(size:max(10,h*0.204),weight:.bold,design:.serif))
                        if message == nil {
                            HStack(alignment:.firstTextBaseline,spacing:4) {
                                Text("\(due)").font(.system(size:h*(due>99 ? 0.32:0.43),weight:.black,design:.serif))
                                Text(due>9 && h<58 ? "due":"to use").font(.system(size:max(10,h*0.24),weight:.bold))
                            }.foregroundStyle(color)
                            if big { Text("This year · \(detail)").font(.system(size:max(10,h*0.16),weight:.semibold)) }
                        } else {
                            Text(count).font(.system(size:max(10,h*0.23),weight:.semibold))
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,4)
            } else if big {
                VStack(spacing:0) {
                    if h>=58 { Text("Seed Tin").font(.system(size:max(10,h*0.16),weight:.bold,design:.serif)) }
                    scene.frame(height:h*0.48)
                    Text(count).font(.system(size:message == nil ? max(17,h*0.245):12,weight:.heavy,design:.rounded)).foregroundStyle(color)
                }.padding(.horizontal,4)
            } else if micro {
                ZStack(alignment:.bottom) {
                    HStack(spacing:0) {
                        scene.frame(width:more>0 ? w*0.49:w-4,height:h-2)
                        if more>0 {
                            Text("+\(more)").font(.system(size:10,weight:.bold)).frame(width:w*0.48,height:h*0.50).frame(height:h-2,alignment:.top)
                        }
                    }
                    Text(compactMessage ?? count)
                        .font(.system(size:h<29 ? 10:13,weight:.bold,design:.rounded))
                        .foregroundStyle(Color.cream)
                        .frame(width:w-2,height:h*0.5)
                        .background(RoundedRectangle(cornerRadius:4).fill(LinearGradient(colors:[Color(0xffdc82),color,color,color,color,color],startPoint:.top,endPoint:.bottom)))
                }.padding(.bottom,1)
            } else {
                VStack(spacing:0) {
                    HStack(spacing:0) {
                        scene.frame(height:h*0.60)
                        if more>0 { Text("+\(more)").font(.system(size:10,weight:.semibold)).padding(.trailing,4) }
                    }
                    Text(compactMessage ?? count).font(.system(size:message == nil ? max(13,h*0.30):11,weight:.heavy,design:.rounded)).foregroundStyle(color)
                }.padding(.horizontal,3)
            }
        }.frame(width:w,height:h)
        .lineLimit(1).minimumScaleFactor(0.72)
        .foregroundStyle(Color.pine)
        .tileValue("Seed Tin, " + (message ?? "\(due) to use this year, \(tests) to test"))
        .task { if !c.isPreview { await model.load() } }
        .onChange(of:c.dockVisible) { _,v in if v { model.updateYear() } }
    }
}
