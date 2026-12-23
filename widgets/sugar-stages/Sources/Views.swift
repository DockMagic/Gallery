import SwiftUI
import DockMagicKit

struct SugarTile:View {
    let c:TileContext
    @ObservedObject var pantry = Pantry.shared
    var body:some View {
        let k = c.isPreview ? Kitchen.sample(c.previewState,c.previewExample):pantry.kitchen
        let r = k.recipe
        let title = r.target?.rawValue ?? "Sugar"
        let detail = r.target.map { r.valid ? r.range($0):"Altitude" } ?? k.hint
        let w = c.size.width, h = c.size.height
        let side = c.edge != .bottom
        let stacked = side && h >= 43
        let outline = c.isPressed ? cream:c.isPopupOpen ? water:c.isHovered ? peach:peach.opacity(0.52)
        ZStack {
            RoundedRectangle(cornerRadius:min(h*0.22,16)).fill(enamel)
                .overlay(RoundedRectangle(cornerRadius:min(h*0.22,16)).fill(cream.opacity(c.isPressed ? 0.23:c.isHovered ? 0.1:0)))
                .overlay(RoundedRectangle(cornerRadius:min(h*0.22,16)).strokeBorder(outline,lineWidth:c.isPopupOpen ? 2:1))
            if side && !stacked {
                let micro = h < 30
                let short = r.target != nil && r.valid ? String(detail.dropLast()) : (micro && k.status == .failed ? "Retry" : detail)
                let size = min(12,max(10,h*0.32))
                VStack(spacing:0) {
                    if !micro { Experiment(r:r).frame(height:h-21) }
                    HStack(spacing:0) {
                        if micro { Experiment(r:r).frame(width:9,height:11) }
                        Text(title).font(.system(size:size,weight:.bold).width(.compressed))
                            .lineLimit(1).minimumScaleFactor(0.85)
                            .frame(width:micro ? 42:nil)
                            .scaleEffect(x:micro ? (w-11)/42:1,y:1)
                            .frame(width:micro ? w-11:nil)
                    }.frame(height:10)
                    Text(short).font(.system(size:size,weight:.semibold).width(.compressed))
                        .foregroundStyle(peach).lineLimit(1).minimumScaleFactor(0.76).frame(height:10)
                }.padding(.horizontal,1)
            } else if stacked {
                VStack(spacing:0) {
                    Experiment(r:r).frame(height:h*0.42)
                    label(title,k.busy ? 11:min(h*0.21,22),cream)
                    label(detail,min(h*0.185,19),peach)
                }.padding(.horizontal,4)
            } else {
                HStack(spacing:3) {
                    Experiment(r:r).frame(width:min(h*0.8,w*0.34),height:h-5)
                    VStack(spacing:0) {
                        if h>=60 && r.target != nil {
                            label(k.status == .unsaved ? "Unsaved":"Sugar Stages",min(15,h*0.17),water)
                        }
                        label(title,k.busy ? 12:max(11,min(h*0.33,w*0.108)),cream)
                        label(detail,k.busy ? 11:max(10,min(h*0.26,w*0.095)),peach)
                    }.frame(maxWidth:.infinity)
                }.padding(.horizontal,5)
            }
        }.foregroundStyle(cream).frame(width:w,height:h)
            .tileValue("Sugar Stages, "+title+" "+detail)
    }
    func label(_ s:String,_ size:CGFloat,_ color:Color)->some View {
        Text(s).font(.system(size:size,weight:.bold,design:.rounded)).monospacedDigit()
            .foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.62)
    }
}

struct Press:ButtonStyle {
    var selected = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.foregroundStyle(selected ? pigment(0x342016):cream)
            .background {
                RoundedRectangle(cornerRadius:10).fill(selected ?
                    LinearGradient(colors:[cream,peach],startPoint:.top,endPoint:.bottom):
                    LinearGradient(colors:[.white.opacity(0.09),.white.opacity(0.025)],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(peach.opacity(selected ? 1:0.32)))
                    .shadow(color:.black.opacity(0.2),radius:2,y:2)
            }.opacity(configuration.isPressed ? 0.7:1)
    }
}

