import DockMagicKit
import SwiftUI

let honey=Color(red:1,green:0.76,blue:0.36)
let frost=Color(red:0.71,green:0.91,blue:0.86)
let ink=Color(red:0.044,green:0.11,blue:0.115)
let pine=Color(red:0.105,green:0.235,blue:0.231)
struct CarboyLog: DockWidget {
 let id="carboy-log"
 let name="Carboy Log"
 let symbol="drop.fill"
 var handlesGlyphTier:Bool {true}
 var tileWidth:TileWidth {.extraWide}
 var tileChrome:TileChrome {.fullBleed}
 var previewStates:[PreviewState] {[.empty,.loading,.failed]}
 var previewExamples:[String] {["Reading","Batches","Calendar","Active"]}
 var popupSizing:PopupSizing {
  let s=CGSize(width:460,height:600)
  return PopupSizing(preferred:s,min:s,max:s)
 }
 func tile(_ c:TileContext)->some View { Face(c:c) }
 func popup(_ c:PopupContext)->some View { Panel(c:c) }
}
struct Glass:View {
 let batch:Batch?
 var tile:TileContext?
 var popup:PopupContext?
 var body:some View {
  ZStack {
   Canvas { g,size in
    let k=size.height/140
    g.scaleBy(x:k,y:k)
    func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat,_ colors:[Color]){
     g.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:radius),with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:x+w,y:0)))
    }
    let glass=[pine,frost,.white,pine,frost,pine,frost]
    box(36,3,28,16,4,[.brown,honey,.brown])
    box(35,14,30,23,2,glass)
    box(29,11,42,10,4,glass)
    var p=Path()
    p.move(to:CGPoint(x:36,y:28))
    p.addCurve(to:CGPoint(x:5,y:62),control1:CGPoint(x:34,y:40),control2:CGPoint(x:5,y:36))
    p.addLine(to:CGPoint(x:5,y:119))
    p.addQuadCurve(to:CGPoint(x:22,y:135),control:CGPoint(x:5,y:135))
    p.addLine(to:CGPoint(x:78,y:135))
    p.addQuadCurve(to:CGPoint(x:95,y:119),control:CGPoint(x:95,y:135))
    p.addLine(to:CGPoint(x:95,y:62))
    p.addCurve(to:CGPoint(x:64,y:28),control1:CGPoint(x:95,y:36),control2:CGPoint(x:66,y:40))
    p.closeSubpath()
    g.fill(p,with:.linearGradient(Gradient(colors:[pine,frost,pine,ink,pine,frost,pine]),startPoint:.zero,endPoint:CGPoint(x:100,y:0)))
    g.stroke(p,with:.color(frost),lineWidth:3)
    if let b=batch {
     let deep=Color(red:0.46,green:0.135,blue:0.015)
     let mid=Color(red:0.94,green:0.41+0.29*b.activity,blue:0.03)
     box(10,54,80,76,12,[deep,mid,honey,mid,deep])
     g.fill(Path(ellipseIn:CGRect(x:11,y:51,width:78,height:10)),with:.color(honey))
     box(15,60,70,4,2,[deep.opacity(0.3),.white.opacity(0.55),deep.opacity(0.3)])
    }
    if k>0.23 {
     for y:CGFloat in [67,114] {
      box(6,y,88,5,2,[frost,pine.opacity(0.24),.white.opacity(0.32),pine.opacity(0.32),frost])
      box(8,y+4,84,2,1,[ink.opacity(0.45),.brown.opacity(0.26),ink.opacity(0.5)])
     }
    }
    box(14,57,6,59,3,[.white.opacity(0.9),.white.opacity(0.25)])
    box(80,68,5,50,2,[.white.opacity(0.14),.white.opacity(0.55)])
    box(23,125,51,4,2,[.clear,honey.opacity(batch==nil ? 0 : 0.85),.clear])
    var arc=Path()
    arc.move(to:CGPoint(x:19,y:50));arc.addLine(to:CGPoint(x:34,y:40))
    g.stroke(arc,with:.color(.white),style:StrokeStyle(lineWidth:5,lineCap:.round))
   }
   if let b=batch,b.finished==nil {
    if let tile {DMAnimation(tile,fps:12){t in bubbles(b,t)}}
    else if let popup {DMAnimation(popup,fps:20){t in bubbles(b,t)}}
   }
  }.aspectRatio(100.0/140,contentMode:.fit)
 }
 func bubbles(_ b:Batch,_ t:Double)->some View {
  Canvas { g,size in
   let n=Int(b.activity*9)+3
   let k=size.height/140
   for i in 0..<n {
    let f=(t/b.period+Double(i)/Double(n)+0.12).truncatingRemainder(dividingBy:1)
    let x=(31+Double(i*23%39)+3*sin(f*8+Double(i)))*k
    let y=(122-63*f)*k
    let d=max(1.8,k*(4+Double(i%3)*2+f*2))
    let p=Path(ellipseIn:CGRect(x:x-d/2,y:y-d/2,width:d,height:d))
    g.fill(p,with:.linearGradient(Gradient(colors:[.white,.white.opacity(0.22),.brown]),startPoint:CGPoint(x:x,y:y-d/2),endPoint:CGPoint(x:x,y:y+d/2)))
    g.stroke(p,with:.color(.white.opacity(0.84)),lineWidth:max(0.6,k))
   }
  }
 }
}
struct Face:View {
 let c:TileContext
 @ObservedObject var m=Cellar.shared
 var body:some View {
  let state=c.isPreview ? c.previewState : (m.failed ? .failed : m.loading ? .loading : nil)
  let b=c.isPreview ? (state == .empty || state == .loading || state == .failed ? nil : c.previewExample=="Active" ? Book.fast : Book.sample.active) : m.book.active
  let msg=state == .failed ? "Log error" : state == .loading ? "Loading" : "New batch"
  let side=c.edge != .bottom
  let h=c.size.height
  let full=c.tier == .full
  let narrow=side && !full
  let art=Glass(batch:b,tile:c)
  let today = m.today
   HStack(spacing:3){
    if let b {
     if !side && !full {
      art.frame(height:h*0.82)
      VStack(alignment:.leading,spacing:0){
       Text(b.name).truncationMode(.tail).font(.system(size:10,weight:.semibold))
       HStack(spacing:2){
        Text(b.abv).font(.system(size:13,weight:.bold)).foregroundStyle(honey)
        Text(b.age(today)).font(.system(size:10))
       }.fontWidth(.condensed)
      }
     } else if side && full {
      VStack(spacing:0){
       Text(b.name).truncationMode(.tail).font(.system(size:11,weight:.semibold))
       HStack(spacing:1){
        art.frame(height:h*0.42)
        Text(b.age(today)).font(.system(size:11,weight:.medium)).foregroundStyle(frost)
       }
       Text(b.abv).font(.system(size:h*0.26,weight:.bold)).foregroundStyle(honey)
      }
     } else if narrow && h>=30 {
      HStack(spacing:1){
       art.frame(height:h*0.83)
       VStack(spacing:0){

        Text(b.abv).font(.system(size:max(13,h*0.37),weight:.bold)).foregroundStyle(honey)
        Text(b.age(today)).font(.system(size:10))
       }.fontWidth(.condensed).frame(height:h-2)
      }
     } else if narrow {
      VStack(spacing:0){
       HStack(spacing:1){art.frame(height:h*0.47);Text(b.age(today).replacingOccurrences(of:"Day ",with:"D")).font(.system(size:10)).fontWidth(.condensed)}
       Text(b.abv).foregroundStyle(honey).bold().font(.system(size:max(11,h*0.39))).fontWidth(.condensed)
      }
     } else {
      art.frame(height:h*0.91)
      VStack(alignment:.leading,spacing:0){
       Text(b.name).truncationMode(.tail).font(.system(size:max(10,h*0.21),weight:.semibold))
       HStack(alignment:.firstTextBaseline,spacing:3){
        Text(b.abv).font(.system(size:h*0.37,weight:.bold)).foregroundStyle(honey)
        Text("ABV").font(.system(size:max(10,h*0.18),weight:.semibold)).foregroundStyle(frost)
       }.fontWidth(.condensed)
      }
      Spacer(minLength:0)
      Text(b.age(today)).font(.system(size:max(10,h*0.22),weight:.semibold)).foregroundStyle(frost)
     }
    } else {
     if side {
      VStack(spacing:0){art.frame(height:h*0.55);Text(h<38 ? (state == .failed ? "Error" : state == .loading ? "Wait" : "New") : msg).font(.system(size:10))}
     } else {
      art.frame(height:h*0.88)
      VStack(alignment:.leading,spacing:0){Text("Carboy Log").bold();Text(msg).foregroundStyle(honey)}.font(.system(size:max(10,h*0.23)))
     }
    }
   }.lineLimit(1).minimumScaleFactor(0.8).monospacedDigit().padding(.horizontal,side ? 1 : full ? 5 : 2).frame(width:c.size.width,height:h)
  .foregroundStyle(.white).background(LinearGradient(colors:[c.isPressed ? .brown : c.isHovered ? pine.lighter : pine,ink],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:h*0.21))
  .overlay(RoundedRectangle(cornerRadius:h*0.21).strokeBorder(c.isPopupOpen ? honey : frost.opacity(0.3),lineWidth:c.isPopupOpen ? 2 : 1))
  .task{if !c.isPreview {await m.load()}}
 }
}
extension Color { var lighter:Color {Color(red:0.18,green:0.39,blue:0.36)} }
