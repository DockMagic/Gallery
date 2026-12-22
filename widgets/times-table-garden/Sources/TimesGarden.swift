import DockMagicKit
import SwiftUI

struct TimesGarden: DockWidget {
    let id = "times-garden"
    let name = "Times Garden"
    let symbol = "camera.macro"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Practice","Full bloom"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:500,height:596)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { TimesGardenTile(c:c) }
    func popup(_ c: PopupContext) -> some View { GardenPopup(c:c) }
}

struct TimesGardenTile: View {
    let c: TileContext
    @ObservedObject var store = PatchStore.shared
    var body: some View {
        let w = c.size.width
        let h = c.size.height
        let tiny = h < 48 || w < 68
        let count = c.isPreview ? (c.previewExample == "Full bloom" ? 144 : c.previewState == .empty ? 0 : Garden.example(false).flowers) : store.garden.flowers
        let failed = c.isPreview ? c.previewState == .failed : store.error && !store.ready
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        let wide = w > 1.65*h
        let room = w >= 74 && h >= 48
        let flower = min(h*0.57,w*0.32)
        HStack(spacing:wide ? 4 : 1) {
            if (wide || tiny) && !loading && !failed && (w >= 42 || count < 100) {
                Plant(stage:3,id:0).frame(width:flower,height:flower)
            }
            VStack(spacing:0) {
                if failed || loading {
                    Text(failed ? "Retry" : (tiny ? "Wait" : "Loading"))
                        .font(rounded(room ? 14 : 10))
                } else {
                    Text(String(count)).font(rounded(max(11,min(h*(tiny ? 0.51 : 0.45),w*(tiny && count < 100 ? 0.31 : 0.255))))).monospacedDigit()
                    if !tiny { Text("Flowers").font(rounded(room ? 12 : 10)).foregroundStyle(honey) }
                }
            }
        }
        .foregroundStyle(milk).lineLimit(1)
        .frame(width:w,height:h)
        .background(Felt(color:c.isPopupOpen ? Color(felt:0x794576) : c.isHovered ? Color(felt:0x247569) : pine,radius:min(15,h*0.3),inset:tiny ? 1.5 : 2.5))
        .scaleEffect(c.isPressed ? 0.91 : 0.98)
        .tileValue(failed ? "Retry" : loading ? "Loading garden" : "\(count) flowers")
    }
}

