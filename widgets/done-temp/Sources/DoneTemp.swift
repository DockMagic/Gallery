import SwiftUI
import DockMagicKit

struct DoneTemp: DockWidget {
    let id = "done-temp"
    let name = "Done Temp"
    let symbol = "thermometer.medium"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Whole cuts"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:570,height:456)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Guide(c:c) }
}

func demo(_ example: String?) -> Settings {
    example == "Whole cuts" ? Settings(food:"cuts",reading:"63") : Settings(food:"poultry",fahrenheit:true,reading:"149")
}

struct Face: View {
    let c: TileContext
    @ObservedObject var model = Kitchen.shared
    var body: some View {
        let loading = c.isPreview ? c.previewState == .loading : !model.ready && !model.failed
        let error = c.isPreview ? c.previewState == .failed : model.failed
        let s = c.isPreview ? (c.previewState == .empty || loading || error ? Settings() : demo(c.previewExample)) : model.state
        let h = c.size.height
        let side = c.edge != .bottom
        let full = c.tier == .full
        let glyph = c.tier == .glyph
        let title = error ? "Retry" : loading ? "Wait" : "Pin food"
        let layout = side ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:3))
        layout {
            let d = side ? h*(full ? 0.39 : glyph ? 0.41 : 0.46) : h*0.92
            Probe(s:s).frame(width:d*0.69,height:d)
            VStack(spacing:0) {
                if s.pin != nil {
                    Text(s.target).font(.system(size:h*(side ? (glyph ? 0.45 : full ? 0.31 : 0.41) : 0.45),weight:.bold,design:.rounded)).fontWidth(side && glyph ? .condensed : .standard)
                    if full || (!side && !glyph) {
                        Text(error ? "Unsaved" : s.pin?.name ?? "").font(.system(size:max(10,h*(side ? 0.17 : 0.23)),weight:.semibold)).foregroundStyle(brass)
                    }
                } else {
                    Text(side && glyph && !loading && !error ? "Pin" : title).font(.system(size:max(10,min(15,h*0.27)),weight:.semibold))
                }
            }.lineLimit(1).minimumScaleFactor(0.83)
        }.foregroundStyle(ivory).padding(.horizontal,side ? (glyph ? 1 : 4) : 5)
        .frame(width:c.size.width,height:h)
        .background(enamel.brightness(c.isPressed ? -0.09 : c.isHovered ? 0.1 : 0))
        .clipShape(RoundedRectangle(cornerRadius:h*0.19))
        .overlay(RoundedRectangle(cornerRadius:h*0.19).strokeBorder(brass.opacity(c.isPopupOpen ? 1 : 0.42),lineWidth:c.isPopupOpen ? 2 : 1))
        .tileValue(s.pin.map { $0.name + " " + s.target } ?? title)
        .task { if !c.isPreview { await model.load() } }
    }
}

