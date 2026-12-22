import DockMagicKit
import SwiftUI

struct ContrastSpecs: DockWidget {
    let id = "contrast-specs"
    let name = "Contrast Specs"
    let symbol = "eyeglasses"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let s = CGSize(width:440,height:510)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewExamples:[String] { ["Low contrast","Editing","Blur","Picker","Maximum"] }
    func tile(_ c: TileContext) -> some View { SpecsTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Exam(c:c) }
}

func example(_ name:String?)->Pair {
    switch name {
    case "Low contrast": Pair(ink:"#DA6047")
    case "Maximum": Pair(ink:"#000",paper:"#fff")
    case "Editing": Pair(ink:"")
    default: Pair()
    }
}
func number(_ v:Double,_ decimals:Int = 2)->String {
    String(format:"%.*f",decimals,floor(v*pow(10,Double(decimals)))/pow(10,Double(decimals)))
}

struct SpecsTile:View {
    let c:TileContext
    @ObservedObject var model = Specs.shared
    var body:some View {
        let p = c.isPreview ? example(c.previewExample) : model.pair
        let w = c.size.width, h = c.size.height
        let tiny = h < 30 || w < 46
        let active = c.isPopupOpen
        let radius = min(h*0.23,15)
        VStack(spacing:0) {
            if !tiny && h >= 51 && p.valid {
                HStack(spacing:0) {
                    p.fg.color()
                    p.bg.color()
                }.frame(height:h*0.13)
            }
            Text(p.valid ? number(p.ratio,w >= 66 ? 2 : 1) + (w >= 92 ? ":1" : "") : "Edit")
                .font(.system(size:max(11,min(h*0.43,w*0.28)),weight:.heavy,design:.rounded))
                .minimumScaleFactor(0.85)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .padding(.horizontal,4)
            if !tiny {
                Text(p.valid ? Pair.grade(p.ratio) : "Colour")
                    .font(.system(size:max(10,min(15,h*0.23)),weight:.bold))
                    .foregroundStyle(active ? Color.black : .white)
                    .frame(maxWidth:.infinity)
                    .padding(.bottom,h < 36 ? 1 : 2)
                    .background(active ? Color.white : .black)
            }
        }
        .foregroundStyle(active ? Color.white : .black)
        .background(active ? Color.black : .white)
        .clipShape(RoundedRectangle(cornerRadius:radius))
        .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(.gray.opacity(0.6)))
        .padding(c.isHovered ? 1 : 2)
        .scaleEffect(c.isPressed ? 0.91 : 1)
        .tileValue(p.valid ? number(p.ratio)+" to one, "+Pair.grade(p.ratio) : "Edit colours")
    }
}

