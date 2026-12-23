import SwiftUI
import DockMagicKit

let navy=Color(red:0.105,green:0.20,blue:0.29)
let paper=Color(red:1,green:0.966,blue:0.866)
extension Mark {
    var ink:Color {
        switch self {
        case .valid: Color(red:0.015,green:0.39,blue:0.265)
        case .invalid: Color(red:0.72,green:0.145,blue:0.11)
        case .empty,.checking: navy
        default: Color(white:0.32)
        }
    }
    var symbol:String {
        switch self {
        case .valid:"checkmark"
        case .invalid:"xmark"
        case .empty:"plus"
        case .checking:"hourglass"
        case .offline:"wifi.slash"
        default:"minus"
        }
    }
}
struct VatStamp:DockWidget {
    let id="vat-stamp"
    let name="VAT Stamp"
    let symbol="checkmark.seal"
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var tileWidth:TileWidth {.extraWide}
    var popupSizing:PopupSizing {
        let s=CGSize(width:466,height:566)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Invalid","Offline"]}
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Page(c:c)}
}
struct Display {
    var entries:[Stamp]
    var mark:Mark
    var vat:String
    @MainActor init(_ preview:Bool,_ state:PreviewState?,_ example:String?,_ b:Book) {
        if preview {
            let m:Mark = state == .empty ? .empty : state == .failed ? .unavailable : state == .loading ? .checking : example=="Invalid" ? .invalid : example=="Offline" ? .offline : .valid
            mark=m
            vat=m == .empty ? "" : "IE1234567T"
            let first=Stamp(client:UUID(),vat:vat,date:Date(timeIntervalSince1970:1780000000),mark:m,name:m == .valid ? "Juniper Paper Works" : nil,address:m == .valid ? "12 Meadow Quay, Dublin" : nil,reason:m == .unavailable ? "National service unavailable. Recheck later." : m == .offline ? "No connection. Recheck when online." : nil)
            entries = m == .empty || m == .checking ? [] : [first,Stamp(client:UUID(),vat:"DE123456789",date:first.date.addingTimeInterval(-8400),mark:.invalid)]
        } else {
            entries=b.ledger.entries
            let checking=b.pending != nil && b.pending != "Saving"
            mark = !b.ready ? (b.warning.isEmpty ? .checking : .locked) : checking ? .checking : entries.first?.mark ?? .empty
            vat = checking ? b.pending ?? "" : entries.first?.vat ?? ""
        }
    }
    var code:String {String(vat.prefix(2))}
    var verdict:Bool {mark == .valid || mark == .invalid}

}
struct Stock:View {
    var body:some View {
        ZStack {
            LinearGradient(colors:[paper,.init(red:0.94,green:0.875,blue:0.72)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { ctx,s in
                var p=Path()
                for i in stride(from:-36,through:Int(s.height)+36,by:5) {
                    for j in stride(from:0,through:Int(s.width)+3,by:3) {
                        let point=CGPoint(x:Double(j),y:Double(i)+10*sin(Double(j)/21+Double(i)/12))
                        if j==0 {p.move(to:point)} else {p.addLine(to:point)}
                    }
                }
                ctx.stroke(p,with:.color(navy.opacity(0.085)),lineWidth:0.6)
            }.clipped()
        }
    }
}
struct Impression:View {
    let d:Display
    var popup=false
    var strikeID:UUID?
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        GeometryReader { g in
            let slot=g.size
            let w=g.size.width-(popup ? 0 : g.size.height*0.049)
            let h=g.size.height-(popup ? 0 : g.size.width*0.052)
            let ink=d.mark.ink
            let small=h<34
            let wide=w>h*1.55 && w>65
            let border:CGFloat=small ? 1.5 : h>65 ? 2.6 : 2
            let radius=min(12,h*0.22)
            ZStack {
                RoundedRectangle(cornerRadius:radius).strokeBorder(ink,lineWidth:border)
                if h>=39 {
                    RoundedRectangle(cornerRadius:radius-3).inset(by:border+1.6).strokeBorder(ink.opacity(0.84),lineWidth:1)
                }
                if wide && h<38 {
                    HStack(spacing:2) {
                        seal(min(17,h*0.56))
                        if h<32 {
                            Text((d.code.isEmpty ? "VAT" : d.code)+" "+(d.mark == .unavailable ? "No reply" : d.mark == .checking ? "Wait" : d.mark.rawValue)).font(.system(size:11,weight:.black))
                        } else {
                            VStack(spacing:-1){
                                Text("VAT "+d.code).font(.system(size:10,weight:.bold))
                                Text(d.mark == .unavailable ? "No reply" : d.mark.rawValue).font(.system(size:13,weight:.black))
                            }
                        }
                    }.padding(.horizontal,4)
                } else if wide {
                    HStack(spacing:max(3,h*0.08)){
                        seal(min(h*0.64,w*0.28))
                        VStack(spacing:0) {
                            if h>=38 {
                                Text(d.verdict || popup && !d.vat.isEmpty ? "VAT  "+d.vat : d.code+" VAT STAMP").font(.system(size:popup ? 15 : max(10,h*0.175),weight:.bold,design:.monospaced))
                            }
                            Text((h<38 ? "VAT "+d.code+" " : "") + d.mark.rawValue)
                                .font(.system(size: max(12,h*(d.verdict ? (popup ? 0.34 : 0.39) : 0.30)),weight:.black,design:.rounded))
                            if h>=58 && (d.verdict || popup),let e=d.entries.first {
                                Text(e.time).font(.system(size:popup ? 13 : max(10,h*0.16),weight:.bold,design:.monospaced))
                            }
                        }.frame(maxWidth:.infinity)
                    }.padding(.horizontal,h*0.17)
                } else if small {
                    HStack(spacing:1){
                        Text(d.code.isEmpty ? "VAT" : d.code).font(.system(size:10,weight:.black))
                        if w>40 {seal(14)} else if !d.code.isEmpty {Image(systemName:d.mark.symbol).font(.system(size:10,weight:.heavy))}
                    }.padding(.horizontal,3)
                } else {
                    VStack(spacing:0){
                        HStack(spacing:3){
                            if h>=48 {seal(h*0.24)}
                            Text("VAT"+(d.code.isEmpty ? "" : " "+d.code)).font(.system(size:max(10,h*0.18),weight:.heavy))
                        }
                        Text(d.mark == .unavailable ? "No reply" : d.mark.rawValue).font(.system(size:h*0.275,weight:.black,design:.rounded))
                        if h>=56 && d.verdict {Text(d.vat.count>10 ? "…"+String(d.vat.suffix(6)) : d.vat).font(.system(size:max(10,h*0.14),weight:.bold,design:.monospaced))}
                    }.padding(.horizontal,5)
                }
            }.foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.68)
            .frame(width:w,height:h)
            .overlay(WornInk(ink:ink,radius:radius,thickness:border))
            .compositingGroup()
            .overlay(InkDust(ink:ink))
            .mask(LinearGradient(colors:[Color.black,.black.opacity(0.79),.black,.black.opacity(0.89),.black],startPoint:.topLeading,endPoint:.bottomTrailing))
            .compositingGroup()
            .keyframeAnimator(initialValue:Strike(),trigger:reduced ? nil : strikeID) { face,phase in
                let hit = reduced || d.entries.isEmpty || d.mark == .checking ? Strike() : phase
                ZStack {
                    if hit.scale>1 && !popup {
                        // The raised seal and verdict land first, the rails print at contact.
                        HStack(spacing:2) {
                            seal(min(w*0.39,h*0.52))
                            if w>65 && wide {
                                Text(d.mark == .unavailable ? "No reply" : d.mark.rawValue)
                                    .font(.system(size:h*0.40,weight:.black,design:.rounded))
                                    .lineLimit(1).minimumScaleFactor(0.55)
                            }
                        }
                        .frame(width:w*0.69,height:h*0.58)
                        .foregroundStyle(ink)
                        .scaleEffect(hit.scale)
                        .rotationEffect(.degrees(-3.2+hit.tilt))
                    } else {
                        face
                            .shadow(color:ink.opacity(hit.wet),radius:hit.spread*min(1.65,h/45),x:0,y:0)
                            .scaleEffect(x:hit.scale+hit.pressure*0.012,y:hit.scale-hit.pressure*0.085)
                            .rotationEffect(.degrees(-3.2+hit.tilt))
                    }
                }.frame(width:slot.width,height:slot.height)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    MoveKeyframe(1.35)
                    CubicKeyframe(1,duration:0.135,startVelocity:0,endVelocity:-4)
                }
                KeyframeTrack(\.tilt) {
                    MoveKeyframe(-4)
                    LinearKeyframe(0,duration:0.135)
                }
                KeyframeTrack(\.pressure) {
                    LinearKeyframe(0,duration:0.135)
                    LinearKeyframe(1,duration:0.035)
                    CubicKeyframe(0,duration:0.075)
                }
                KeyframeTrack(\.wet) {
                    MoveKeyframe(0)
                    LinearKeyframe(0,duration:0.135)
                    LinearKeyframe(0.92,duration:0.08)
                    CubicKeyframe(0.28,duration:0.32)
                }
                KeyframeTrack(\.spread) {
                    MoveKeyframe(0)
                    LinearKeyframe(0,duration:0.135)
                    CubicKeyframe(1.55,duration:0.16)
                    CubicKeyframe(0.32,duration:0.24)
                }
            }
        }
    }
    func seal(_ size:CGFloat)->some View {
        ZStack {
            Circle().strokeBorder(lineWidth:max(1.5,size*0.065))
            if size>28 {
                Circle().inset(by:size*0.12).stroke(style:StrokeStyle(lineWidth:2,dash:[1.6,2.4]))
            }
            Image(systemName:d.mark.symbol).font(.system(size:size*0.46,weight:.black))
        }.frame(width:size,height:size)
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var b=Book.shared
    var body:some View {
        let d=Display(c.isPreview,c.previewState,c.previewExample,b)
        let shape=RoundedRectangle(cornerRadius:min(14,c.size.height*0.24))
        ZStack {
            Stock().clipShape(shape)
            if c.isHovered {shape.fill(.white.opacity(0.28))}
            if c.isPressed {shape.fill(navy.opacity(0.22))}
            Impression(d:d,strikeID:c.isPreview ? nil : b.lastStrike).padding(c.size.height<32 ? 2 : 3)
            shape.strokeBorder(c.isPopupOpen ? Color.orange : navy.opacity(0.28),lineWidth:c.isPopupOpen ? 2 : 1)
        }.tileValue("VAT "+d.vat+" "+d.mark.rawValue)
        .task{if !c.isPreview {await b.load()}}
    }
}