struct Guide: View {
    let c: PopupContext
    @ObservedObject var model = Kitchen.shared
    func change(_ edit: (inout Settings)->Void) {
        var next = model.state
        edit(&next)
        model.update(next)
    }
    func feedback(_ s: Settings) -> String {
        switch s.result {
        case .empty: s.pin == nil ? "Choose a food to check a reading." : "Measure the thickest part."
        case .invalid: s.f ? "Enter −58 to 572°F, up to 2 decimals." : "Enter −50 to 300°C, up to 2 decimals."
        case .low: "Below target. Keep cooking."
        case .reached: "Target reached."
        case .rest: "Target reached. Rest for 3 minutes."
        }
    }
    var body: some View {
        let loading = c.isPreview ? c.previewState == .loading : !model.ready && !model.failed
        let failed = c.isPreview ? c.previewState == .failed : model.failed
        let blocked = loading || (failed && (c.isPreview || !model.ready))
        let s = c.isPreview ? (c.previewState == .empty || blocked ? Settings() : demo(c.previewExample)) : model.state
        VStack(spacing:12) {
            HStack {
                Text("Done Temp").font(.system(size:24,weight:.bold,design:.serif))
                Spacer()
                if failed {
                    Text(blocked ? "Couldn’t read settings" : "Changes unsaved")
                    Button("Retry") {
                        if model.ready { model.update(model.state) }
                        else { Task { await model.load() } }
                    }
                } else if loading { Text("Reading settings…") }
                Picker("Units",selection:Binding(get:{s.f},set:{ v in change { $0.changeUnit(v) } })) {
                    Text("°C").tag(false)
                    Text("°F").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width:100).disabled(blocked)
            }
            HStack(spacing:20) {
                ZStack(alignment:.bottomTrailing) {
                    Probe(s:s,large:true).frame(width:220,height:278)
                    VStack(spacing:5) {
                        Text(s.pin?.name ?? "Choose a food").font(.system(size:17,weight:.bold,design:.serif))
                        Text(s.pin == nil ? "Select a row to pin it" : s.target + (s.pin == .cuts ? " · Rest 3 min" : " minimum"))
                            .font(.system(size:14,weight:.semibold)).foregroundStyle(brass)
                    }.frame(width:152).padding(.bottom,11)
                }
                rows(s,blocked)
            }
            input(s,blocked)
            Text("USDA minimum internal temperatures").font(.system(size:11)).opacity(0.8)
        }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(ivory).background(enamel)
        .task { if !c.isPreview { await model.load() } }
    }
    func rows(_ s: Settings,_ blocked: Bool) -> some View {
                VStack(spacing:4) {
                    ForEach(Food.allCases,id:\.self) { food in
                        let active = s.pin == food
                        Button {
                            change { $0.choose(active ? nil : food) }
                        } label: {
                            HStack(spacing:8) {
                                Image(systemName:active ? "pin.fill" : "pin").frame(width:15)
                                VStack(alignment:.leading,spacing:1) {
                                    Text(food.name).font(.system(size:14,weight:.semibold))
                                    Text(food.detail).font(.system(size:11)).opacity(0.86)
                                }
                                Spacer(minLength:0)
                                Text(String(food.degrees(s.f))+s.unit).font(.system(size:16,weight:.bold,design:.rounded))
                            }.padding(.horizontal,10).frame(height:43)
                            .foregroundStyle(active ? enamel : ivory)
                            .background(active ? ivory : Color.white.opacity(0.075),in:RoundedRectangle(cornerRadius:9))
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain).disabled(blocked)
                        .accessibilityHint(active ? "Unpin this food" : "Pin this food")
                    }
                }
    }
    func input(_ s: Settings,_ blocked: Bool) -> some View {
            let good = s.result == .reached || s.result == .rest
            let low = s.result == .low
            let panel = good ? Color(red:0.09,green:0.42,blue:0.25) : low ? Color(red:0.60,green:0.27,blue:0.045) : Color.white.opacity(0.08)
            return HStack(spacing:10) {
                Text("Your reading").fontWeight(.semibold)
                HStack {
                    TextField("Temp",text:Binding(get:{s.raw},set:{ v in change { $0.reading = v } }))
                        .textFieldStyle(.plain).multilineTextAlignment(.trailing).lineLimit(1)
                        .disabled(s.pin == nil || blocked)
                    Text(s.unit)
                }.padding(8).frame(width:112).background(.black.opacity(0.25),in:RoundedRectangle(cornerRadius:8))
                if good || low {
                    Image(systemName:good ? "checkmark.circle.fill" : "flame.fill")
                        .font(.system(size:18)).foregroundStyle(good ? Color.white : brass)
                }
                Text(feedback(s)).font(.system(size:13,weight:.semibold)).foregroundStyle(good || low ? .white : brass)
                Spacer(minLength:0)
            }.padding(10).background(panel,in:RoundedRectangle(cornerRadius:12))
    }
}