struct SugarPanel:View {
    let c:PopupContext
    @ObservedObject var pantry = Pantry.shared
    @State private var clearing = false
    var k:Kitchen { c.isPreview ? Kitchen.sample(c.previewState,c.previewExample):pantry.kitchen }
    var r:Recipe { k.recipe }
    func change(_ body:(inout Recipe)->Void) {
        guard !c.isPreview else { return }
        var updated = r
        body(&updated)
        if updated != r { pantry.update(updated) }
        clearing = false
    }
    var body:some View {
        VStack(spacing:10) {
            HStack(spacing:8) {
                Text("Sugar Stages").font(.system(size:25,weight:.bold,design:.serif))
                Spacer()
                Text("Altitude").foregroundStyle(water)
                HStack {
                    TextField("0",text:Binding(get:{r.metres},set:{ value in change { $0.metres = String(value.prefix(256)) } }))
                        .textFieldStyle(.plain).multilineTextAlignment(.trailing).frame(width:66)
                    Text("m").foregroundStyle(peach)
                }.padding(8).background(.black.opacity(0.24),in:RoundedRectangle(cornerRadius:9))
                    .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(r.valid ? water.opacity(0.45):peach))
                ForEach([false,true],id:\.self) { f in
                    Button { change { $0.fahrenheit = f } } label:{
                        Text(f ? "°F":"°C").frame(width:38,height:32)
                    }.buttonStyle(Press(selected:r.fahrenheit == f))
                }
            }.disabled(k.busy)
            HStack(spacing:16) {
                VStack(spacing:6) {
                    Text(k.busy ? "Sugar guide":r.reading.map { "\(r.degrees($0))"+r.unit } ?? "Drag to test")
                        .font(.system(size:r.reading == nil ? 21:28,weight:.bold,design:.rounded)).monospacedDigit().frame(height:34)
                    Text(r.reading == nil ? "Cold water test":r.matches.isEmpty ? "Between stages":r.matches.map(\.rawValue).joined(separator:" / "))
                        .foregroundStyle(peach).font(.system(size:14,weight:.semibold))
                    Experiment(r:r).frame(width:185,height:222).contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance:0).onChanged { v in
                            change { $0.drag(Double(165-v.location.y)/118.4) }
                        })
                    HStack(spacing:6) {
                        Text("\(r.degrees(106))°")
                        GeometryReader { geo in
                        ZStack(alignment:.topLeading) {
                            Capsule().fill(LinearGradient(colors:[water,peach],startPoint:.leading,endPoint:.trailing)).frame(height:6).offset(y:9)
                            Circle().fill(LinearGradient(colors:[cream,peach],startPoint:.top,endPoint:.bottom)).frame(width:18,height:18)
                                .offset(x:(geo.size.width-18)*CGFloat(((r.reading ?? 106)-106)/48),y:3)
                        }
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance:0).onChanged { v in
                            change { $0.drag(Double((v.location.x-9)/max(1,geo.size.width-18))) }
                        })
                    }.frame(height:24)
                    Text("\(r.degrees(154))°")
                    }.font(.system(size:12,weight:.bold)).monospacedDigit()

                    Text(k.busy ? "Sea level ranges":"Drag the scale to test").font(.system(size:12)).foregroundStyle(water)
                }.frame(width:185).disabled(k.busy)
                VStack(spacing:5) {
                    ForEach(Stage.allCases,id:\.self) { stage in
                        let chosen = r.target == stage
                        Button { change { $0.select(stage) } } label:{
                            VStack(alignment:.leading,spacing:3) {
                                HStack(spacing:5) {
                                    if chosen { Image(systemName:"checkmark.circle.fill") }
                                    Text(stage.rawValue).font(.system(size:15,weight:.bold))
                                    Text("· "+stage.info.food).font(.system(size:12)).lineLimit(1)
                                    Spacer(minLength:1)
                                    Text(r.range(stage)).monospacedDigit().foregroundStyle(chosen ? pigment(0x522409):peach)
                                }
                                Text(stage.info.test).font(.system(size:12)).foregroundStyle(chosen ? pigment(0x47240e):water)
                            }.padding(.horizontal,11).frame(height:54).contentShape(Rectangle())
                        }.buttonStyle(Press(selected:chosen))
                    }
                }.disabled(k.busy)
            }
            HStack {
                switch k.status {
                case .failed,.unsaved:
                    Text(k.status == .failed ? "Couldn’t load your settings.":"Settings haven’t been saved.")
                    Spacer()
                    Button("Try again") { if k.busy { pantry.load() } else { pantry.update(r) } }.buttonStyle(.plain)
                case .loading: Text("Loading your settings…")
                case .ready:
                    if clearing {
                        Text("Clear the target and test reading?")
                        Spacer()
                        Button("Cancel"){ clearing = false }.buttonStyle(.plain)
                        Button("Clear"){ change { $0.select(nil) } }.buttonStyle(.plain)
                    } else {
                        Text(!r.valid ? "Use whole metres from −500 to 9000. Showing sea level.":r.target == nil ? "Choose a stage to pin its range to the Dock.":"Dock target · "+(r.target?.rawValue ?? ""))
                        Spacer()
                        if r.target != nil || r.reading != nil {
                            Button { clearing = true } label:{ Text("Clear").padding(.horizontal,12).frame(height:28) }.buttonStyle(Press())
                        }
                    }
                }
            }.frame(height:30).foregroundStyle(peach)
        }.font(.system(size:13,weight:.semibold)).foregroundStyle(cream)
            .padding(16).frame(width:c.size.width,height:c.size.height).background(enamel)
    }
}
