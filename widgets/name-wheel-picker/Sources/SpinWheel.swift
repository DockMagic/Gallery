import DockMagicKit
import SwiftUI

struct SpinWheel: DockWidget {
    let id = "spin-wheel"
    let name = "Spin Wheel"
    let symbol = "circle.hexagongrid.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty, .loading] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:590,height:400)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { WheelTile(c:c) }
    func popup(_ c: PopupContext) -> some View { WheelPanel(c:c) }
}

struct Face {
    var wheel: Wheel
    var spin: Spin?
    var loading: Bool
    var failed: Bool
    init(_ model: WheelModel, _ preview: Bool, _ state: PreviewState?) {
        wheel = preview ? (state == .empty || state == .loading ? Wheel() :
            Wheel(name:"Lunch",text:"Tacos\nPizza\nSushi\nCurry\nPasta\nSalad\nSoup\nBurgers",round:Round(winner:"Sushi"))) : model.book.current
        spin = preview ? nil : model.spin
        loading = preview ? state == .loading : !model.ready && model.error.isEmpty
        failed = !preview && !model.ready && !model.error.isEmpty
    }
    var canSpin: Bool { !loading && !failed && !wheel.available.isEmpty }
    var value: String {
        if loading { return "Loading" }
        if failed { return "Retry" }
        if spin != nil { return "Spinning" }
        return wheel.round.winner ?? (wheel.entries.isEmpty ? "Set up" : "Spin")
    }
    func art(_ now: Double = 0) -> Marquee { Marquee(names:spin?.choices ?? wheel.display,winner:wheel.round.winner,spin:spin,now:now) }
}

struct WheelTile: View {
    let c: TileContext
    @ObservedObject private var model = WheelModel.shared
    var body: some View {
        let f = Face(model,c.isPreview,c.previewState)
        let w = c.size.width
        let h = c.size.height
        let side = c.edge != .bottom
        let tiny = c.tier == .glyph
        let iconOnly = tiny && side
        let stack = side && !tiny
        let d = iconOnly ? min(h,w)-3 : stack ? max(20,h*0.59) : w < 80 ? max(20,w*0.34) : min(h-5,w*0.45)
        let shortSide = stack && h < 38
        let layout = stack ? AnyLayout(VStackLayout(spacing:shortSide ? -3 : 0)) : AnyLayout(HStackLayout(spacing:1))
        let font = shortSide ? 10.5 : min(stack ? h*0.28 : h*0.35, w*0.19)
        layout {
            Group {
                if f.spin != nil {
                    DMAnimation(c,fps:24) { _ in f.art(ProcessInfo.processInfo.systemUptime) }
                } else { f.art() }
            }
            .frame(width:shortSide ? 15 : d,height:shortSide ? 15 : d)
            .frame(width:d,height:d,alignment:.top)
            .modifier(SpinTarget(enabled:!tiny && (f.canSpin || f.spin != nil)))
            if !iconOnly {
                VStack(spacing:1) {
                    if !stack && h >= 48 {
                        Text(f.loading ? "Wheels" : f.wheel.round.winner != nil && f.spin == nil ? "Winner" : "Wheel")
                            .font(.system(size:11,weight:.medium)).foregroundStyle(gold)
                    }
                    Text(verbatim:w < 90 && f.loading ? "Wait" : tiny && f.value == "Set up" ? "Add" : w < 90 && f.spin != nil ? "Busy" : f.value).font(.system(size:max(shortSide ? 10.5 : 13,font),weight:.bold,design:.rounded))
                        .minimumScaleFactor(10/max(shortSide ? 10.5 : 13,font)).lineLimit(1).foregroundStyle(cream)
                }.frame(maxWidth:.infinity)
            }
        }
        .padding(.horizontal,iconOnly ? 0 : 4)
        .frame(width:w,height:h)
        .background(RoundedRectangle(cornerRadius:min(h,w)*0.26).fill(c.isPressed ? cherry : c.isPopupOpen ? Color.purple.opacity(0.6) : c.isHovered ? Color(red:0.31,green:0.19,blue:0.28) : ink).padding(1))
        .tileValue(f.value)
    }
}
struct SpinTarget: ViewModifier {
    let enabled: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if enabled { content.tileAction("spin",label:"Spin wheel") } else { content }
    }
}

