import DockMagicKit
import SwiftUI

struct PatchColours: DockWidget {
    let id = "patch-colours"
    let name = "Patch Colours"
    let symbol = "cable.connector"
    var tileWidth: TileWidth { .wide }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:504,height:608)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Crossover · clip side · tap along"] }
    func tile(_ c: TileContext) -> some View { PatchTile(c:c) }
    func popup(_ c: PopupContext) -> some View { PatchPopup(c:c) }
}

struct Insulation: View {
    let wire: Wire
    var body: some View {
        Canvas { ctx,size in
            let rect = CGRect(origin:.zero,size:size)
            ctx.fill(Path(rect),with:.color(wire.striped ? .white : wire.pair.colour))
            if wire.striped {
                let pitch = max(6,min(size.height*0.8,size.width*1.5))
                var stripes = Path()
                for y in stride(from:-pitch,through:size.height+pitch,by:pitch) {
                    stripes.move(to:CGPoint(x:0,y:y))
                    stripes.addLine(to:CGPoint(x:size.width,y:y-size.width*0.5))
                }
                ctx.stroke(stripes,with:.color(wire.pair.colour),lineWidth:pitch*0.29)
            }
            ctx.fill(Path(rect),with:.linearGradient(Gradient(colors:[.black.opacity(0.25),.white.opacity(0.22),.clear,.black.opacity(0.32)]),startPoint:.zero,endPoint:CGPoint(x:size.width,y:0)))
        }.clipShape(RoundedRectangle(cornerRadius:2))
    }
}
struct PatchTile: View {
    let c: TileContext
    @ObservedObject var bench = Bench.shared
    @Environment(\.dmTheme) var t
    var body: some View {
        let w = bench.display(c.isPreview,c.previewState,c.previewExample)
        let failed = c.isPreview ? c.previewState == .failed : bench.phase == .unreadable || bench.phase == .unsaved
        let loading = c.isPreview ? c.previewState == .loading : bench.phase == .loading || bench.phase == .start
        let full = c.tier == .full
        let glyph = c.tier == .glyph
        let tiny = c.size.width < 37
        let size = min(c.size.width/3.35,c.size.height*0.36)
        let inline = full && c.size.width > c.size.height*1.6
        let title = Text(failed ? "Error" : loading ? "Wait" : w.standard)
            .font(.system(size:max(10,size),weight:.bold,design:.rounded))
            .foregroundStyle(failed ? t.warning : t.primaryText)
        let label = Text("RJ45").font(.system(size:max(10,size*0.6),weight:.semibold)).foregroundStyle(t.secondaryText)
        VStack(spacing:full ? 3 : 1) {
            if tiny {
                if failed || loading {
                    Image(systemName:failed ? "exclamationmark.triangle.fill" : "hourglass")
                        .font(.system(size:10)).foregroundStyle(t.warning)
                }
            } else if inline {
                HStack(alignment:.firstTextBaseline,spacing:4) { label; title }
            } else {
                if full { label }
                title
            }
            HStack(spacing:glyph ? 0.5 : 1.5) {
                ForEach(w.wires(tile:true)) { Insulation(wire:$0) }
            }.frame(maxWidth:c.size.height*1.65)
        }.tileValue("RJ45 " + w.standard + ", contacts facing you")
        .onAppear { if !c.isPreview { bench.load() } }
    }
}

struct PatchPopup: View {
    let c: PopupContext
    @ObservedObject var bench = Bench.shared
    @Environment(\.dmTheme) var t
    func change(_ edit:(inout Wiring)->Void) {
        var next = bench.value
        edit(&next)
        bench.value = next
        bench.save()
    }
    func choice(_ title:String,_ chosen:Bool,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Text(title).font(.system(size:12,weight:.semibold))
                .foregroundStyle(chosen ? t.hue(.cyan,.text) : t.secondaryText)
                .frame(maxWidth:.infinity,minHeight:24)
                .background(chosen ? t.hue(.cyan,.track) : t.raised,in:RoundedRectangle(cornerRadius:8))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(chosen ? .isSelected : [])
    }
    var body: some View {
        let w = bench.display(c.isPreview,c.previewState,c.previewExample)
        let phase: Bench.Phase = c.isPreview ? (c.previewState == .failed ? .unreadable : c.previewState == .loading ? .loading : .ready) : bench.phase
        VStack(spacing:12) {
            HStack {
                Text("Patch Colours").font(DMDesign.popupTitle)
                Spacer()
                Text("RJ45  ·  Cable down").font(DMDesign.popupCaption).foregroundStyle(t.secondaryText)
                Button { change { $0.clip.toggle() } } label: {
                    Label(w.clip ? "Clip side" : "Contacts",systemImage:"arrow.left.arrow.right")
                        .frame(width:90)
                }.help("Flip the plug")
            }
            HStack(spacing:8) {
                HStack(spacing:2) {
                    ForEach(["T568A","T568B"],id:\.self) { s in
                        choice(s,w.standard == s) { change { $0.standard = s; $0.second = false } }
                    }
                }.frame(width:138)
                Button { change { $0.crossover.toggle(); $0.second = false } } label: {
                    Label(w.crossover ? "Crossover" : "Straight-through",systemImage:w.crossover ? "shuffle" : "equal")
                        .frame(width:126)
                }.help("Switch between straight-through and crossover")
                Spacer(minLength:0)
                if w.crossover {
                    HStack(spacing:2) {
                        choice("1 · "+w.standard,!w.second) { change { $0.second = false } }
                        choice("2 · "+w.other,w.second) { change { $0.second = true } }
                    }.frame(width:158)
                } else {
                    Text("Both ends · "+w.active).font(.system(size:13,weight:.semibold)).frame(width:158)
                }
            }.font(.system(size:12,weight:.medium))
            Plug(w:w) { id in change { $0.step = id } }
            HStack {
                if let wire = w.wires().first(where:{$0.id == w.step}) {
                    Text("Pin \(w.step) of 8  ·  "+wire.name).font(.system(size:15,weight:.semibold))
                    Spacer()
                    Button("Stop") { change { $0.step = 0 } }
                } else {
                    Text("Tap a wire or start at pin 1").foregroundStyle(t.secondaryText)
                    Spacer()
                }
                Button(w.step == 0 ? "Tap along" : w.step == 8 ? "Finish" : "Next wire") { change { $0.advance() } }
                    .keyboardShortcut(.space,modifiers:[]).buttonStyle(.borderedProminent).tint(t.accent)
            }.frame(height:32)
            Divider()
            HStack {
                switch phase {
                case .start,.loading: Text("Reading your settings and cable count")
                case .unreadable,.unsaved:
                    Text(phase == .unsaved ? "Changes not saved" : "Saved data unavailable · Temporary view").foregroundStyle(t.warning)
                    Spacer()
                    Button("Retry") { if phase == .unsaved { bench.save() } else { bench.load() } }
                case .ready:
                    Text("Cables made").foregroundStyle(t.secondaryText)
                    Text(w.count.formatted()).font(.system(size:17,weight:.bold)).monospacedDigit().minimumScaleFactor(0.72).lineLimit(1)
                    Spacer()
                    Button("Undo") { change { $0.undo() } }.disabled(w.count == 0)
                    Button("Add cable") { change { $0.add() } }.disabled(w.count == Int.max)
                }
            }.frame(height:32)
        }.font(DMDesign.popupBody).foregroundStyle(t.primaryText)
        .disabled(phase == .start || phase == .loading)
        .padding(16)
        .onAppear { if !c.isPreview { bench.load() } }
    }
}