struct GardenPopup: View {
    let c: PopupContext
    @ObservedObject var store = PatchStore.shared
    @State private var hover: Int?
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    var g: Garden {
        if !c.isPreview { return store.garden }
        if c.previewState == .empty { return Garden() }
        var sample = Garden.example(c.previewExample == "Practice")
        if c.previewExample == "Full bloom" { sample.growth = Array(repeating:3,count:144) }
        return sample
    }
    var body: some View {
        let model = g
        let ready = c.isPreview ? c.previewState != .loading && c.previewState != .failed : store.ready
        let failed = c.isPreview ? c.previewState == .failed : store.error
        VStack(spacing:8) {
            HStack(spacing:9) {
                Plant(stage:3,id:0).frame(width:38,height:38)
                Text("Times Garden").font(rounded(24))
                Spacer()
                if ready { Text("\(model.flowers) / 144 flowers").font(rounded(16)).foregroundStyle(honey) }
            }.frame(height:40)
            if !ready || failed {
                Spacer()
                Plant(stage:1,id:1).frame(width:96,height:96)
                Text(failed ? (ready ? "Progress couldn’t be saved" : "Couldn’t load the garden") : "Gathering seeds…").font(rounded(21))
                if failed {
                    Button("Try again") {
                        if store.ready { store.save() } else { Task { await store.load() } }
                    }.padding(14).foregroundStyle(pine).background(Felt(color:honey))
                }
                Spacer()
            } else {
                HStack(spacing:10) {
                    ForEach([false,true],id:\.self) { practice in
                        let active = practice == model.practicing
                        Button {
                            hover = nil
                            store.garden.practicing = practice
                            store.save()
                            focused = true
                        } label: {
                            Label(practice ? "Practice" : "Garden",systemImage: practice ? "multiply.circle.fill" : "leaf.fill")
                                .frame(maxWidth:.infinity).frame(height:43)
                                .foregroundStyle(active ? pine : milk)
                                .background(Felt(color:active ? honey : Color(felt:0x286961)))
                                .contentShape(Rectangle())
                        }
                    }
                }
                if model.practicing { quiz(model) } else { board(model) }
            }
        }
        .font(rounded(17)).foregroundStyle(milk).buttonStyle(.plain)
        .padding(20).frame(width:c.size.width,height:c.size.height)
        .background(Felt(color:pine,radius:19,inset:8))
        .focusable().focusEffectDisabled().focused($focused)
        .onAppear { focused = true }
        .onKeyPress(phases:.down) { p in
            guard ready, !failed, model.practicing, p.modifiers.intersection([.command,.control,.option]).isEmpty else { return .ignored }
            if p.key == .return || p.characters == "\u{3}" { press("enter") }
            else if p.key == .delete || p.characters == "\u{7f}" { press("erase") }
            else if p.characters.count == 1 && "0123456789".contains(p.characters) { press(p.characters) }
            else { return .ignored }
            return .handled
        }
    }
    @ViewBuilder func board(_ model: Garden) -> some View {
        VStack(spacing:0) {
            ForEach(-1..<12,id:\.self) { row in
                HStack(spacing:0) {
                    ForEach(-1..<12,id:\.self) { col in
                        let i = row*12+col
                        if col == -1 || row == -1 {
                            Text(row == col ? "×" : String(max(row,col)+1))
                                .font(rounded(14)).foregroundStyle(honey).frame(width:34,height:30)
                        } else {
                            Plant(stage:model.growth[i],id:i)
                                .frame(width:26,height:26)
                                .scaleEffect(hover == i ? 1.12 : 1)
                                .animation(reduced ? nil : .easeOut(duration:0.18),value:hover == i)
                                .frame(width:34,height:30)
                                .background(hover == i ? milk.opacity(0.23) : .clear,in:RoundedRectangle(cornerRadius:8))
                                .contentShape(Rectangle())
                                .onHover { inside in
                                    if inside { hover = i } else if hover == i { hover = nil }
                                }
                                .accessibilityLabel("\(row+1) times \(col+1) equals \((row+1)*(col+1))")
                        }
                    }
                }.background(row >= 0 && row.isMultiple(of:2) ? Color.black.opacity(0.09) : .clear,in:Capsule())
            }
        }.frame(maxWidth:.infinity).frame(height:406).background(Felt(color:Color(felt:0x296954)))
        HStack(spacing:10) {
            if let i = hover {
                let x = i / 12 + 1
                let y = i % 12 + 1
                Plant(stage:model.growth[i],id:i).frame(width:30,height:30)
                Text("\(x) × \(y) = \(x*y)").font(rounded(21))
                Text("·  \(model.growth[i]) of 3 correct")
            } else {
                Text(model.flowers == 144 ? "Every flower has bloomed!" : "Hover to see a fact · 3 correct to bloom")
            }
        }.font(rounded(15)).frame(maxWidth:.infinity).frame(height:43).foregroundStyle(pine).background(Felt(color:milk))
    }

    func press(_ key: String) {
        focused = true
        if !reduced && key == "enter" && !store.garden.checked && store.garden.correct {
            withAnimation(.easeInOut(duration:0.72)) { store.garden.input(key) }
        } else { store.garden.input(key) }
        store.save()
    }
    @ViewBuilder func quiz(_ m: Garden) -> some View {
        let stage = m.growth[m.index]
        VStack(spacing:8) {
            HStack(spacing:14) {
                Plant(stage:stage,id:m.index,open:stage == 3 ? 1 : 0).frame(width:74,height:74)
                Text(m.equation + " =").font(rounded(40))
                Text(m.digits.isEmpty ? "?" : m.digits).font(rounded(36))
                    .frame(width:100,height:60).foregroundStyle(pine).background(Felt(color:milk))
            }
            Text(m.checked ? (m.correct ? (stage == 3 ? "Correct! In full bloom" : "Correct! Your plant grew") : "Keep trying!  \(m.equation) = \(m.product)") : "Type or tap your answer  ·  \(stage) of 3 correct")
                .foregroundStyle(honey)
        }.frame(maxWidth:.infinity).frame(height:143).background(Felt(color:Color(felt:0x296954)))
        VStack(spacing:10) {
            ForEach(0..<4,id:\.self) { row in
                HStack(spacing:10) {
                    ForEach(0..<3,id:\.self) { col in
                        let k = ["1","2","3","4","5","6","7","8","9","erase","0","enter"][row*3+col]
                        Button { press(k) } label: {
                            Group {
                                if k == "erase" { Image(systemName:"delete.left").accessibilityLabel("Erase") }
                                else if k == "enter" { Text(m.checked ? "Next" : "Check").font(rounded(21)) }
                                else { Text(k) }
                            }.font(rounded(27)).foregroundStyle(pine)
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background(Felt(color:k == "enter" ? honey : milk))
                            .contentShape(Rectangle())
                        }.disabled(k == "enter" ? m.digits.isEmpty : m.checked)
                    }
                }
            }
        }.frame(height:294)
    }
}
