import SwiftUI
import DockMagicKit

struct StampAlbum: DockWidget {
    let id = "stamp-album"
    let name = "Stamp Album"
    let symbol = "book.closed"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var popupSizing:PopupSizing {
        let s = CGSize(width:600,height:480)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState]{ [.empty,.loading,.failed] }
    var previewExamples:[String]{ ["New visit","Dates","Totals","Not saved"] }
    func tile(_ c:TileContext)->some View { AlbumTile(c:c) }
    func popup(_ c:PopupContext)->some View { Pages(c:c) }
}
let navy = Color(red:0.08,green:0.19,blue:0.26)
let teal = Color(red:0.03,green:0.36,blue:0.36)
let rust = Color(red:0.66,green:0.19,blue:0.13)
let ivory = Color(red:1,green:0.97,blue:0.85)

struct Paper:View {
    var spread = false
    var body:some View {
        ZStack {
            LinearGradient(colors:[Color(red:0.8,green:0.91,blue:0.86),ivory,Color(red:0.98,green:0.88,blue:0.74)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { g,s in
                let page = s.height > 160
                let pitch:Double = page ? 7:5
                let period:Double = page ? 148.0 : max(44,s.width*0.55)
                let amplitude:Double = page ? 10.0 : min(5,s.height*0.083)
                for family in 0...1 {
                    let ink:Color = family==0 ? teal:rust
                    let direction:Double = family==0 ? 1.0 : -1.0
                    var lines = Path()
                    for row in -3...Int(s.height/pitch)+3 {
                        let baseline = (Double(row)+Double(family)*0.5)*pitch
                        for x in stride(from:0.0,through:Double(s.width)+2,by:2) {
                            let t:Double = x * 2 * Double.pi / period
                            let phase:Double = Double(row)*0.19
                            let wave = sin(t+phase*direction) + 0.34*cos(2*t-phase)
                            let y = baseline + direction*amplitude*wave
                            let p = CGPoint(x:x,y:y)
                            if x==0 { lines.move(to:p) } else { lines.addLine(to:p) }
                        }
                    }
                    g.stroke(lines,with:.color(ink.opacity(page ? 0.17:0.14)),lineWidth:page ? 0.65:0.5)
                }
            }
            if spread {
                LinearGradient(colors:[.clear,navy.opacity(0.13),navy.opacity(0.32),.white.opacity(0.46),.clear],startPoint:.leading,endPoint:.trailing).frame(width:24)
            }
        }
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(teal.opacity(0.4),lineWidth:1))
        .clipShape(RoundedRectangle(cornerRadius:6))
        .shadow(color:.black.opacity(0.32),radius:1,y:2)
    }
}
struct Mark:View {
    let visit:Visit?
    var small = false
    var ink:Color {
        guard let v = visit else { return teal }
        return [rust,teal,Color(red:0.16,green:0.25,blue:0.61),Color(red:0.51,green:0.12,blue:0.33),Color(red:0.32,green:0.2,blue:0.49)][v.seed%5]
    }
    var body:some View {
        GeometryReader { geo in
            let h = geo.size.height
            let w = geo.size.width
            let tiny = h < 26 || w < 50 || (small && Double(visit?.country.count ?? 0)*6.4 > w*0.74)
            let shape = ((visit?.seed ?? 0)/5)%4
            ZStack {
                Canvas { g,s in
                    let weight = max(1.5,min(3,h*0.045))
                    for j in 0...1 {
                        if j==1 && h<23 {continue}
                        let inset = (h<15 ? 1:2)+Double(j)*weight*1.65
                        let r = CGRect(origin:.zero,size:s).insetBy(dx:inset,dy:inset)
                        var p = Path()
                        if shape==0 { p.addEllipse(in:r) }
                        else if shape==1 { p.addRoundedRect(in:r,cornerSize:CGSize(width:h*0.19,height:h*0.19)) }
                        else {
                            let d = r.height*(shape==2 ? 0.21:0.43)
                            let a = shape==2 ? d : r.height/2
                            let x = r.minX, y = r.minY, u = r.maxX, v = r.maxY
                            p.addLines([CGPoint(x:x+d,y:y),CGPoint(x:u-d,y:y),CGPoint(x:u,y:y+a),CGPoint(x:u,y:v-a),CGPoint(x:u-d,y:v),CGPoint(x:x+d,y:v),CGPoint(x:x,y:v-a),CGPoint(x:x,y:y+a)])
                            p.closeSubpath()
                        }
                        g.stroke(p,with:.color(ink.opacity(0.9)),lineWidth:j==0 ? weight:weight*0.52)
                    }
                    if !tiny && !small && visit != nil {
                        for y in [h*0.34,h*0.67] {
                            g.fill(Path(CGRect(x:w*0.15,y:y,width:w*0.7,height:1.5)),with:.color(ink.opacity(0.8)))
                        }
                    }
                }
                if let v = visit, !tiny {
                    if small {
                        Text(v.country.uppercased()).font(.system(size:max(10,h*0.23),weight:.black,design:.rounded)).minimumScaleFactor(0.85).frame(width:w*0.74)
                    } else {
                        Group {
                            Text(v.country.count < 12 ? "✦  " + v.country.uppercased() + "  ✦" : v.country.uppercased()).font(.system(size:12,weight:.bold)).frame(width:w*0.64).position(x:w/2,y:h*0.235)
                            Text(v.city.uppercased()).font(.system(size:20,weight:.black,design:.serif)).frame(width:w*0.68).position(x:w/2,y:h*0.5)
                            Text(Atlas.label(v.start).uppercased()).font(.system(size:12,weight:.bold,design:.monospaced)).frame(width:w*0.63).position(x:w/2,y:h*0.785)
                        }.minimumScaleFactor(0.85)
                    }
                } else {
                    Text("✦").font(.system(size:h*0.59,weight:.black))
                }
            }
            .foregroundStyle(ink).lineLimit(1)
            .compositingGroup()
            .shadow(color:ink.opacity(0.44),radius:h<30 ? 0.27:0.62,x:0.26,y:0.22)
            .overlay(Canvas { g,s in
                for i in 0..<Int(w*h/32) {
                    let x = abs(sin(Double(i)*482.71)*4567).truncatingRemainder(dividingBy:w)
                    let y = abs(cos(Double(i)*32.41)*8976).truncatingRemainder(dividingBy:h)
                    g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:Double(i%4)*0.52+0.4,height:1)),with:.color(.black.opacity(0.58)))
                }
            }.blendMode(.destinationOut)).compositingGroup().blendMode(.multiply)
        }
    }
}
struct Strike:ViewModifier {
    var event:UUID?
    var lift:Double = 10
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var phase = 2
    @State private var bleed = 0.0
    @State private var wet = false
    func body(content:Content)->some View {
        let reach = min(3.6,max(0.75,lift*0.68))
        content
            .background {
                if wet {
                    content.blur(radius:0.35+reach*bleed,opaque:false)
                        .opacity(0.84*(1-bleed))
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .compositingGroup()
            .shadow(color:navy.opacity(wet ? 0.42*(1-bleed):0),radius:reach,y:wet ? reach*0.7:0)
            .scaleEffect(x:phase==0 ? 0.48:phase==1 ? 1.07:1,y:phase==0 ? 0.48:phase==1 ? 0.91:1)
            .rotationEffect(.degrees(phase==0 ? -23:0))
            .offset(y:phase==0 ? -lift:0)
            .task(id:reduce ? nil:event){
                wet=false
                bleed=0
                guard event != nil,!reduce else {phase=2;return}
                phase=0
                do {
                    try await Task.sleep(for:.milliseconds(24))
                    withAnimation(.easeIn(duration:0.19)){ phase=1 }
                    try await Task.sleep(for:.milliseconds(195))
                    wet=true
                    try await Task.sleep(for:.milliseconds(20))
                    withAnimation(.easeOut(duration:0.22)){phase=2}
                    withAnimation(.easeOut(duration:0.14)){bleed=0.64}
                    try await Task.sleep(for:.milliseconds(145))
                    withAnimation(.easeOut(duration:0.23)){bleed=1}
                    try await Task.sleep(for:.milliseconds(235))
                    wet=false
                } catch { return }
            }
    }
}
struct AlbumTile:View {
    let c:TileContext
    @ObservedObject var model = Album.shared
    var body:some View {
        let book = c.isPreview ? Ledger(rows:c.previewState == .empty ? [] : Visit.samples) : model.book
        let loading = c.isPreview ? c.previewState == .loading:model.loading
        let error = c.isPreview ? c.previewState == .failed:model.failed
        let unsaved = c.isPreview ? c.previewExample=="Not saved" : !model.warning.isEmpty
        let v = loading || error ? nil:book.ordered.first
        let w = c.size.width, h = c.size.height
        let wide = w>h*1.8
        let label = loading ? "Opening":error ? "Can’t load":unsaved ? "Not saved":"Add visit"
        let noun = book.count==1 ? "country":"countries"
        let event = c.isPreview ? nil:model.impact
        ZStack {
            Paper()
            if wide {
                HStack(spacing:0) {
                    VStack(spacing:h<44 ? -2:0) {
                        if v != nil {
                            Text(String(book.count)).font(.system(size:h<44 ? 14:h*0.46,weight:.black,design:.serif))
                            Text(noun).font(.system(size:max(10,h*0.18),weight:.bold)).fontWidth(.condensed)
                        } else { Text(h<44 && loading ? "Wait":label).font(.system(size:max(10,h*0.21),weight:.bold)).fontWidth(.compressed).minimumScaleFactor(0.93) }
                    }.frame(width:w*0.46)
                    VStack(spacing:1){
                        let available = unsaved && v != nil ? h-14:h
                        Mark(visit:v,small:available<102).frame(width:w*0.44,height:available*0.69)
                            .rotationEffect(.degrees(-6)).modifier(Strike(event:event,lift:available*0.11))
                        if unsaved && v != nil { warningLabel }
                    }
                }
            } else if h>=48 {
                VStack(spacing:0) {
                    HStack(spacing:2){
                        if v != nil {
                            Text(String(book.count)).font(.system(size:w<80 ? 14:17,weight:.black,design:.serif)).fontWidth(.condensed)
                            Text(noun).font(.system(size:10,weight:.bold)).fontWidth(.compressed)
                        } else {Text(label).font(.system(size:12,weight:.bold))}
                    }
                    if unsaved && v != nil { warningLabel }
                    Mark(visit:v,small:true).frame(width:w*0.78,height:h*0.49-(unsaved ? 10:0)).rotationEffect(.degrees(-5)).modifier(Strike(event:event,lift:h*0.07))
                }
            } else {
                Color.clear.overlay { VStack(spacing:h<28 ? -4:-2){
                    HStack(spacing:1){
                        if v != nil {
                            Text(String(book.count)).font(.system(size:h<28 ? 11:14,weight:.black)).fontWidth(.compressed)
                        }
                        Group {
                            Mark(visit:v,small:true).frame(width:h<28 ? 11:18,height:h<28 ? 11:14).modifier(Strike(event:event,lift:1))
                        }
                    }
                    Text(unsaved ? "Not saved":v == nil ? (loading ? "Wait":error ? "Can’t load":"Visits"):noun).font(.system(size:10,weight:.bold)).fontWidth(.compressed)
                        .fixedSize().scaleEffect(x:w<42 ? 0.84:1,y:1).frame(width:w-4)
                } }
            }
        }.lineLimit(1).foregroundStyle(error || (unsaved && h<48 && !wide) ? rust:navy)
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(c.isPopupOpen ? rust:c.isHovered ? teal:.clear,lineWidth:2))
        .brightness(c.isPressed ? -0.15:c.isHovered ? 0.05:0)
        .padding(h<29 ? 0:1).background(navy,in:RoundedRectangle(cornerRadius:8))
        .tileValue(v.map{_ in "\(book.count) \(noun)" + (unsaved ? ", not saved":"")} ?? label)
    }
    var warningLabel:some View {
        Text("Not saved").font(.system(size:10,weight:.bold)).fontWidth(.compressed)
            .foregroundStyle(rust)
    }
}