struct Exam:View {
    let c:PopupContext
    @ObservedObject var model = Specs.shared
    @State private var lens = Lens.clear
    @State private var picking:Bool?
    @State private var fix:RGB?
    @Environment(\.accessibilityReduceMotion) var reduced
    var p:Pair { c.isPreview ? example(c.previewExample) : model.pair }
    var mode:Lens { c.isPreview && c.previewExample == "Blur" ? .blur : lens }
    func field(_ ink:Bool)->some View {
        let key:WritableKeyPath<Pair,String> = ink ? \.ink : \.paper
        let value = p[keyPath:key]
        let title = ink ? "Text" : "Background"
        return VStack(alignment:.leading,spacing:5) {
            Text(title).font(.system(size:12,weight:.semibold))
            HStack(spacing:8) {
                Button { picking = picking == ink ? nil : ink } label:{
                    RoundedRectangle(cornerRadius:6).fill((RGB(value) ?? RGB(255,255,255)).color())
                        .frame(width:32,height:30)
                        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(.gray))
                        .overlay { if RGB(value) == nil {Image(systemName:"exclamationmark")} }
                }.accessibilityLabel("Pick "+title.lowercased()+" colour")
                TextField("#RRGGBB",text:Binding(get:{value},set:{ s in
                    var next = p
                    next[keyPath:key] = String(s.trimmingCharacters(in:.whitespacesAndNewlines).prefix(32))
                    model.edit(next)
                })).textFieldStyle(.plain).font(.system(size:15,weight:.medium,design:.monospaced))
                Button { Task { try? await DM.copy(value) } } label:{Image(systemName:"doc.on.doc").frame(width:22,height:26)}
                    .accessibilityLabel("Copy "+title.lowercased()+" colour").disabled(RGB(value)==nil)
            }.padding(5).overlay(RoundedRectangle(cornerRadius:9).strokeBorder(RGB(value)==nil ? Color.red : Color.black.opacity(0.25)))
        }
    }
    func picker(_ ink:Bool)->some View {
        let rgb = ink ? p.fg : p.bg
        return VStack(spacing:10) {
            HStack {
                Text(ink ? "Text colour" : "Background colour").bold()
                Spacer()
                Button("Done"){ picking = nil }.bold()
            }
            ForEach(0..<3,id:\.self) { i in
                let key = [\RGB.r,\RGB.g,\RGB.b][i]
                HStack {
                    Text(["Red","Green","Blue"][i]).frame(width:48,alignment:.leading)
                    Slider(value:Binding(get:{Double(rgb[keyPath:key])},set:{v in
                        var next = p
                        var col = ink ? next.fg : next.bg
                        col[keyPath:key] = Int(v)
                        if ink {next.ink=col.hex} else {next.paper=col.hex}
                        model.edit(next)
                    }),in:0...255,step:1).tint(.black)
                    Text(String(rgb[keyPath:key])).monospacedDigit().frame(width:32)
                }
            }
        }.padding(18).background(Color(white:0.94),in:RoundedRectangle(cornerRadius:14))
    }
    func glass(_ chart:Bool)->some View {
        ZStack {
            Circle().fill(LinearGradient(colors:[.black,.gray,.white,.gray,.black,.white,.gray,.black],startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(Circle().strokeBorder(.black,lineWidth:1))
            Circle().fill(p.bg.color(mode)).padding(7)
                .overlay(Circle().strokeBorder(.black,lineWidth:2).padding(6))
            VStack(spacing:2) {
                if chart {
                    Text("E").font(.system(size:48,weight:.black))
                    Text("F  P").font(.system(size:26,weight:.heavy))
                    Text("T  O  Z").font(.system(size:17,weight:.bold))
                    Text("L  P  E  D").font(.system(size:12,weight:.semibold))
                } else {
                    Text("Aa").font(.system(size:48,weight:.bold,design:.serif))
                    Text("Clear skies").font(.system(size:18,weight:.bold))
                    Text("over the hills").font(.system(size:14))
                }
            }.foregroundStyle(p.fg.color(mode)).modifier(SoftFocus(enabled:mode == .blur))
        }.frame(width:168,height:168)
        .shadow(color:.black.opacity(0.16),radius:3,y:3)
        .overlay(alignment:.top) {
            Circle().fill(.black).frame(width:10,height:10).overlay(Circle().fill(.white).frame(width:4,height:4)).offset(y:-2)
        }
        .id(mode)
        .transition(.asymmetric(insertion:.modifier(active:Swing(angle:chart ? 14 : -14),identity:Swing(angle:0)),removal:.opacity))
    }
    func verdict(_ title:String,_ threshold:Double)->some View {
        HStack(spacing:6) {
            Text(title)
            Text(number(threshold,1)+":1").foregroundStyle(.secondary)
            Spacer()
            Text(!p.valid ? "—" : p.ratio >= threshold ? "✓ Pass" : "× Fail").bold()
        }.font(.system(size:13))
    }
    var body:some View {
        VStack(spacing:12) {
            HStack {
                Image(systemName:"eyeglasses").font(.title)
                Text("Contrast Specs").font(.system(size:20,weight:.bold))
                Spacer()
                Text("WCAG 2.2   /   AA").font(.system(size:11,weight:.bold,design:.monospaced))
            }
            HStack(alignment:.bottom,spacing:9) {
                field(true)
                Button { model.edit(Pair(ink:p.paper,paper:p.ink)); picking=nil } label:{
                    Image(systemName:"arrow.left.arrow.right").frame(width:28,height:40)
                }.accessibilityLabel("Swap colours")
                field(false)
            }
            Group {
                if c.isPreview && c.previewExample == "Picker" { picker(true) }
                else if let picking { picker(picking) }
                else if !p.valid {
                    VStack(spacing:10) {
                        Image(systemName:"eyeglasses").font(.largeTitle)
                        Text("Enter both colours").font(.headline)
                        Text("Use three or six hex digits, or click a swatch.")
                        Button("Restore starting colours"){model.edit(Pair())}.bold()
                    }
                } else {
                    HStack(spacing:0) {
                        glass(true)
                        Capsule().fill(.black).frame(width:28,height:5)
                        glass(false)
                    }.animation(reduced ? nil : .easeInOut(duration:0.46),value:mode)
                }
            }.frame(width:400,height:182).clipped()
            HStack(spacing:0) {
                ForEach(Lens.allCases,id:\.self) { l in
                    Button { picking=nil; lens=l } label:{
                        Text(l.rawValue).font(.system(size:12,weight:.semibold))
                            .padding(.horizontal,8).frame(height:30)
                            .foregroundStyle(l == mode ? Color.white : .black)
                            .background(l == mode ? Color.black : .clear,in:Capsule())
                    }
                }
            }.padding(3).background(Color(white:0.93),in:Capsule())
            HStack {
                VStack(alignment:.leading,spacing:0) {
                    Text("Original contrast").font(.system(size:12,weight:.medium))
                    Text(p.valid ? number(p.ratio)+":1" : "—").font(.system(size:33,weight:.heavy,design:.rounded))
                }
                Spacer()
                VStack(spacing:8) {
                    verdict("Normal",4.5)
                    verdict("Large",3)
                }.frame(width:179)
            }.padding(.horizontal,16).frame(height:78).foregroundStyle(.white).background(.black,in:RoundedRectangle(cornerRadius:13))
            HStack {
                if !p.valid { Text("Choose two colours to check readability.") }
                else if p.ratio >= 4.5 {
                    Image(systemName:"checkmark.circle.fill")
                    Text(p.ratio >= 7 ? "Both sizes also pass AAA." : "Your text already meets AA at both sizes.")
                } else if let f = c.isPreview ? p.fg.nearest(on:p.bg) : fix, f.ratio(p.bg) >= 4.5 {
                    Circle().fill(f.color()).frame(width:22,height:22).overlay(Circle().stroke(.gray))
                    Text("Nearest AA text").fontWeight(.medium)
                    Text(f.hex).monospaced().bold()
                    Text(number(f.ratio(p.bg))+":1")
                    Spacer()
                    Button("Apply"){model.edit(Pair(ink:f.hex,paper:p.paper))}
                        .bold().padding(.horizontal,12).frame(height:30).foregroundStyle(.white).background(.black,in:Capsule())
                } else { Text("Finding the nearest AA text colour…") }
            }.font(.system(size:13)).frame(height:32)
        }.padding(.horizontal,20).frame(width:440,height:510)
        .buttonStyle(.plain).foregroundStyle(.black).background(.white).environment(\.colorScheme,.light)
        .task(id:p) {
            let pair = p
            fix = nil
            guard !c.isPreview, pair.valid, pair.ratio < 4.5 else {return}
            try? await Task.sleep(for:.milliseconds(110))
            guard !Task.isCancelled else {return}
            let result = await Task.detached { pair.fg.nearest(on:pair.bg) }.value
            if !Task.isCancelled {fix=result}
        }
    }
}

struct Swing:ViewModifier,Animatable {
    var angle:Double
    var animatableData:Double {get{angle} set{angle=newValue}}
    func body(content:Content)->some View {
        content.rotationEffect(.degrees(angle),anchor:.top).opacity(1-abs(angle)/14)
    }
}

struct SoftFocus:ViewModifier {
    let enabled:Bool
    func body(content:Content)->some View {
        if enabled {
            ZStack {
                content.opacity(0.22)
                ForEach(0..<12,id:\.self) { index in
                    let a = Double(index)*Double.pi/6
                    let radius = index.isMultiple(of:2) ? 1.35 : 2.65
                    content.opacity(0.14).offset(x:radius*cos(a),y:radius*sin(a))
                }
            }.blur(radius:1.1).accessibilityElement(children:.ignore).accessibilityLabel("Soft focus sample")
        } else { content }
    }
}
