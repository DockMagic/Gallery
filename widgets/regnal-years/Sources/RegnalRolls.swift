import SwiftUI
import DockMagicKit

struct RegnalRolls: DockWidget {
    let id="regnal-rolls"
    let name="Regnal Rolls"
    let symbol="scroll"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var previewExamples:[String] { ["Joint","William"] }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing:PopupSizing {
        let size=CGSize(width:510,height:622)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Desk(c:c) }
}
@MainActor final class Archive:ObservableObject {
    static let shared=Archive()
    @Published var item:Lookup?
    @Published var opening=0
    @Published var undo:Lookup?
    @Published var state="Opening"
    let key="regnal-rolls.last"
    var saving=false
    init(){ Task { await load() } }
    func load() async {
        do {
            let raw=try await DM.storageGet(key) ?? ""
            item=Lookup.read(raw)
            state=item == nil && !raw.isEmpty ? "Unreadable" : ""
        } catch { state="Unavailable" }
    }
    func set(_ next:Lookup?) {
        undo=next == nil ? item : nil
        if next != nil { opening &+= 1 }
        item=next
        state=""
        save()
    }
    func save(){
        guard !saving else { return }
        saving=true
        Task {
            defer { saving=false }
            repeat {
                let current=item
                guard let raw=current?.encode() ?? (current == nil ? "" : nil) else { state="Unsaved"; return }
                do { try await DM.storageSet(key,raw) }
                catch { if current == item { state="Unsaved"; return } }
                if current == item { state=""; return }
            } while true
        }
    }
}
let ink=Color(red:0.19,green:0.09,blue:0.055)
let redInk=Color(red:0.56,green:0.065,blue:0.066)
let blueInk=Color(red:0.055,green:0.19,blue:0.26)
let leaf=Color(red:0.99,green:0.80,blue:0.34)
let ochre=Color(red:0.63,green:0.36,blue:0.085)
let cream=Color(red:1,green:0.94,blue:0.76)
let paper=LinearGradient(colors:[ochre,Color(red:0.93,green:0.79,blue:0.54),cream,Color(red:0.98,green:0.88,blue:0.67),cream,ochre],startPoint:.leading,endPoint:.trailing)
let metal=LinearGradient(colors:[ochre,leaf,.yellow,ochre],startPoint:.topLeading,endPoint:.bottomTrailing)
func script(_ size:CGFloat)->Font { .custom("Georgia-Bold",size:size) }

