import DockMagicKit
import SwiftUI

struct KoiSaucer: DockWidget {
    let id = "koi-saucer"
    let name = "Koi Saucer"
    let symbol = "fish"
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:420,height:546)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Feeding","Edit fish","Grown pair"] }
    func tile(_ c: TileContext) -> some View { KoiSaucerTile(c:c) }
    func popup(_ c: PopupContext) -> some View { KoiSaucerPopup(c:c) }
}

private func samplePond(_ example: String?) -> Pond {
    var sample = Pond()
    if example == "Feeding" || example == "Grown pair" {
        for day in 1...15 { sample.feed(Date(timeIntervalSinceReferenceDate:Double(day)*86400)) }
    }
    if example == "Grown pair" {
        sample.pair = [Koi(name:"Chrysanthemum",pattern:.cap), Koi(name:"Moonlight",pattern:.night)]
    }
    return sample
}

struct KoiSaucerTile: View {
    let c: TileContext
    @ObservedObject private var model = PondModel.shared
    @State private var pressed = Date.distantPast
    @State private var touch = CGPoint.zero
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let pond = c.isPreview ? samplePond(c.previewExample) : model.pond
        let diameter = min(c.size.width,c.size.height)*0.96
        ZStack {
            Basin(detail:diameter >= 86)
            DMAnimation(c,fps:10) { _ in
                let time = c.isPreview || reduce ? 0.85 : Date().timeIntervalSinceReferenceDate
                Surface(pair:pond.pair,growth:pond.scale,drops:c.isPreview || reduce ? [] : model.drops,
                        time:time,detail:diameter >= 86,wake:c.isPressed ? 0.9 : time-pressed.timeIntervalSinceReferenceDate,
                        wakePoint:touch)
            }
            if c.isPopupOpen || c.isHovered || c.isPressed {
                Circle().strokeBorder(c.isPressed ? ivory : c.isPopupOpen ? persimmon : ink(0xffdd82),
                                      lineWidth:diameter*0.063)
            }
        }
        .frame(width:diameter,height:diameter)
        .scaleEffect(c.isPressed ? 0.88 : 1)
        .brightness(c.isHovered ? 0.085 : 0)
        .frame(width:c.size.width,height:c.size.height)
        .tileValue(pond.pair[0].title(0)+" and "+pond.pair[1].title(1))
        .onChange(of:c.isPressed) { _, down in
            if down {
                pressed = Date()
                let center = CGPoint(x:c.size.width/2,y:c.size.height/2)
                touch = ((c.pointer ?? center)-center).limited(diameter*0.4)*(400/diameter)
            }
        }
    }
}

struct KoiSaucerPopup: View {
    let c: PopupContext
    @ObservedObject private var model = PondModel.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var editing: Int?
    @State private var today = Pond.day(Date())
    @FocusState private var typing: Bool

