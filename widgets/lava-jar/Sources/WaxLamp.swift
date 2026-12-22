import DockMagicKit
import SwiftUI

struct WaxLamp: DockWidget {
    let id = "wax-lamp"
    let name = "Wax Lamp"
    let symbol = "lamp.table.fill"
    var previewExamples:[String] { ["Custom wax"] }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 548, height: 432)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    func tile(_ c: TileContext) -> some View { LampTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Studio(c:c) }
}

func rgb(_ n:Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}
struct Dye: Codable, Equatable {
    var h,s,b: Double
    init(_ h:Double,_ s:Double,_ b:Double) { self.h=h; self.s=s; self.b=b }
    var valid: Bool { [h,s,b].allSatisfy { (0...1).contains($0) } }
    var color: Color { Color(hue:h,saturation:s,brightness:b) }
    var light: Color { Color(hue:h,saturation:s*0.46,brightness:min(1,b+0.36)) }
}
struct Recipe: Codable, Equatable {
    var wax, liquid: Dye
    var heat = 0.42
    static let presets: [(String,Recipe)] = [
        ("Sunset",Recipe(wax:Dye(0.055,0.98,1),liquid:Dye(0.86,0.89,0.37))),
        ("Lagoon",Recipe(wax:Dye(0.45,0.86,1),liquid:Dye(0.63,0.91,0.44))),
        ("Disco",Recipe(wax:Dye(0.93,0.89,1),liquid:Dye(0.72,0.94,0.48))),
        ("Honey",Recipe(wax:Dye(0.123,0.99,1),liquid:Dye(0.025,0.91,0.49))),
        ("Olive",Recipe(wax:Dye(0.20,0.83,0.98),liquid:Dye(0.39,0.84,0.28))),
        ("Lilac",Recipe(wax:Dye(0.74,0.49,1),liquid:Dye(0.56,0.94,0.36)))
    ]
    var saved:String { (try? String(decoding:JSONEncoder().encode(self),as:UTF8.self)) ?? "" }
    static func read(_ value:String?) -> Recipe {
        guard let value, let r = try? JSONDecoder().decode(Self.self,from:Data(value.utf8)),
              r.wax.valid,r.liquid.valid,(0...1).contains(r.heat) else { return presets[0].1 }
        return r
    }
}
struct Drop {
    var x,y,r: Double
    var stretch = 1.0
}
struct Flow {
    var epoch = 0.0, phase = 0.24, heat = 0.42
    var pokes:[Int:Double] = [:]
    func time(_ t:Double)->Double { phase + (t-epoch)*(0.18+heat*0.66) }
    mutating func adjust(_ h:Double,at t:Double) {
        phase=time(t); epoch=t; heat=h
    }
    func parent(_ i:Int,_ t:Double)->Drop {
        let a = time(t)
        if i >= 6 {
            let p=a*1.34+Double(i-6)*2.48
            return Drop(x:100+sin(p)*(28+Double(i-6)*5),y:166+118*cos(p),r:Double(i)+1)
        }
        let p = a + Double(i)*Double.pi/3 + 0.34*sin(a*0.58+Double(i)*2)
        let y = 171 + 132*cos(p)
        let r = [34.0,23,27,21,31,16][i]
        let x = 100 + (17+y*0.076)*sin(p+0.36*sin(a*0.56+Double(i)))
        return Drop(x:x,y:y,r:r,stretch:1+0.22*abs(sin(p)))
    }
    mutating func poke(_ point:CGPoint,at t:Double) {
        var best = 1.45, target:Int? = nil
        for i in 0..<11 {
            let d=parent(i,t)
            let distance=hypot(point.x-d.x,(point.y-d.y)/d.stretch)/d.r
            if distance < best { best=distance; target=i }
        }
        if let target { pokes[target]=t }
    }
    func drops(_ t:Double)->[Drop] {
        var result = [Drop(x:100,y:318,r:89,stretch:0.37), Drop(x:100,y:26,r:54,stretch:0.48)]
        for i in 0..<11 {
            let d=parent(i,t)
            guard let start=pokes[i], (0..<4).contains(t-start) else { result.append(d); continue }
            let u=min(1,(t-start)*2,(4-t+start)/2)
            let gap=d.r*1.29*u*(2-u)
            for sign in [-1.0,1] {
                result.append(Drop(x:d.x+sign*gap*0.48,y:d.y+sign*gap*0.89,r:d.r*(1-0.3*u),stretch:1.08))
            }
        }
        return result
    }
}
@MainActor final class LampModel: ObservableObject {
    static let shared = LampModel()
    @Published var recipe:Recipe {
        didSet {
            if oldValue.heat != recipe.heat { flow.adjust(recipe.heat,at:last) }
            guard oldValue != recipe, !restoring else { return }
            save?.cancel()
            save = Task {
                try? await Task.sleep(for:.milliseconds(160))
                if !Task.isCancelled { try? await DM.storageSet("wax-settings",recipe.saved) }
            }
        }
    }
    @Published var flow = Flow()
    var last = 0.0
    private var tick = ProcessInfo.processInfo.systemUptime
    func frame(_ seconds:Double,preview:Bool,small:Bool)->LampArt {
        if preview { return LampArt(recipe:Recipe.presets[0].1,drops:Flow().drops(0),small:small) }
        let now=ProcessInfo.processInfo.systemUptime
        if seconds != 0 { last += min(0.25,max(0,now-tick)) }
        tick=now
        return LampArt(recipe:recipe,drops:flow.drops(last),small:small)
    }
    private var restoring=false
    private var save:Task<Void,Never>?
    init() {
        recipe=Recipe.presets[0].1
        Task {
            let saved=try? await DM.storageGet("wax-settings")
            guard save == nil else { return }
            restoring=true
            recipe=Recipe.read(saved)
            restoring=false
        }
    }
}