struct WheelPanel: View {
    let c: PopupContext
    @ObservedObject private var model = WheelModel.shared
    @State private var confirming = false
    var body: some View {
        let f = Face(model,c.isPreview,c.previewState)
        let wheel = f.wheel
        let busy = f.spin != nil || f.loading || f.failed
        VStack(spacing:14) {
            HStack(spacing:12) {
                Text("Spin Wheel").font(.system(size:25,weight:.black,design:.serif))
                Spacer()
                if !c.isPreview && !model.error.isEmpty {
                    Button(model.error) {
                        if model.ready { model.save() } else { Task { await model.load() } }
                    }.foregroundStyle(gold)
                } else {
                    Menu {
                        ForEach(model.book.wheels.indices,id:\.self) { i in
                            Button { model.update { $0.index = i } } label: {
                                if i == model.book.index { Label(model.book.wheels[i].title,systemImage:"checkmark") }
                                else { Text(verbatim:model.book.wheels[i].title) }
                            }
                        }
                    } label: {
                        Text(verbatim:wheel.title).lineLimit(1)
                    }.menuStyle(.borderlessButton).fixedSize(horizontal:false,vertical:true).frame(width:145)
                    .disabled(busy)
                    Button { model.update { $0.add() } } label: { Label("New wheel",systemImage:"plus").padding(7).background(cream.opacity(0.1),in:RoundedRectangle(cornerRadius:8)) }.disabled(busy)
                }
            }.frame(height:34)
            HStack(spacing:20) {
                VStack(spacing:6) {
                    Group {
                        if f.spin != nil { DMAnimation(c,fps:24) { _ in f.art(ProcessInfo.processInfo.systemUptime) } }
                        else { f.art() }
                    }.frame(width:252,height:252)
                    Text(f.loading ? "Loading wheels" : f.failed ? "Open failed" : f.spin != nil ? "Spinning" : wheel.round.winner != nil ? "Last winner" : wheel.entries.isEmpty ? "Your first spin" : "Ready to spin")
                        .font(.system(size:13,weight:.semibold)).foregroundStyle(gold)
                    Text(verbatim:busy ? (f.failed ? "Try again" : f.loading ? "Please wait" : "Good luck!") : wheel.round.winner ?? (wheel.entries.isEmpty ? "Add choices" : wheel.title))
                        .font(.system(size:26,weight:.bold,design:.serif)).lineLimit(1).minimumScaleFactor(0.55)
                        .help(wheel.round.winner ?? wheel.title)
                }.frame(width:260)
                VStack(spacing:10) {
                    HStack {
                        TextField("Wheel name",text:Binding(get:{wheel.name},set:{ v in model.update { $0.current.name = v } }))
                            .textFieldStyle(.plain).font(.system(size:16,weight:.bold)).padding(8)
                            .background(cream.opacity(0.09),in:RoundedRectangle(cornerRadius:8))
                        Button { confirming.toggle() } label: {
                            Image(systemName:confirming ? "xmark" : "trash").frame(width:26,height:30)
                        }.accessibilityLabel(confirming ? "Cancel" : "Delete wheel")
                        if confirming {
                            Button("Delete") { model.update { $0.delete() }; confirming = false }.foregroundStyle(gold)
                        }
                    }
                    HStack {
                        Text("One choice per line")
                        Spacer()
                        Text("\(wheel.available.count) of \(wheel.entries.count) left").foregroundStyle(gold)
                    }
                    ZStack(alignment:.topLeading) {
                        TextEditor(text:Binding(get:{wheel.text},set:{ v in model.update { $0.current.edit(v) } }))
                            .scrollContentBackground(.hidden).font(.system(size:14)).padding(7)
                        if wheel.text.isEmpty {
                            Text(f.loading ? "Loading choices…" : "Type names or choices here").padding(12).foregroundStyle(cream.opacity(0.65)).allowsHitTesting(false)
                        }
                    }.background(Color.black.opacity(0.24),in:RoundedRectangle(cornerRadius:9))
                    HStack {
                        Toggle("Remove winner",isOn:Binding(get:{wheel.eliminate},set:{ v in model.update { $0.current.eliminate = v } }))
                        Spacer()
                        Toggle("Soft ticks",isOn:Binding(get:{model.book.sound},set:{ v in model.update { $0.sound = v } }))
                    }.toggleStyle(.switch).controlSize(.small)
                    HStack {
                        Text(wheel.entries.count > 24 ? "Unique choices only" : "Duplicates count once").foregroundStyle(cream.opacity(0.75))
                        Spacer()
                        Button("Undo") { model.update { $0.current.revert() } }.disabled(wheel.undo == nil)
                        Button("Reset") { model.update { $0.current.reset() } }.disabled(wheel.round == Round())
                    }.frame(height:21)
                    Button {
                        if f.canSpin { model.run() } else { model.update { $0.current.reset() } }
                    } label: {
                        Text(f.spin != nil ? "Spinning" : !f.canSpin && !wheel.entries.isEmpty ? "Start new round" : "Spin")
                            .font(.system(size:18,weight:.heavy,design:.rounded)).foregroundStyle(ink)
                            .frame(maxWidth:.infinity).frame(height:42).background(gold.gradient,in:RoundedRectangle(cornerRadius:12))
                    }.keyboardShortcut(.return,modifiers:.command).disabled(wheel.entries.isEmpty)
                }.disabled(busy)
            }
        }.padding(18).font(.system(size:13,weight:.medium)).buttonStyle(.plain).foregroundStyle(cream).tint(gold)
        .background(LinearGradient(colors:[Color(red:0.24,green:0.12,blue:0.23),ink],startPoint:.topLeading,endPoint:.bottomTrailing))
        .onChange(of:model.book.index) { _,_ in confirming = false }
    }
}
