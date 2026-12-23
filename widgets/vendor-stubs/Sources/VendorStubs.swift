import DockMagicKit
import SwiftUI

let ink=Color(red:0.13,green:0.23,blue:0.20)
let cream=Color(red:1,green:0.96,blue:0.84)
let blush=Color(red:1,green:0.73,blue:0.65)
let berry=Color(red:0.58,green:0.15,blue:0.21)
let sage=Color(red:0.73,green:0.84,blue:0.69)
struct Ticket:Shape {
    func path(in r:CGRect)->Path {
        var p=Path(roundedRect:r,cornerRadius:4)
        for x in [r.minX,r.maxX] {
            for i in 0..<Int(r.height/7) {
                p.addEllipse(in:CGRect(x:x-1.7,y:2+CGFloat(i)*7,width:3.4,height:3.4))
            }
        }
        return p
    }
}
extension View {
    func paper(_ color:Color=cream)->some View {
        background(color).clipShape(Ticket(),style:FillStyle(eoFill:true)).shadow(color:.black.opacity(0.18),radius:2,y:2)
    }
}
struct Spike:View {
    var body:some View {
        Canvas {g,size in
            let z=min(size.width,size.height)/100
            g.translateBy(x:(size.width-100*z)/2,y:(size.height-100*z)/2)
            g.scaleBy(x:z,y:z)
            func oval(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ color:Color,_ angle:Double=0){
                var a=g
                a.translateBy(x:x,y:y)
                a.rotate(by:.degrees(angle))
                a.fill(Path(ellipseIn:CGRect(x:-w/2,y:-h/2,width:w,height:h)),with:.color(color))
            }
            oval(52,91,82,13,.black.opacity(0.3))
            oval(50,86,72,18,Color.brown)
            oval(50,83,72,17,.yellow.opacity(0.65))
            for (x,y,a) in [(18,40,-32),(31,29,14),(75,32,42),(88,48,67),(8,56,-46)] {
                oval(CGFloat(x),CGFloat(y),13,35,sage,Double(a))
                oval(CGFloat(x),CGFloat(y),2,31,ink.opacity(0.42),Double(a))
            }
            for (x,y) in [(24.0,42.0),(77,46),(63,25)] {
                for k in 0..<6 {
                    let a=Double(k)*Double.pi/3
                    oval(x+cos(a)*8,y+sin(a)*8,14,14,k%2==0 ? blush : .pink)
                }
                oval(x,y,14,14,berry)
                oval(x-1,y,8,7,blush)
                oval(x,y,4,4,berry)
            }
            for (i,color) in [blush,sage,cream,blush,cream].enumerated(){
                var a=g
                a.translateBy(x:50,y:76-CGFloat(i)*5)
                a.rotate(by:.degrees([5,-7,2,8,-5][i]))
                let rect=CGRect(x:-39,y:-10,width:78,height:22)
                let path=Path(roundedRect:rect,cornerRadius:2)
                a.fill(path,with:.color(color))
                a.stroke(path,with:.color(ink.opacity(0.6)),lineWidth:1)
                for j in 0..<5 {a.fill(Path(ellipseIn:CGRect(x:21,y:-9+CGFloat(j)*4,width:2,height:2)),with:.color(ink))}
                a.fill(Path(CGRect(x:-32,y:-4,width:20,height:2)),with:.color(berry))
                a.fill(Path(CGRect(x:-32,y:1,width:13,height:2)),with:.color(berry))
            }
            oval(50,56,10,5,ink)
            var p=Path()
            p.move(to:CGPoint(x:47,y:56))
            p.addLine(to:CGPoint(x:50,y:1))
            p.addLine(to:CGPoint(x:53,y:56))
            p.closeSubpath()
            g.fill(p,with:.linearGradient(Gradient(colors:[.brown,.white,.orange,.brown]),startPoint:CGPoint(x:47,y:0),endPoint:CGPoint(x:53,y:0)))
            g.stroke(p,with:.color(ink),lineWidth:0.7)
        }.aspectRatio(1,contentMode:.fit)
    }
}
struct VendorStubs:DockWidget {
    let id="vendor-stubs",name="Vendor Stubs",symbol="ticket"
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var handlesGlyphTier:Bool {true}
    var popupSizing:PopupSizing {PopupSizing(preferred:CGSize(width:444,height:552),min:CGSize(width:444,height:552),max:CGSize(width:444,height:552))}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Overdue","New supplier"]}
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Counter(c:c)}
}
func example(_ state:PreviewState?,_ mode:String?)->Book {
    var b=state == .empty ? Book() : Book.sample
    if mode=="Overdue", !b.vendors.isEmpty {b.vendors[0].rows[0].due=Terms.iso(Date().addingTimeInterval(-172800))}
    if mode=="New supplier" {b.draft=Vendor(rows:[Stub()])}
    return b
}
struct Face:View {
    let c:TileContext
    @ObservedObject var m=Ledger.shared
    var body:some View {
        let b=c.isPreview ? example(c.previewState,c.previewExample):m.book
        let failed=c.isPreview ? c.previewState == .failed:m.failed || m.unsaved
        let loading=c.isPreview ? c.previewState == .loading : !m.ready
        let item=b.queue.first
        let n=Terms.days(item?.stub.due ?? "",from:m.today)
        let full=c.tier == .full
        let wide=c.size.width>c.size.height*1.7
        let status=failed ? "Check" : loading ? "Loading" : item==nil ? (b.vendors.isEmpty ? "Add supplier":"All paid") : ""
        let h=c.size.height
        let w=c.size.width
        HStack(spacing:0){
            if wide {Spike().frame(width:min(w*0.34,h-4),height:h-4)}
            VStack(spacing:0){
                if !wide && (full || (status != "" && h>34)) {Spike().frame(height:full && status=="" ? h*0.22:h*0.51)}
                if !wide && h<=34 {
                    HStack(spacing:0) {
                        Spike().frame(width:h<=28 ? 8:14)
                        if status=="" && n>0 && n<1000 {
                            VStack(spacing:h<=28 ? -4:-1) {
                                Text(String(n)).font(.system(size:h<=28 ? 11:13,weight:.bold))
                                Text(n==1 ? "day":"days").font(.system(size:10,weight:.medium)).tracking(-0.5)
                            }
                        } else {
                            Text(status != "" ? (failed ? "Fix":loading ? "Wait":b.vendors.isEmpty ? "Add":"Paid") : n<0 ? "Late":n==0 ? "Due":"2y+").font(.system(size:10,weight:.bold)).tracking(-0.5)
                        }
                    }.fixedSize()
                } else if status != "" {
                    if wide && full {Text("Vendor Stubs").font(.system(size:13,weight:.bold,design:.serif))}
                    Text(w<60 ? (failed ? "Fix":loading ? "Wait":b.vendors.isEmpty ? "Add":"Paid"):status).font(.system(size:full ? 12:10,weight:.bold))
                } else if let item {
                    if full {Text(item.vendor.name).font(.system(size:max(10,h*0.15),weight:.bold,design:.serif))}
                    if full || (wide && h>=35) {
                        ViewThatFits(in:.horizontal){
                            Text(b.money(item.stub.cents)).font(.system(size:full ? max(17,h*0.26):13,weight:.bold,design:.serif)).fixedSize()
                            Text(b.money(item.stub.cents)).font(.system(size:10,weight:.bold)).fixedSize()
                            Text("Payment").font(.system(size:10,weight:.bold))
                        }
                    }
                    HStack(spacing:1){
                        if !wide && !full {Spike().frame(width:w*0.23)}
                        ViewThatFits(in:.horizontal){
                            Text(Terms.label(n)).font(.system(size:full ? max(10,h*0.145):wide ? 11:10,weight:.bold)).fixedSize()
                            Text(n<0 ? "Late":n==0 ? "Due": "\(n)d").font(.system(size:h<=28 ? 11:13,weight:.bold)).fixedSize()
                            Text(n<0 ? "Late" : "Due")
                        }.font(.system(size:full ? max(10,h*0.145):h<32 ? 11:13,weight:.bold))
                        .foregroundStyle(n<0 ? berry:ink)
                    }
                }
            }.padding(.horizontal,h<=34 ? 1:3).frame(maxWidth:.infinity,maxHeight:.infinity)
            .paper(c.isPopupOpen ? sage:c.isHovered ? blush:cream)
        }.lineLimit(1).foregroundStyle(ink).padding(h<=28 ? 0:2).background(ink).brightness(c.isPressed ? -0.12:0)
    }
}