// Compact radial fields blend before contact. Trace their common contour once
// so highlights, fill and bloom all follow the same necks.
func waxPath(_ drops:[Drop],step:Int)->Path {
    let w=240/step+1, h=480/step+1, scale=Double(step)
    var values=[Double](repeating:-0.31640625,count:w*h)
    for d in drops {
        let x=(d.x+20)/scale,y=(d.y+80)/scale
        let rx=2*d.r/scale, ry=rx*d.stretch
        for j in max(0,Int(y-ry))...min(h-1,Int(y+ry)) {
            let dy=(Double(j)-y)/ry
            let row=1-dy*dy
            for i in max(0,Int(x-rx))...min(w-1,Int(x+rx)) {
                let dx=(Double(i)-x)/rx
                let z=row-dx*dx
                if z>0 { values[j*w+i] += z*z*z*z }
            }
        }
    }
    var links=[Int:Int]()
    for j in 0..<(h-1) {
        for i in 0..<(w-1) {
            let k=j*w+i
            let a=values[k]>0,b=values[k+1]>0,c=values[k+w+1]>0,d=values[k+w]>0
            if a==b && b==c && c==d { continue }
            let top=k*2,right=top+3,bottom=top+w*2,left=top+1
            if a && !b { links[top] = c ? right : (d ? bottom : left) }
            if b && !c { links[right] = d ? bottom : (a ? left : top) }
            if c && !d { links[bottom] = a ? left : (b ? top : right) }
            if d && !a { links[left] = b ? top : (c ? right : bottom) }
        }
    }
    func point(_ edge:Int)->CGPoint {
        let k=edge/2, horizontal=edge%2==0
        let u=values[k]/(values[k]-values[k+(horizontal ? 1:w)])
        return CGPoint(x:(Double(k%w)+(horizontal ? u:0))*scale-20,
                       y:(Double(k/w)+(horizontal ? 0:u))*scale-80)
    }
    var path=Path()
    for first in links.keys.sorted() where links[first] != nil {
        var edge=first
        path.move(to:point(edge))
        while let next=links.removeValue(forKey:edge) {
            path.addLine(to:point(next)); edge=next
        }
        path.closeSubpath()
    }
    return path
}

