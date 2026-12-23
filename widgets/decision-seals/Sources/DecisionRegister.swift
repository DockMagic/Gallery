import SwiftUI
import DockMagicKit

struct DecisionRegister: DockWidget {
    let id="decision-register"
    let name="Decision Register"
    let symbol="book.closed.fill"
    var handlesGlyphTier:Bool{true}
    var tileWidth:TileWidth{.wide}
    var tileChrome:TileChrome{.fullBleed}
    var popupSizing:PopupSizing{
        let s=CGSize(width:548,height:562)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["New decision","History","Calendar","Drop","Contact"]}
    func tile(_ c:TileContext)->some View {Cover(c:c)}
    func popup(_ c:PopupContext)->some View {Pages(c:c)}
}
let ink=Color(red:0.22,green:0.12,blue:0.09)
let wine=Color(red:0.43,green:0.075,blue:0.12)
let gold=Color(red:0.84,green:0.62,blue:0.3)
let ivory=Color(red:1,green:0.955,blue:0.82)
struct Wax:Shape {
    func path(in r:CGRect)->Path{
        var p=Path()
        for i in 0...120 {
            let t=CGFloat(i)*CGFloat.pi/60
            let a=r.width*(0.465+0.022*sin(9*t)+0.014*cos(5*t))
            let point=CGPoint(x:r.midX+a*cos(t),y:r.midY+a*sin(t))
            if i==0 {p.move(to:point)} else {p.addLine(to:point)}
        }
        p.closeSubpath()
        return p
    }
}
struct Seal:View {
    let s:CGFloat
    var number:Int? = nil
    var retired=false
    var wax:Color {retired ? Color(white:0.35):wine}
    var edge:Color {retired ? Color(white:0.78):.orange}
    var body:some View {
        ZStack {
            ForEach([-1,1],id:\.self){i in
                Path{p in
                    p.move(to:CGPoint(x:s*0.4,y:s*0.6))
                    p.addLine(to:CGPoint(x:s*0.68,y:s*0.6))
                    p.addLine(to:CGPoint(x:s*0.6,y:s*1.21))
                    p.addLine(to:CGPoint(x:s*0.46,y:s*1.09))
                    p.addLine(to:CGPoint(x:s*0.29,y:s*1.2))
                }.fill(wax.gradient).rotationEffect(.degrees(Double(i)*21))
            }
            Wax().fill(LinearGradient(colors:[edge,retired ? .gray:.red,wax,Color.black],startPoint:.topLeading,endPoint:.bottomTrailing))
            Wax().stroke(wax,lineWidth:s*0.03)
            Circle().fill(wax.gradient).padding(s*0.135)
            Circle().stroke(edge.opacity(0.85),lineWidth:s*0.032).padding(s*0.14)
            if let number {
                Text("#"+String(number)).font(.system(size:s*0.43,weight:.black,design:.serif))
                    .lineLimit(1).minimumScaleFactor(0.23).frame(width:s*0.66)
                    .foregroundStyle(ivory).shadow(color:ink,radius:0,y:1)
            }else{
                Text("§").font(.system(size:s*0.56,weight:.bold,design:.serif)).foregroundStyle(ivory)
            }
        }.frame(width:s,height:s).shadow(color:ink.opacity(0.4),radius:s*0.035,y:s*0.045)
    }
}
struct BindingPaper:View {
    var spine:CGFloat
    var body:some View{
        ZStack(alignment:.leading){
            RoundedRectangle(cornerRadius:spine*0.55).fill(wine.gradient)
            ForEach([0,1,2],id:\.self){i in
                RoundedRectangle(cornerRadius:spine*0.32)
                    .fill(LinearGradient(colors:[gold,ivory,Color(red:0.95,green:0.84,blue:0.65)],startPoint:.leading,endPoint:.trailing))
                    .overlay(RoundedRectangle(cornerRadius:spine*0.32).stroke(ink.opacity(0.38),lineWidth:0.6))
                    .padding(.leading,spine).padding(.top,1).padding(.trailing,1+CGFloat(i)*spine*0.12).padding(.bottom,1+CGFloat(i)*spine*0.17)
            }
            RoundedRectangle(cornerRadius:spine*0.3).fill(LinearGradient(colors:[wine,Color.red.opacity(0.46),wine,ink],startPoint:.leading,endPoint:.trailing))
                .frame(width:spine*1.16)
                .overlay(VStack{ForEach(0..<3){i in
                    if i>0 {Spacer()}
                    Rectangle().fill(gold.gradient).frame(height:max(1,spine*0.18))
                }}.padding(.vertical,spine))
        }
    }
}
func face(_ state:PreviewState?)->String {
    switch state {case .loading:return "Reading";case .failed:return "Unavailable";default:return ""}
}
struct Cover:View {
    let c:TileContext
    @ObservedObject var m=Ledger.shared
    var body:some View{
        let w=c.size.width,h=c.size.height
        let side=w<h*1.48
        let full=c.tier == .full
        let tiny=c.tier == .glyph
        let b=c.isPreview ? (c.previewState == .empty ? Book():Book.example):m.book
        let pending=b.pending(c.isPreview ? 20260513:m.today)
        let n=pending.count
        let oldest=b.oldest(in:pending)
        let title=oldest.map{b.rows[$0].title.split(whereSeparator:{$0.isWhitespace}).joined(separator:" ")} ?? ""
        let invitation="Seal your first decision"
        let status=c.isPreview ? face(c.previewState):m.state
        let value=status.isEmpty ? (n>999 && !full ? "999+" : "\(n)") : ""
        let label=status.isEmpty ? "Due" : (status=="Unavailable" ? "Error":status=="Unsaved" ? "Save issue":"Reading")
        let s=min(h*0.62,w*(n>99 ? 0.25:0.36))
        ZStack{
            BindingPaper(spine:min(w,h)*0.125)
            if side && full && (oldest==nil || !status.isEmpty) {
                VStack(spacing:2){
                    Seal(s:h*0.35).padding(.bottom,h*0.08)
                    Text(!status.isEmpty ? label : b.rows.isEmpty ? invitation : "Nothing due")
                        .font(.system(size:10,weight:.bold,design:.serif)).lineLimit(2).multilineTextAlignment(.center)
                }.padding(.leading,h*0.16).padding(.trailing,4).padding(.bottom,4)
            }else if status.isEmpty && b.rows.isEmpty {
                HStack(spacing:2){
                    Seal(s:min(h*0.53,w*0.32)).offset(y:-h*0.05)
                    Text(full ? invitation : (w<44 ? "Go":"Start"))
                        .font(.system(size:full ? max(10,h*0.175):10,weight:.bold,design:.serif))
                        .lineLimit(full ? 3:1).minimumScaleFactor(0.85)
                }.padding(.leading,h*0.15).padding(.trailing,3).padding(.bottom,3)
            }else if full, status.isEmpty, let oldest {
                let size=h*(side ? 0.36:0.43)
                VStack(spacing:1){
                    HStack(alignment:.center,spacing:3){
                        Seal(s:size,number:oldest+1).padding(.bottom,size*0.21)
                        Text(value).font(.system(size:h*0.35,weight:.bold,design:.serif)).minimumScaleFactor(0.5)
                        Text("due").font(.system(size:max(10,h*0.19),weight:.bold,design:.serif))
                    }.foregroundStyle(wine)
                    Text(title).font(.system(size:max(10,h*0.18),weight:.semibold,design:.serif))
                        .multilineTextAlignment(.center).lineLimit(side ? 2:1).minimumScaleFactor(0.96)
                }.padding(.leading,h*0.155).padding(.trailing,4).padding(.bottom,h*0.055)
            }else{
                HStack(spacing:1){
                    if !tiny || !value.isEmpty {Seal(s:s).offset(y:-s*0.07)}else{Seal(s:s*0.8)}
                    VStack(spacing:-1){
                        if full {Text("Decisions").bold()}
                        if !value.isEmpty {Text(value).font(.system(size:h*(tiny ? 0.52:0.43),weight:.bold,design:.serif)).minimumScaleFactor(0.45)}
                        if !tiny || value.isEmpty {Text(full || status.isEmpty ? label : (label=="Reading" ? "Read":"!"))}
                    }.font(.system(size:max(10,h*0.18),weight:.medium,design:.serif)).minimumScaleFactor(0.8)
                }.padding(.leading,h*0.15).padding(.trailing,4).padding(.bottom,2)
            }
        }.foregroundStyle(ink).frame(width:w,height:h)
        .overlay(RoundedRectangle(cornerRadius:6).stroke(c.isPopupOpen ? gold:.clear,lineWidth:2))
        .brightness(c.isPressed ? -0.16:c.isHovered ? 0.09:0)
        .tileValue(status.isEmpty ? (b.rows.isEmpty ? invitation : "\(n) decisions due"+(oldest.map{", #\($0+1) "+title} ?? "")):status)
        .task{if !c.isPreview {await m.load()}}
    }
}
