import DockMagicKit
import SwiftUI

struct PanSwap:DockWidget {
    let id = "pan-swap"
    let name = "Pan Swap"
    let symbol = "circle.square"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Offline","Square"] }
    var popupSizing:PopupSizing {
        let s = CGSize(width:546,height:680)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Kitchen(c:c) }
}
private let honey = Color(red:1,green:0.77,blue:0.49)
private let mint = Color(red:0.56,green:0.92,blue:0.84)
private let cream = Color(red:1,green:0.95,blue:0.85)
private let ink = Color(red:0.21,green:0.13,blue:0.09)
private struct Counter:View {
    var body:some View {
        Canvas { ctx,s in
            var seed:UInt64 = 321
            func rand()->Double {
                seed = seed &* 6364136223846793005 &+ 1
                return Double(seed >> 32)/4294967296
            }
            for _ in 0..<Int(s.height*1.3) {
                let y = rand()*s.height
                var p = Path()
                p.move(to:CGPoint(x:0,y:y))
                p.addQuadCurve(to:CGPoint(x:s.width,y:y-3),control:CGPoint(x:rand()*s.width,y:y+rand()*10))
                ctx.stroke(p,with:.color(honey.opacity(rand()*0.065)),lineWidth:rand()*1.4)
            }
        }.background(LinearGradient(colors:[ink,Color(red:0.39,green:0.235,blue:0.15),ink],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}
private struct Flour:View {
    var body:some View {
        Canvas { ctx,s in
            var seed:UInt64 = 801
            func random()->Double {
                seed = seed &* 6364136223846793005 &+ 1
                return Double(seed >> 32)/4294967296
            }
            let large = s.height > 140
            let unit = s.height/210
            for (x,y,r,angle) in [(0.27,0.76,86.0,-0.34),(0.77,0.19,76.0,0.28),(0.34,0.19,46.0,-0.5),(0.65,0.87,52.0,-0.2)] {
                var dust = ctx
                dust.translateBy(x:s.width*x,y:s.height*y)
                dust.rotate(by:.radians(angle))
                dust.scaleBy(x:unit,y:unit)
                for _ in 0..<6 {
                    var patch = dust
                    patch.translateBy(x:(random()-0.5)*r,y:(random()-0.5)*23)
                    patch.scaleBy(x:1,y:0.35)
                    patch.fill(Path(ellipseIn:CGRect(x:-r,y:-r,width:r*2,height:r*2)),with:.radialGradient(Gradient(colors:[cream.opacity(0.34),cream.opacity(0.09),.clear]),center:.zero,startRadius:0,endRadius:r))
                }
                for _ in 0..<(large ? 1200 : 55) {
                    let px = (random()+random()-1)*r*1.38
                    let py = (random()+random()-1)*52
                    let dot = (0.4+random()*1.8)*(large ? 1 : 2.8)
                    dust.fill(Path(ellipseIn:CGRect(x:px,y:py,width:dot,height:dot)),with:.color(cream.opacity(random()*0.8)))
                }
            }
            if large {
                var trail = Path()
                trail.move(to:CGPoint(x:45,y:206))
                trail.addQuadCurve(to:CGPoint(x:204,y:136),control:CGPoint(x:89,y:135))
                ctx.blendMode = .destinationOut
                ctx.stroke(trail,with:.color(.white.opacity(0.92)),style:StrokeStyle(lineWidth:12,lineCap:.round))
                ctx.blendMode = .normal
                ctx.translateBy(x:0,y:8)
                ctx.stroke(trail,with:.color(cream.opacity(0.48)),lineWidth:2)
            }
        }.clipped().allowsHitTesting(false)
    }
}
private struct OverlayTins:View {
    let d:Recipe
    var animate = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var settled = false
    var leaders = false
    func metal<S:InsettableShape>(_ shape:S,_ color:Color,_ w:Double)->some View {
        let gold = color == honey
        let mid = gold ? Color(red:0.74,green:0.46,blue:0.24) : Color(red:0.38,green:0.57,blue:0.6)
        let shade = gold ? Color(red:0.29,green:0.13,blue:0.05) : Color(red:0.08,green:0.17,blue:0.21)
        let plate = gold ? Color(red:0.89,green:0.73,blue:0.54) : Color(red:0.74,green:0.81,blue:0.83)
        let lip = LinearGradient(colors:[.white,color,mid,.white,color,mid,.white],startPoint:.topLeading,endPoint:.bottomTrailing)
        let wall = LinearGradient(colors:[shade,mid,shade,mid,color],startPoint:.topLeading,endPoint:.bottomTrailing)
        let floor = LinearGradient(colors:[mid,plate,plate.opacity(0.92),plate,mid],startPoint:.topLeading,endPoint:.bottomTrailing)
        return shape.fill(wall)
            .overlay(shape.inset(by:w*1.7).fill(floor).shadow(color:shade.opacity(0.84),radius:w*0.48,x:-w*0.2,y:-w*0.45))
            .overlay(shape.strokeBorder(shade,lineWidth:w*0.82))
            .overlay(shape.strokeBorder(lip,lineWidth:w*0.62))
            .overlay(shape.inset(by:w*0.12).strokeBorder(.white.opacity(0.72),lineWidth:w*0.14))
            .compositingGroup().shadow(color:.black.opacity(0.68),radius:w*0.62,x:w*0.28,y:w*0.9)
    }
    func rim(_ tin:Tin,_ size:CGSize,_ scale:Double,_ color:Color,_ w:Double)->some View {
        let w = min(w,min(size.width,size.height)*scale/5)
        return Group {
            if tin.kind == .round {
                metal(Circle(),color,w)
            } else {
                metal(RoundedRectangle(cornerRadius:w*2.6,style:.circular),color,w)
            }
        }.frame(width:size.width*scale,height:size.height*scale)
    }
    var body:some View {
        GeometryReader { g in
            if let originalA = d.recipe.size, let originalB = d.mine.size {
                let vertical = !leaders && g.size.height >= g.size.width*0.85
                let turn = vertical && max(originalA.width,originalB.width) > max(originalA.height,originalB.height)
                let a = turn ? CGSize(width:originalA.height,height:originalA.width) : originalA
                let b = turn ? CGSize(width:originalB.height,height:originalB.width) : originalB
                let width = g.size.width
                let height = g.size.height
                let dx = min(a.width,b.width)*(vertical ? 0.19 : 0.40)
                let dy = min(a.height,b.height)*(vertical ? 0.36 : leaders ? 0.21 : 0.10)
                let span = max(a.width,b.width,(a.width+b.width)/2+dx)
                let rise = max(a.height,b.height,(a.height+b.height)/2+dy)
                let k = min(width/span,height/rise)*(leaders ? 0.93 : 0.97)
                let x1 = (width-span*k)/2 + max(a.width/2,b.width/2-dx)*k
                let y1 = (height-rise*k)/2 + max(a.height/2,b.height/2-dy)*k
                let x2 = x1 + dx*k
                let y2 = y1 + dy*k
                let w = min(width,height)*0.048
                let start = animate && !reduce && !settled
                ZStack {
                    rim(d.recipe,a,k,honey,w).position(x:x1,y:y1)
                    rim(d.mine,b,k,mint,w)
                        .rotationEffect(.degrees(start ? -6 : 0))
                        .position(x:x2,y:y2).offset(x:start ? width*0.12 : 0)
                        .opacity(0.84)
                    if leaders {
                        Canvas { ctx,_ in
                            for (edge,x,y,tint) in [(0.0,x1-a.width*k/2,y1,honey),(width,x2+b.width*k/2,y2,mint)] {
                                var line = Path()
                                line.move(to:CGPoint(x:edge,y:height/2+20))
                                line.addLine(to:CGPoint(x:x,y:y))
                                ctx.stroke(line,with:.color(ink),lineWidth:4)
                                ctx.stroke(line,with:.color(tint),lineWidth:2)
                                let dot = Path(ellipseIn:CGRect(x:x-3.5,y:y-3.5,width:7,height:7))
                                ctx.fill(dot,with:.color(tint))
                                ctx.stroke(dot,with:.color(ink),lineWidth:1)
                            }
                        }.opacity(start ? 0 : 1)
                    }
                }.frame(width:width,height:height)
                .onAppear {
                    if animate && !reduce {
                        withAnimation(.spring(response:0.44,dampingFraction:0.81)){ settled = true }
                    }
                }
            } else {
                let side = min(g.size.width,g.size.height)*0.56
                ZStack {
                    ForEach(0..<2,id:\.self) { index in
                        let tin = index == 0 ? d.recipe : d.mine
                        let style = StrokeStyle(lineWidth:side*0.035,dash:[side*0.07,side*0.04])
                        Group {
                            if tin.kind == .round { Circle().stroke(style:style) }
                            else { RoundedRectangle(cornerRadius:side*0.1).stroke(style:style) }
                        }.frame(width:side,height:tin.kind == .rectangle ? side*0.66 : side)
                        .foregroundStyle(index == 0 ? honey : mint)
                        .offset(x:side*(index == 0 ? -0.25 : 0.25),y:side*(index == 0 ? -0.16 : 0.16))
                    }
                }.frame(width:g.size.width,height:g.size.height)
            }
        }.accessibilityHidden(true)
    }
}
private struct Display {
    let d:Recipe
    let status:String
    @MainActor init(_ model:Pantry,_ preview:Bool,_ state:PreviewState?,_ example:String?) {
        if preview {
            var sample = Recipe.example
            if example == "Square" { sample.mine = Tin(kind:.square,a:"8",inches:true) }
            d = state == .empty || state == .failed || state == .loading ? Recipe() : sample
            status = state == .loading ? "Wait" : state == .failed ? "Retry" : ""
        } else {
            d = model.data
            status = model.ready ? "" : model.problem.isEmpty ? "Wait" : "Retry"
        }
    }
    var invalid:Bool { d.recipe.invalid || d.mine.invalid }
}
private struct Face:View {
    let c:TileContext
    @ObservedObject var model = Pantry.shared
    var body:some View {
        let v = Display(model,c.isPreview,c.previewState,c.previewExample)
        let s = c.size
        let full = c.tier == .full
        let wide = s.width > s.height*1.55 && s.width >= 90
        let short = s.width < 50
        let label = v.d.factor.map { f in
            f < 0.01 ? "<1%" : f >= 1000 ? (short ? ">999" : "≥1000×") : "×" + Recipe.display(f,digits:f >= 100 || (short && f >= 10) ? 0 : (short && f >= 0.1) || f >= 10 ? 1 : 2)
        } ?? (v.status.isEmpty ? (v.invalid ? "Fix" : short ? "Set" : "Set tins") : v.status)
        let border = RoundedRectangle(cornerRadius:min(14,s.height*0.22))
        HStack(spacing:3) {
            VStack(spacing:0) {
                if full && !wide { OverlayTins(d:v.d).frame(width:s.width*0.72,height:s.height*0.46) }
                if full && wide && s.height >= 60 { Text("Pan Swap").font(.system(size:max(10,s.height*0.17),weight:.medium,design:.serif)).foregroundStyle(cream) }
                Text(label).font(.system(size:s.height*(full && !wide ? 0.38 : 0.51),weight:.bold,design:.rounded)).foregroundStyle(honey)
                    .fontWidth(short ? .condensed : .standard).minimumScaleFactor(0.35).lineLimit(1)
            }
            if wide && label.count <= 5 { OverlayTins(d:v.d).frame(width:s.width*0.54,height:s.height).background(Flour().mask(LinearGradient(colors:[.clear,.white,.white,.clear],startPoint:.leading,endPoint:.trailing))) }
        }.padding(.horizontal,4).frame(width:s.width,height:s.height)
        .background(Counter()).clipShape(border)
        .overlay(border.strokeBorder(c.isPopupOpen ? mint : c.isHovered ? honey : cream.opacity(0.27),lineWidth:c.isPopupOpen ? 2.5 : 1))
        .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.09 : 0)
        .tileValue(label).task { if !c.isPreview { await model.load() } }
    }
}
private struct TinEditor:View {
    @Binding var tin:Tin
    let title:String
    let color:Color
    func field(_ label:String,_ value:Binding<String>)->some View {
        HStack {
            Text(label).font(.system(size:12))
            TextField("Size",text:value).textFieldStyle(.plain).accessibilityLabel(title+" "+label)
                .padding(6).background(.black.opacity(0.32),in:RoundedRectangle(cornerRadius:6))
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Circle().fill(color).frame(width:9,height:9)
                Text(title).font(.system(size:17,weight:.bold,design:.serif)).foregroundStyle(color)
                Spacer()
                Picker("Units",selection:$tin.inches) {
                    Text("cm").tag(false)
                    Text("in").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width:78)
            }
            Picker(title,selection:$tin.kind) {
                ForEach(FormKind.allCases,id:\.self){ Text($0.rawValue).tag($0) }
            }.labelsHidden().pickerStyle(.segmented)
            HStack {
                field(tin.kind == .round ? "Diameter" : tin.kind == .square ? "Side" : "Length",$tin.a)
                if tin.kind == .rectangle { field("Width",$tin.b) }
            }
        }.padding(12).background(.black.opacity(0.33),in:RoundedRectangle(cornerRadius:12))
    }
}
private struct Kitchen:View {
    let c:PopupContext
    @ObservedObject var model = Pantry.shared
    func caption(_ tin:Tin,_ title:String,_ color:Color)->some View {
        VStack(spacing:5) {
            Text(title).font(.system(size:15,weight:.bold,design:.serif)).foregroundStyle(color)
            Text(tin.kind.rawValue).font(.system(size:12))
            if let size = tin.size {
                let divisor = tin.inches ? 2.54 : 1.0
                let width = Recipe.display(size.width/divisor,digits:3)
                let height = Recipe.display(size.height/divisor,digits:3)
                Text(width + (tin.kind == .rectangle ? " × " + height : "") + (tin.inches ? " in" : " cm"))
                    .font(.system(size:16,weight:.semibold,design:.rounded)).multilineTextAlignment(.center).minimumScaleFactor(0.8)
            }
        }.padding(7).frame(width:113).background(ink.opacity(0.8),in:RoundedRectangle(cornerRadius:10))
    }
    var body:some View {
        let v = Display(model,c.isPreview,c.previewState,c.previewExample)
        let d = v.d
        let binding = Binding(get:{c.isPreview ? d : model.data},set:{if !c.isPreview { model.change($0) }})
        VStack(spacing:12) {
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text("Pan Swap").font(.system(size:25,weight:.bold,design:.serif))
                    if v.status.isEmpty {
                        Text(v.invalid ? "Use 0.1–1,000 cm or equivalent in inches." : d.factor == nil ? "Choose a shape and enter each base size." : "Your base area ÷ recipe base area").font(.system(size:12))
                    }
                }
                Spacer()
                Text(d.factor.map{"×"+Recipe.display($0,digits:2)} ?? (v.status == "Wait" ? "Loading tins" : v.status == "Retry" ? "Saved tins unavailable" : v.invalid ? "Check sizes" : "Set both tins"))
                    .font(.system(size:d.factor == nil ? 20 : 38,weight:.bold,design:.rounded)).foregroundStyle(honey).lineLimit(1).minimumScaleFactor(0.58)
            }
            HStack(spacing:0) {
                caption(d.recipe,"Recipe tin",honey)
                OverlayTins(d:d,animate:!c.isPreview,leaders:true).id([d.recipe,d.mine].description)
                caption(d.mine,"My tin",mint)
            }.frame(height:210).background(Flour())
            if !v.status.isEmpty {
                Spacer()
                if v.status == "Retry" {
                    Text("Couldn’t read local data. Your saved tins are untouched.")
                    Button("Try again"){ Task { await model.load() } }
                } else { Text("Reading your saved sizes and ingredients.") }
                Spacer()
            } else {
                HStack(spacing:12) {
                    TinEditor(tin:binding.recipe,title:"Recipe tin",color:honey)
                    TinEditor(tin:binding.mine,title:"My tin",color:mint)
                }
                VStack(spacing:8) {
                    HStack {
                        Text("Ingredients").frame(maxWidth:.infinity,alignment:.leading)
                        Text("For my tin").frame(maxWidth:.infinity,alignment:.leading)
                    }.font(.system(size:17,weight:.bold,design:.serif))
                    HStack(alignment:.top,spacing:10) {
                        TextEditor(text:binding.lines).scrollContentBackground(.hidden)
                            .overlay(alignment:.topLeading) {
                                if d.lines.isEmpty { Text("Type or paste one ingredient per line.").foregroundStyle(ink.opacity(0.7)).padding(.horizontal,5).allowsHitTesting(false) }
                            }.padding(6).background(.white.opacity(0.74),in:RoundedRectangle(cornerRadius:7))
                        ScrollView {
                            Text(d.output).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading).padding(6)
                        }.frame(maxWidth:.infinity)
                    }.font(.system(size:14)).lineSpacing(3)
                    Text("Start each line with a quantity. Eggs round to the nearest half.").font(.system(size:12))
                }.padding(14).foregroundStyle(ink).background(cream,in:RoundedRectangle(cornerRadius:12)).environment(\.colorScheme,.light)
                if !c.isPreview && !model.problem.isEmpty {
                    HStack {
                        Text(model.problem)
                        if model.problem.hasPrefix("Edit") { Button("Dismiss"){ model.problem = "" } } else { Button("Retry save"){ model.problem = ""; model.save() } }
                    }.font(.system(size:11))
                }
            }
            Label("Baking time may change. Check early.",systemImage:"timer").font(.system(size:13,weight:.semibold)).foregroundStyle(honey)
        }.padding(16).frame(width:c.size.width,height:c.size.height).foregroundStyle(cream).background(Counter())
        .task { if !c.isPreview { await model.load() } }
    }
}