struct LampArt:View {
    let recipe:Recipe
    let drops:[Drop]
    let small:Bool
    var body:some View {
        Canvas { g,size in
            let s=min(size.width/200,size.height/400)
            g.translateBy(x:(size.width-200*s)/2,y:(size.height-400*s)/2)
            g.scaleBy(x:s,y:s)
            let fire=recipe.wax.color, light=recipe.wax.light, ink=recipe.liquid.color
            func glow(_ y:Double,_ width:Double,_ height:Double,_ color:Color) {
                var a=g
                a.translateBy(x:100,y:y); a.scaleBy(x:width,y:height)
                a.fill(Path(ellipseIn:CGRect(x:-1,y:-1,width:2,height:2)),with:.radialGradient(Gradient(colors:[color,color.opacity(0)]),center:.zero,startRadius:0,endRadius:1))
            }
            glow(196,small ? 136:152,190,fire.opacity(0.38))
            glow(375,small ? 116:150,24,rgb(0xff8b37).opacity(0.9))
            glow(378,82,10,.black)
            func shape(_ points:[CGPoint])->Path {
                Path { p in p.addLines(points); p.closeSubpath() }
            }
            let glass=Path { p in
                p.move(to:CGPoint(x:57,y:34))
                p.addLine(to:CGPoint(x:143,y:34))
                p.addLine(to:CGPoint(x:188,y:251))
                p.addQuadCurve(to:CGPoint(x:183,y:279),control:CGPoint(x:191,y:267))
                p.addLine(to:CGPoint(x:164,y:310))
                p.addLine(to:CGPoint(x:36,y:310))
                p.addLine(to:CGPoint(x:17,y:279))
                p.addQuadCurve(to:CGPoint(x:12,y:251),control:CGPoint(x:9,y:267))
                p.closeSubpath()
            }
            func across(_ colors:[Color],_ x:Double,_ end:Double)->GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:end,y:0))
            }
            g.fill(glass,with:.color(ink))
            var liquid=g
            liquid.clip(to:glass)
            liquid.fill(glass,with:across([.black.opacity(0.56),.clear,ink.opacity(0),.black.opacity(0.55)],10,190))
            let wax=waxPath(drops,step:small ? (s > 0.2 ? 5:8):3)
            if !small {
                var bloom=liquid
                bloom.addFilter(.blur(radius:14))
                bloom.fill(wax,with:.color(fire.opacity(0.85)))
            }
            liquid.fill(wax,with:across([light,fire,fire,light,fire],20,184))
            if !small {
                var rim=liquid
                rim.clip(to:wax)
                rim.addFilter(.blur(radius:6))
                rim.translateBy(x:2,y:-5)
                rim.stroke(wax,with:.color(light.opacity(0.8)),lineWidth:10)
            }
            liquid.stroke(wax,with:.color(light.opacity(0.75)),lineWidth:small ? 3:1.3)
            liquid.fill(glass,with:.radialGradient(Gradient(colors:[rgb(0xffef99),fire.opacity(0)]),center:CGPoint(x:100,y:312),startRadius:2,endRadius:99))
            liquid.fill(glass,with:.radialGradient(Gradient(colors:[.black.opacity(0.53),.clear]),center:CGPoint(x:100,y:24),startRadius:0,endRadius:62))
            g.stroke(glass,with:.color(.white.opacity(0.63)),lineWidth:small ? 5:1.6)
            for (x,y,length,w) in [(64.0,48.0,151.0,7.0),(30,215,35,6),(139,61,175,2)] {
                var line=Path()
                line.move(to:CGPoint(x:x,y:y))
                line.addLine(to:CGPoint(x:x+(x>100 ? 1 : -1)*length*0.205,y:y+length))
                g.stroke(line,with:.linearGradient(Gradient(colors:[.white.opacity(0.54),.white.opacity(0.04)]),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x,y:y+length)),style:StrokeStyle(lineWidth:w,lineCap:.round))
            }
            func metal(_ y:Double,_ end:Double,_ top:Double,_ bottom:Double) {
                let m=shape([CGPoint(x:100-top,y:y),CGPoint(x:100+top,y:y),CGPoint(x:100+bottom,y:end),CGPoint(x:100-bottom,y:end)])
                let finish=[0x382c29,0x97887d,0xffefd5,0xc1afa0,0x85766e,0x584c48,0x352c2b,0xb5a396,0x514038].map(rgb)
                g.fill(m,with:across(finish,100-bottom,100+bottom))
                var brushed=g
                brushed.clip(to:m)
                if !small {
                    for j in Int(y)..<Int(end) {
                        brushed.fill(Path(CGRect(x:0,y:Double(j),width:200,height:0.55)),with:.color(.white.opacity(0.09+0.08*sin(Double(j*j)*43))))
                    }
                }
                brushed.fill(m,with:.linearGradient(Gradient(colors:[fire.opacity(0.52),.clear,.black.opacity(0.3)]),startPoint:CGPoint(x:100,y:y),endPoint:CGPoint(x:100,y:end)))
                g.stroke(m,with:.color(.white.opacity(0.5)),lineWidth:small ? 4:1)
            }
            metal(10,38,39,46)
            metal(305,375,63,90)
            g.fill(Path(CGRect(x:12,y:375,width:176,height:4)),with:.color(rgb(0x291a16)))
            g.fill(Path(CGRect(x:37,y:307,width:126,height:3)),with:.color(light))
            glow(307,72,9,fire.opacity(0.8))
        }
    }
}