    var status: PondModel.Status {
        if !c.isPreview { return model.status }
        if c.previewState == .loading { return .loading }
        if c.previewState == .failed { return .failed }
        return .ready
    }
    var pond: Pond {
        c.isPreview ? samplePond(c.previewExample) : model.pond
    }
    var body: some View {
        let fish = pond
        let selection = c.previewExample == "Edit fish" ? 0 : editing
        VStack(spacing:6) {
            HStack(spacing:6) {
                Text("Koi Saucer").font(.custom("Baskerville-SemiBold",size:31))
                Spacer()
                if status == .failed || status == .unsaved {
                    if status == .unsaved {
                        Text("Not saved").font(.system(size:13))
                    }
                    Button("Retry") { Task { await model.load() } }
                        .buttonStyle(.plain).font(.system(size:14,weight:.semibold)).foregroundStyle(ink(0xa0311c))
                        .frame(height:30)
                } else if status == .ready {
                    VStack(alignment:.trailing,spacing:2) {
                        if c.isPreview ? c.previewExample == "Feeding" : fish.lastDay == today {
                            Label("Fed today",systemImage:"checkmark.circle.fill")
                                .foregroundStyle(ink(0x286456)).font(.system(size:13,weight:.semibold))
                            Text("Click to feed again").font(.system(size:12))
                        } else {
                            Label {
                                Text("Click water to feed")
                            } icon: {
                                Image(systemName:"hand.tap").font(.system(size:16))
                                    .foregroundStyle(ink(0xb43f23))
                            }.font(.system(size:13,weight:.medium))
                        }
                    }
                }
            }.padding(.horizontal,7).frame(height:40)
            ZStack {
                VStack { Waves().frame(height:135); Spacer(); Waves().frame(height:135) }
                Basin(detail:true)
                DMAnimation(c,fps:20) { _ in
                    let feeding = c.previewExample == "Feeding"
                    let frame = feeding ? 1.08 : c.previewExample == "Grown pair" ? 3.5 : 0.85
                    let t = c.isPreview || reduce ? frame : Date().timeIntervalSinceReferenceDate
                    let preview = feeding ? [Drop(CGPoint(x:5,y:-16),at:0,previous:nil,scale:fish.scale)] : []
                    let quietTime = (model.drops.last?.time ?? 0) + 0.52
                    Surface(pair:fish.pair,growth:fish.scale,drops:c.isPreview ? preview : model.drops,
                            time:!c.isPreview && reduce && !model.drops.isEmpty ? quietTime : t)
                }
            }
            .frame(width:392,height:392)
            .contentShape(Circle())
            .onTapGesture { p in
                feed((p-CGPoint(x:196,y:196))*(400/392))
            }
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("Feed both koi")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { feed(.zero) }
            Group {
                if status == .loading || status == .failed {
                    VStack(spacing:3) {
                        Text(status == .loading ? "Opening your pond" : "Couldn’t open your pond")
                            .font(.system(size:16,weight:.semibold,design:.serif))
                        Text(status == .loading ? "Restoring names and patterns" : "Click Retry to reload your saved fish.")
                            .font(.system(size:13))
                    }
                } else if let index = selection {
                    editor(index,fish.pair[index])
                } else {
                    HStack(spacing:10) {
                        ForEach(0..<2,id:\.self) { i in
                            fishButton(i,fish.pair[i])
                        }
                    }
                }
            }.frame(height:72)
        }
        .padding(.horizontal,14)
        .frame(width:420,height:546)
        .background(ink(0xf7efda))
        .foregroundStyle(outline)
        .overlay { Paper() }
        .environment(\.colorScheme,.light)
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in
            today = Pond.day(Date())
        }
    }

    func feed(_ point: CGPoint) {
        today = Pond.day(Date())
        model.sprinkle(point,now:Date())
    }
    func portrait(_ fish: Koi) -> some View {
        Canvas { ctx,size in
            var g = ctx
            g.translateBy(x:size.width/2+6,y:size.height/2-2)
            FishPrint(pose:Pose(center:.zero,heading:-0.42),pattern:fish.pattern,
                      beat:4.7,scale:0.36,bounded:false).draw(g)
        }.frame(width:64,height:46)
    }
    func fishButton(_ i: Int, _ fish: Koi) -> some View {
        let long = fish.title(i).count > 9
        return Button {
            editing = i
            typing = true
        } label: {
            HStack(spacing:5) {
                if !long { portrait(fish) }
                VStack(alignment:.leading,spacing:3) {
                    Text(fish.title(i)).font(.custom("Baskerville-SemiBold",size:long ? 17 : 20))
                        .lineLimit(2).minimumScaleFactor(0.75).multilineTextAlignment(.leading)
                    Text(fish.pattern.rawValue).font(.system(size:12,weight:.medium))
                        .foregroundStyle(ink(0x42615c))
                }.lineLimit(1).frame(maxWidth:.infinity,alignment:.leading)
                Image(systemName:"pencil").font(.system(size:14,weight:.medium))
            }.padding(.horizontal,8).frame(maxWidth:.infinity,minHeight:66)
                .background(ink(0xefe4c9),in:RoundedRectangle(cornerRadius:12))
                .overlay { RoundedRectangle(cornerRadius:12).strokeBorder(ink(0x9e9677,0.6),lineWidth:1) }
        }.buttonStyle(.plain).accessibilityLabel("Edit "+fish.title(i)+", "+fish.pattern.rawValue)
    }
    func editor(_ i: Int, _ fish: Koi) -> some View {
        HStack(spacing:10) {
            portrait(fish)
            VStack(alignment:.leading,spacing:5) {
                Text("Name").font(.system(size:12,weight:.semibold))
                TextField("Koi \(i+1)",text:Binding(get:{model.pond.pair[i].name},set:{ value in
                    var koi = model.pond.pair[i]
                    koi.name = Koi.clean(value)
                    model.change(i,koi)
                })).focused($typing).textFieldStyle(.roundedBorder).onSubmit { editing = nil }
            }.frame(width:110)
            VStack(alignment:.leading,spacing:5) {
                Text("Pattern").font(.system(size:12,weight:.semibold))
                Picker("Pattern",selection:Binding(get:{fish.pattern},set:{ value in
                    var koi = model.pond.pair[i]
                    koi.pattern = value
                    model.change(i,koi)
                })) {
                    ForEach(Pattern.allCases,id:\.self) { p in Text(p.rawValue).tag(p) }
                }.labelsHidden().frame(width:115)
            }
            Button("Done") { editing = nil }
                .buttonStyle(.plain).font(.system(size:14,weight:.semibold))
                .padding(.horizontal,12).frame(height:32)
                .background(outline,in:Capsule()).foregroundStyle(ivory)
        }
    }
}
