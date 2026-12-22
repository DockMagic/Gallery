import DockMagicKit
import SwiftUI

struct CandleFocus: DockWidget {
    let id = "candle-focus"
    let name = "Candle Focus"
    let symbol = "flame.fill"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var previewExamples: [String] { ["Finished"] }
    var previewStates: [PreviewState] { [.empty] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:450,height:452)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { CandleFocusTile(c:c) }
    func popup(_ c: PopupContext) -> some View { CandleFocusPopup(c:c) }
}

struct CandleFocusTile: View {
    let c: TileContext
    @ObservedObject var model = Hearth.shared
    var body: some View {
        let s = c.isPreview ? (c.previewState == .empty ? Session() : c.previewExample == "Finished" ? Session(minutes:25,elapsed:1500,log:Session.example.log) : .example) : model.state
        let w = c.size.width
        let h = c.size.height
        let a = w*0.46
        let shape = RoundedRectangle(cornerRadius:min(14,h*0.23))
        HStack(spacing:0) {
            ZStack {
                if s.running {
                    DMAnimation(c,fps:9) { t in Painting(s:s,time:t,small:true) }
                } else { Painting(s:s,time:0,small:true) }
            }
            .frame(width:a,height:h*0.94)
            .tileAction("wick",label:s.action)
            VStack(spacing:0) {
                Text("\((s.left+59)/60)").font(.system(size:min(w*0.33,h*(c.tier == .glyph ? 0.58 : 0.49)),weight:.semibold,design:.serif)).monospacedDigit()
                    .minimumScaleFactor(0.45)
                if c.tier != .glyph {
                    Text("min").font(.system(size:max(10,min(w*0.15,h*0.20)),weight:.medium)).foregroundStyle(gold)
                }
            }.frame(width:w-a-4)
            Spacer(minLength:0)
        }
        .foregroundStyle(ivory)
        .frame(width:w,height:h)
        .background(LinearGradient(colors:[Color(umber:0x522b16),dusk],startPoint:.leading,endPoint:.trailing))
        .clipShape(shape)
        .overlay(shape.fill(.black.opacity(c.isPressed ? 0.3:0)))
        .overlay(shape.strokeBorder(gold.opacity(c.isPopupOpen ? 1:c.isHovered ? 0.72:0.19),lineWidth:c.isPopupOpen ? 2:1))
        .tileValue("\((s.left+59)/60) minutes left")
    }
}

struct CandleFocusPopup: View {
    let c: PopupContext
    @ObservedObject var model = Hearth.shared
    var body: some View {
        let s = c.isPreview ? (c.previewState == .empty ? Session() : c.previewExample == "Finished" ? Session(minutes:25,elapsed:1500,log:Session.example.log) : .example) : model.state
        VStack(spacing:0) {
            ZStack(alignment:.topLeading) {
                DMResources.image("Umber.png")?.resizable().frame(width:450,height:260)
                if s.running {
                    Ellipse().fill(RadialGradient(colors:[gold.opacity(0.28),.clear],center:.center,startRadius:0,endRadius:110))
                        .frame(width:220,height:54).offset(y:185).blendMode(.screen)
                }
                Group {
                    if s.running {
                        DMAnimation(c,fps:12) { t in Painting(s:s,time:t) }
                    } else { Painting(s:s,time:0) }
                }.frame(width:220,height:240)
                VStack(alignment:.leading,spacing:10) {
                    Text("Candle Focus").font(.system(size:22,weight:.medium,design:.serif)).foregroundStyle(gold)
                    TextField("",text:Binding(get:{ c.isPreview ? s.title:model.state.title },set:{model.state.title = String($0.prefix(120)); model.save()}),prompt:Text("What’s your focus?").foregroundColor(ivory.opacity(0.66)))
                        .textFieldStyle(.plain).font(.system(size:14)).padding(.vertical,6)
                        .overlay(alignment:.bottom){ Rectangle().fill(gold.opacity(0.36)).frame(height:1) }
                    Text(s.clock).font(.system(size:54,weight:.medium,design:.serif)).monospacedDigit()
                    HStack(spacing:10) {
                        Button { model.toggle() } label:{
                            Label(s.action,systemImage:s.running ? "pause.fill":"flame.fill")
                                .font(.system(size:14,weight:.semibold)).frame(maxWidth:.infinity).frame(height:36)
                                .background(gold,in:Capsule()).foregroundStyle(dusk)
                        }
                        Button { model.reset() } label:{
                            Image(systemName:"arrow.counterclockwise").frame(width:34,height:34).background(ivory.opacity(0.1),in:Circle())
                        }.help("Reset timer").accessibilityLabel("Reset timer").disabled(!s.running && s.elapsed == 0)
                    }
                    Text(model.warning.isEmpty ? (s.done ? "Candle finished" : s.running ? "Burning · \(s.minutes) min" : s.elapsed > 0 ? "Paused" : "Ready to light") : model.warning)
                        .font(.system(size:12)).foregroundStyle(gold)
                }.frame(width:208,alignment:.leading).offset(x:216,y:23)
            }.frame(width:402,height:260,alignment:.top)
            HStack(spacing:10) {
                Text("\(s.minutes) min").monospacedDigit().frame(width:49,alignment:.leading)
                Slider(value:Binding(get:{ Double(s.minutes) },set:{ value in
                    model.state.reset()
                    model.state.minutes = Int(value.rounded())
                    model.save()
                }),in:1...99,step:1).accessibilityLabel("Duration in minutes")
                    .disabled(s.running || (s.elapsed>0 && !s.done))
                Toggle("Soft crackle",isOn:Binding(get:{model.sound},set:{model.sound=$0;model.updateSound()}))
                    .toggleStyle(.switch).controlSize(.small).padding(.leading,14)
            }.frame(height:34)
            Rectangle().fill(gold.opacity(0.22)).frame(height:1).padding(.vertical,11)
            HStack {
                Text("Finished candles").font(.system(size:17,weight:.medium,design:.serif))
                Spacer()
                if !s.log.isEmpty {
                    Button("Clear"){model.state.log=[];model.save()}.foregroundStyle(gold).font(.system(size:12))
                }
            }.padding(.bottom,7)
            if s.log.isEmpty {
                Label("Your last three candles will appear here.",systemImage:"sparkles")
                    .foregroundStyle(ivory.opacity(0.72)).frame(height:64)
            }
            ForEach(s.log.indices,id:\.self) { i in
                let entry = s.log[i]
                HStack {
                    Image(systemName:"flame.fill").foregroundStyle(gold).font(.caption)
                    Text(entry.title).lineLimit(1)
                    Spacer()
                    Text(entry.stamp).foregroundStyle(ivory.opacity(0.7)).fixedSize()
                    Text("\(entry.minutes) min").frame(width:55,alignment:.trailing).foregroundStyle(gold)
                }.monospacedDigit().frame(height:26)
            }
            Spacer(minLength:0)
        }.padding(.horizontal,24).frame(width:450,height:452)
        .font(.system(size:13)).buttonStyle(.plain).foregroundStyle(ivory).tint(gold).background(dusk).environment(\.colorScheme,.dark)
    }
}