struct LampTile:View {
    let c:TileContext
    @ObservedObject var model=LampModel.shared
    var body:some View {
        DMAnimation(c,fps:10) { seconds in
            model.frame(seconds,preview:c.isPreview,small:true)
        }
        .padding(1)
        .background(RoundedRectangle(cornerRadius:c.size.height*0.23).fill(.orange.opacity(c.isPopupOpen ? 0.32:c.isHovered ? 0.17:0)).padding(1))
        .brightness(c.isPressed ? -0.18:c.isHovered ? 0.12:0)
        .scaleEffect(c.isPressed ? 0.9:1)
        .frame(width:c.size.width,height:c.size.height)
    }
}

private let coffee=rgb(0x422117), cream=rgb(0xffebc9), rust=rgb(0xae3817)

struct Studio:View {
    let c:PopupContext
    @ObservedObject var model=LampModel.shared
    @State private var editingWax:Bool?
    var r:Recipe { c.isPreview ? Recipe.presets[0].1:model.recipe }
    var body:some View {
        HStack(spacing:0) {
            VStack(spacing:2) {
                DMAnimation(c,fps:20) { seconds in
                    model.frame(seconds,preview:c.isPreview,small:false)
                }
                .frame(width:244,height:372)
                .contentShape(Rectangle())
                .onTapGesture { p in
                    model.flow.poke(CGPoint(x:(p.x-122)/0.93+100,y:p.y/0.93),at:model.last)
                }
                Text("Poke the wax to split it").font(.system(size:13,weight:.medium)).foregroundStyle(cream)
            }
            .frame(width:252,height:432)
            .background(RadialGradient(colors:[rgb(0x934224),rgb(0x3c1b1c),rgb(0x1c1016)],center:UnitPoint(x:0.5,y:0.85),startRadius:1,endRadius:335))
            VStack(alignment:.leading,spacing:15) {
                HStack {
                    Text("Wax Lamp").font(.system(size:35,weight:.black,design:.serif)).italic().tracking(-1.6)
                    Spacer()
                    HStack(spacing:3) {
                        ForEach([0x962f1a,0xe26023,0xf4a62f],id:\.self) { n in Capsule().fill(rgb(n)).frame(width:9,height:30) }
                    }.rotationEffect(.degrees(22)).padding(.trailing,6)
                }
                if let wax=(c.previewExample == "Custom wax" ? true:editingWax) {
                    editor(wax)
                } else {
                    Text("Colour pairs").font(.headline)
                    LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:9) {
                        ForEach(Recipe.presets,id:\.0) { name,p in
                            let active=r.wax==p.wax && r.liquid==p.liquid
                            Button {
                                var next=p; next.heat=r.heat; model.recipe=next
                            } label:{
                                HStack(spacing:8) {
                                    Circle().fill(p.liquid.color).frame(width:26,height:26)
                                        .overlay(Circle().fill(p.wax.color).frame(width:15,height:15))
                                    Text(name).font(.system(size:14,weight:.semibold))
                                    Spacer(minLength:0)
                                }.padding(.horizontal,8).frame(height:40)
                                    .foregroundStyle(active ? cream:coffee)
                                    .background(active ? coffee:coffee.opacity(0.07),in:Capsule())
                            }.buttonStyle(.plain)
                        }
                    }
                    HStack(spacing:10) {
                        custom(true)
                        custom(false)
                    }
                }
                Spacer(minLength:0)
                VStack(spacing:7) {
                    HStack {
                        Text("Heat").font(.headline)
                        Spacer()
                        Text("\(Int((r.heat*100).rounded()))%").monospacedDigit().bold()
                    }
                    track($model.recipe.heat,[rgb(0xe7bc7e),rgb(0xf39128),rust],"Heat")
                    HStack { Text("Calm"); Spacer(); Text("Lively") }.font(.system(size:12,weight:.semibold))
                }
            }
            .padding(22).frame(width:296,height:432).foregroundStyle(coffee).background(cream)
        }
    }
    func custom(_ wax:Bool)->some View {
        Button { editingWax=wax } label:{
            HStack(spacing:7) {
                Circle().fill(wax ? r.wax.color:r.liquid.color).frame(width:22,height:22).overlay(Circle().stroke(coffee.opacity(0.22)))
                Text(wax ? "Wax":"Liquid").font(.system(size:14,weight:.bold))
                Spacer(minLength:0)
                Image(systemName:"pencil").font(.system(size:14,weight:.bold))
            }.padding(.horizontal,10).frame(height:44).overlay(RoundedRectangle(cornerRadius:12).stroke(coffee.opacity(0.32)))
        }.buttonStyle(.plain)
    }
    func editor(_ wax:Bool)->some View {
        let dye=wax ? $model.recipe.wax:$model.recipe.liquid
        let d=dye.wrappedValue
        return VStack(alignment:.leading,spacing:8) {
            HStack {
                Circle().fill(d.color).frame(width:24,height:24)
                Text(wax ? "Wax colour":"Liquid colour").font(.headline)
                Spacer()
                Button("Done"){editingWax=nil}.buttonStyle(.plain).bold().foregroundStyle(rust).frame(height:30)
            }
            Text("Hue")
            track(dye.h,(0...12).map { Color(hue:Double($0)/12,saturation:1,brightness:1) },"Hue")
            Text("Saturation")
            track(dye.s,[.white,Dye(d.h,1,1).color],"Saturation")
            Text("Brightness")
            track(dye.b,[.black,Dye(d.h,d.s,1).color],"Brightness")
        }
    }
    func track(_ value:Binding<Double>,_ colors:[Color],_ name:String)->some View {
        GeometryReader { geo in
            let width=max(1,geo.size.width-22)
            ZStack(alignment:.leading) {
                Capsule().fill(LinearGradient(colors:colors,startPoint:.leading,endPoint:.trailing)).frame(height:12)
                Circle().fill(cream).overlay(Circle().strokeBorder(coffee,lineWidth:3)).frame(width:22,height:22).offset(x:width*value.wrappedValue)
            }.frame(height:26).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { v in value.wrappedValue=min(1,max(0,(v.location.x-11)/width)) })
        }.frame(height:26).accessibilityElement().accessibilityLabel(name)
            .accessibilityValue("\(Int(value.wrappedValue*100)) percent")
            .accessibilityAdjustableAction { dir in value.wrappedValue=min(1,max(0,value.wrappedValue+(dir == .increment ? 0.05 : -0.05))) }
    }
}
