import SwiftUI
import DockMagicKit

struct OverdueClothesline:DockWidget {
    let id="overdue-clothesline", name="Overdue Clothesline", symbol="doc.text"
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var handlesGlyphTier:Bool {true}
    var popupSizing:PopupSizing {
        let size=CGSize(width:560,height:700)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Reminder","New invoice","Calendar","Unpin","Flutter"]}
    func tile(_ c:TileContext)->some View {ClothesTile(c:c)}
    func popup(_ c:PopupContext)->some View {Studio(c:c)}
}
let ink=Color(red:0.12,green:0.21,blue:0.22)
let wheat=Color(red:1,green:0.85,blue:0.57)
let coral=Color(red:1,green:0.57,blue:0.43)
let sky=LinearGradient(colors:[Color(red:0.12,green:0.34,blue:0.35),Color(red:0.04,green:0.15,blue:0.2)],startPoint:.topLeading,endPoint:.bottomTrailing)
struct Rag:Shape {
    var wear:Double
    var animatableData:Double {get{wear} set{wear=newValue}}
    func path(in r:CGRect)->Path {
        var p=Path()
        p.move(to:.zero)
        p.addLine(to:CGPoint(x:r.width,y:0))
        let n=max(6,Int(r.width/3)*2)
        for i in (0...n).reversed(){
            let tear=i%2==0 ? 0:Double((i*13)%7+3)/10
            p.addLine(to:CGPoint(x:r.width*Double(i)/Double(n),y:r.height-min(15,r.height*0.43)*wear*tear))
        }
        p.closeSubpath()
        return p
    }
}
func previewFace(_ p:PreviewState?)->String {p == .failed ? "Read error":p == .loading ? "Loading":""}
func shortCash(_ v:Decimal,compact:Bool=false)->String {
    var n=NSDecimalNumber(decimal:v).doubleValue/100
    if n>0 && n<1 {return "<$1"}
    if n<1000 || (!compact && n<10000) {
        return "$"+Int(n.rounded()).formatted(.number.locale(Locale(identifier:"en_US")))
    }
    if compact && n<9950 {return String(format:"$%.1fK",n/1000)}
    for unit in ["","K","M","B","T","Q"] {
        if n<999.5 {return "$"+String(Int(n.rounded()))+unit}
        n/=1000
    }
    return cash(v)
}
struct ClothesTile:View {
    let c:TileContext
    @ObservedObject var store=Ledger.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @ViewBuilder func drawing(_ list:[Invoice],_ now:Int,_ active:Bool)->some View {
        if c.isPreview, let i=list.first, c.previewExample=="Unpin" || c.previewExample=="Flutter" {
            LineArt(items:Array(list.dropFirst()),now:now,flight:Flight(invoice:i,before:list,time:c.previewExample=="Unpin" ? 0.12:0.64))
        } else if let release=store.release, !c.isPreview, !reduce {
            DMAnimation(c,fps:30){ _ in
                LineArt(items:list,now:now,active:active,flight:release.frame())
            }
        } else {
            LineArt(items:list,now:now,active:active)
        }
    }
    var body:some View {
        let now=store.today
        let b=c.isPreview ? (c.previewState == .empty ? Book():Book.sample(now)):store.book
        let face=c.isPreview ? previewFace(c.previewState):store.state
        let list=face.isEmpty ? b.open():[]
        let age=now-(list.first?.due ?? now)
        let late=age>0
        let wide=c.edge == .bottom
        let w=c.size.width,h=c.size.height
        let tiny=h<33
        let full=h>=53
        let active=c.isHovered || c.isPopupOpen
        let title=face.isEmpty ? (list.isEmpty ? "No invoices":late ? "Overdue":age==0 ? "Due today":"On time"):face
        let art=drawing(list,now,active)
        let words=VStack(spacing:0){
            Text(!wide && w<45 ? (title=="Overdue" ? "Late":title=="No invoices" ? "Clear":title=="Loading" ? "Wait":title=="Read error" ? "Error":age==0 ? "Due":"Early"):title)
                .font(.system(size:full ? 11:10,weight:.bold)).foregroundStyle(late ? coral:wheat)
            if late && (wide || !tiny) {
                Text(shortCash(b.total(now))).font(.system(size:full ? (w>200 ? 28:17):13,weight:.heavy,design:.rounded))
                if full {Text(days(age)+" late").font(.system(size:10,weight:.semibold))}
            } else if full && face.isEmpty {Text(list.isEmpty ? "Add invoice":"Invoices").font(.system(size:11,weight:.medium))}
        }.lineLimit(1).minimumScaleFactor(0.85)
        ZStack {
            RoundedRectangle(cornerRadius:8).fill(sky)
            RoundedRectangle(cornerRadius:8).strokeBorder(c.isPressed ? .white:c.isPopupOpen ? wheat:c.isHovered ? coral:.white.opacity(0.18),lineWidth:c.isPressed ? 3:1)
            if !wide && c.tier == .full {
                VStack(spacing:0) {
                    art.frame(height:max(h*0.45,h-32))
                    if late {
                        Text(shortCash(b.total(now)))
                            .font(.system(size:h<61 ? 13:15,weight:.heavy,design:.rounded))
                            .foregroundStyle(coral)
                        Text(days(age)+" late").font(.system(size:10,weight:.semibold))
                    } else {
                        words
                    }
                }.padding(.horizontal,3).lineLimit(1).minimumScaleFactor(0.9)
            } else if !wide && tiny && late {
                VStack(spacing:w>42 ? 0:-2){
                    HStack(spacing:0){
                        art.frame(width:w>42 ? 22:11,height:w>42 ? 15:10)
                        Text("Late").font(.system(size:10,weight:.bold)).foregroundStyle(coral)
                    }
                    Text(shortCash(b.total(now),compact:w<45)).font(.system(size:w>42 ? 12:10.5,weight:.heavy,design:.rounded)).lineLimit(1).minimumScaleFactor(0.9)
                }
            } else if wide {
                HStack(spacing:2){art.frame(width:w*(h<45 ? 0.36:0.48));words.frame(maxWidth:.infinity)}.padding(.horizontal,4).padding(.vertical,1)
            } else {
                VStack(spacing:0){art.frame(height:max(10,h-(full ? 46:tiny ? 13:28)));words}.padding(.horizontal,3)
            }
        }.foregroundStyle(.white).tileValue(title+(late ? " "+cash(b.total(now))+", "+days(age)+" late":""))
    }
}