struct Roller:View {
    let h:CGFloat
    var body:some View {
        ZStack {
            Capsule().fill(metal).overlay(Capsule().stroke(ink,lineWidth:0.8)).frame(height:h*0.7)
            RoundedRectangle(cornerRadius:h*0.25).fill(LinearGradient(colors:[ochre,cream,.white,leaf,ochre,ink],startPoint:.top,endPoint:.bottom))
                .overlay(HStack {
                    ForEach(0..<2){ i in
                        if i==1 { Spacer() }
                        Rectangle().fill(redInk.gradient).frame(width:max(2,h*0.45)).overlay(Rectangle().stroke(ochre))
                    }
                }.padding(.horizontal,h*0.48))
                .padding(.horizontal,h*0.6)
        }.frame(height:h).shadow(color:ink.opacity(0.48),radius:h*0.09,y:h*0.12)
    }
}
struct Vellum:View {
    var fraction:Double=0
    var body:some View {
        GeometryReader { g in
            let h=min(22,g.size.height*0.14)
            ZStack {
                Rectangle().fill(paper).padding(.horizontal,h*0.94).padding(.vertical,h/2)

                if g.size.height>48 {
                    HStack {
                        ForEach(0..<2){ i in
                            if i==1 { Spacer() }
                            Rectangle().fill(redInk.opacity(0.65)).frame(width:1)
                                .overlay(alignment:.top){
                                    Rectangle().fill(blueInk).frame(width:h*0.47,height:h*0.47).rotationEffect(.degrees(45))
                                        .offset(y:(g.size.height-h*3)*fraction)
                                }
                        }
                    }.padding(.horizontal,h*1.43).padding(.vertical,h*1.23)
                }
            }
        }
    }
}
struct Initial:View {
    let letter:String
    let size:CGFloat
    var body:some View {
        Text(letter).font(script(size*0.78)).foregroundStyle(metal)
            .frame(width:size,height:size*1.13)
            .background(blueInk.gradient)
            .overlay(Rectangle().strokeBorder(metal,lineWidth:2))
            .overlay {
                ForEach([0.0,90,180,270],id:\.self){ a in
                    Circle().fill(leaf).frame(width:size*0.085).offset(x:size*0.39,y:size*0.39).rotationEffect(.degrees(a))
                }
            }
    }
}
func preview(_ s:PreviewState?)->String {
    switch s {
    case .loading: return "Opening"
    case .failed: return "Unavailable"
    case .empty: return "Empty"
    default: return ""
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var book=Archive.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    func smallName(_ s:Span?,_ title:String,_ width:CGFloat,_ short:String)->String {
        guard let s else { return width<46 && title=="Regnal Rolls" ? "Roll" : title }
        if width>=65 { return (s.name=="John" ? "≈ " : "")+short }
        let parts=s.name.split(separator:" ")
        var label=String((parts.first ?? "").prefix(2))
        if parts.count>1 { label+=" "+(parts.last ?? "") }
        if s.name=="Philip & Mary" { return width<45 ? "P&M "+s.number.replacingOccurrences(of:" ",with:"") : s.number+" P&M" }
        if s.name=="William III & Mary II" { label="W&M" }
        return s.number+" "+label
    }
    func subtitle(_ s:Span?,_ item:Lookup?,_ status:String)->String {
        if status=="Unsaved" { return "Unsaved" }
        if let s, s.start/10000 == s.end/10000 { return String(s.start/10000) }
        if let s { return (s.name=="John" ? "≈ " : "")+String(s.start/10000)+"–"+String(s.end/10000) }
        if let item { return Civil.show(item.day) }
        return status=="Opening" || status=="Unavailable" ? "Roll" : "Open roll"
    }
    var body:some View {
        let status=c.isPreview ? preview(c.previewState) : book.state
        let item=c.isPreview ? (status.isEmpty ? Lookup(day:sampleDay(c.previewExample)) : nil) : book.item
        let s=item?.span
        let w=c.size.width
        let h=c.size.height
        let wide=w>h*1.9
        let large=h>=49
        let title=s?.title ?? (item != nil ? "Vacancy" : status == "Opening" ? "Opening" : ["Unavailable","Unreadable"].contains(status) ? "Retry" : "Regnal Rolls")
        let short=title.replacingOccurrences(of:"William III & Mary II",with:"William & Mary")
        let marker:Double=Civil.position(item?.day ?? 11541219)/667.0
        let sub:String=subtitle(s,item,status)
        let line:String=s.map{ ($0.name=="John" ? "≈ " : "")+"Year "+$0.number } ?? (title=="Regnal Rolls" ? "Regnal" : title)
        let name:String=s?.name.replacingOccurrences(of:"William III & Mary II",with:"Wm & Mary") ?? (title=="Regnal Rolls" ? "Rolls" : "Roll")
        let smallest:String=smallName(s,title,w,short)
        ZStack {
            Vellum(fraction:marker)
            if wide && large {
                HStack(spacing:6){
                    Initial(letter:String((s?.name ?? "Regnal").prefix(1)),size:h*0.46)
                    VStack(spacing:1){
                        Text(title).font(title.count>13 ? .custom("AvenirNextCondensed-Bold",size:h*0.27) : script(h*0.27)).foregroundStyle(redInk).minimumScaleFactor(0.58)
                        Text(sub)
                            .font(script(h*0.19)).minimumScaleFactor(0.8)
                    }
                }.padding(.horizontal,h*0.29)
            } else if !wide && h>=38 {
                VStack(spacing:0){
                    Text(line).font(.custom("AvenirNextCondensed-Bold",size:h*0.235))
                    Text(name).font(.custom("AvenirNextCondensed-Bold",size:max(11,h*0.18)))
                }.foregroundStyle(redInk).minimumScaleFactor(0.65).padding(.horizontal,h*0.245)
            } else {
                Text(smallest)
                    .font(.custom("AvenirNextCondensed-Bold",size:w<45 ? 9.5 : w<50 ? 10 : h*0.39)).minimumScaleFactor(0.67).foregroundStyle(redInk).padding(.horizontal,w<50 ? 2 : h*0.20)
            }
        }.modifier(Unroll(trigger:book.opening,instant:reduce || c.isPreview)).foregroundStyle(ink).lineLimit(1).padding(w<50 ? 1 : 2).clipped()
            .brightness(c.isHovered ? 0.07 : 0).saturation(c.isPopupOpen ? 1.65 : 1)
            .scaleEffect(c.isPressed ? 0.89 : c.isPopupOpen ? 0.95 : 1)
            .tileValue(title+" "+(s?.range ?? ""))
    }
}

func sampleDay(_ example:String?)->Int {
    switch example {
    case "Joint": return 15560710
    case "William": return 16941228
    default: return 13380125
    }
}

// Both rollers retain their diameter. The leading cylinder covers the moving cut.
struct Unroll:ViewModifier {
    let trigger:Int
    let instant:Bool
    func body(content:Content)->some View {
        content.keyframeAnimator(initialValue: CGFloat(1), trigger: instant ? 0 : trigger) { sheet, position in
            let progress = instant ? 1 : position
            sheet.mask {
                GeometryReader { g in
                    let h=min(22,g.size.height*0.14)
                    Rectangle().frame(height:h/2+(g.size.height-h)*progress)
                }
            }.overlay {
                GeometryReader { g in
                    let h=min(22,g.size.height*0.14)
                    Roller(h:h)
                    Roller(h:h).offset(y:(g.size.height-h)*progress)
                }.allowsHitTesting(false)
            }
        } keyframes: { _ in
            MoveKeyframe(0)
            CubicKeyframe(1,duration:0.60,endVelocity:0)
            CubicKeyframe(0.988,duration:0.07)
            CubicKeyframe(1,duration:0.09)
        }
    }
}
