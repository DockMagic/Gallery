import DockMagicKit
import SwiftUI
import AppKit

struct ScratchKit: DockWidget {
    let id="scratch-kit", name="Scratch Kit", symbol="shippingbox"
    var tileWidth:TileWidth { .extraWide }
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing:PopupSizing {let s=CGSize(width:512,height:600);return PopupSizing(preferred:s,min:s,max:s)}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Record"]}
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Desk(c:c) }
}
func pigment(_ x:Int)->Color {Color(red:Double(x>>16 & 255)/255,green:Double(x>>8 & 255)/255,blue:Double(x & 255)/255)}
let ink=pigment(0x352012), paper=pigment(0xffedc5), brass=pigment(0xe5ae54)
func type(_ n:CGFloat)->Font {.system(size:n,weight:.semibold,design:.monospaced)}
struct Wood:View {
    var body:some View {
        Canvas { g,s in
            for i in 0..<Int(s.height/3){
                var p=Path()
                let y=CGFloat(i)*3
                p.move(to:.init(x:0,y:y))
                p.addCurve(to:.init(x:s.width,y:y),control1:.init(x:s.width*0.3,y:y+sin(y)*9),control2:.init(x:s.width*0.7,y:y-5))
                g.stroke(p,with:.color((i%3==0 ? paper : ink).opacity(0.18)),lineWidth:i%4==0 ? 2:1)
            }
        }.background(LinearGradient(colors:[pigment(0xcf874c),pigment(0x854221),pigment(0xaf6031),pigment(0x70361c)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(LinearGradient(colors:[paper.opacity(0.6),ink],startPoint:.top,endPoint:.bottom),lineWidth:2)).clipShape(RoundedRectangle(cornerRadius:6))
    }
}
struct Felt:View {
    var body:some View {
        RoundedRectangle(cornerRadius:3).fill(RadialGradient(colors:[pigment(0x285c50),pigment(0x122f2c)],center:.center,startRadius:1,endRadius:95))
            .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(LinearGradient(colors:[ink,brass.opacity(0.72)],startPoint:.top,endPoint:.bottom),lineWidth:2))
    }
}
struct Tag:View {
    var body:some View {
        RoundedRectangle(cornerRadius:3).fill(LinearGradient(colors:[paper,pigment(0xfff6dd),paper],startPoint:.leading,endPoint:.trailing))
            .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(LinearGradient(colors:[pigment(0xffdb86),pigment(0x90541e),brass],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:2))
            .shadow(color:ink.opacity(0.7),radius:1,y:1)
    }
}
struct Rock:View {
    let m:Mineral
    var body:some View {
        Canvas { g,s in
            let u=min(s.width,s.height)/108
            g.translateBy(x:(s.width-100*u)/2,y:(s.height-100*u)/2)
            g.scaleBy(x:u,y:u)
            func face(_ a:[CGFloat],_ color:Color){
                var p=Path()
                for i in stride(from:0,to:a.count-1,by:2){
                    let pt=CGPoint(x:a[i],y:a[i+1])
                    if i==0 {p.move(to:pt)}else{p.addLine(to:pt)}
                }
                p.closeSubpath();g.fill(p,with:.color(color))
            }
            func crystal(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ lean:CGFloat){
                let base=pigment(m.color)
                let old=g
                g.translateBy(x:x,y:y);g.rotate(by:.degrees(lean))
                g.scaleBy(x:w/50,y:h/80)
                let peak:CGFloat=m.shine.contains("Metallic") ? 20:0
                face([0,-57,21,-80+peak,50,-62,48,-10,27,0,2,-9],base)
                face([0,-57,21,-80+peak,18,-48],.white.opacity(0.75))
                face([21,-80+peak,50,-62,18,-48],.white.opacity(0.36))
                face([18,-48,50,-62,48,-10,27,0],.black.opacity(0.24))
                face([33,-54,50,-62,48,-10],.black.opacity(0.29))
                face([0,-57,18,-48,2,-9],.white.opacity(0.29))
                face([18,-48,22,-49,27,0],.white.opacity(0.7))
                face([2,-9,20,-23,48,-10,27,0],.black.opacity(0.19))
                g=old
            }
            g.fill(Path(ellipseIn:CGRect(x:9,y:72,width:82,height:23)),with:.color(.black.opacity(0.42)))
            if m.shine.contains("Metallic") || m.high<=3 {
                crystal(12,65,53,58,-7)
                crystal(39,89,52,64,5)
                crystal(9,87,36,35,8)
                return
            }
            crystal(46,86,30,57,26)
            crystal(30,88,40,CGFloat(61+m.high*2.5),-6)
            crystal(22,91,31,44,-22)
            crystal(51,94,24,33,14)
        }
    }
}
struct Rack:View {
    let items:[Mineral]
    let width:CGFloat, height:CGFloat
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let unit=max(1,min(width-23,height,34))
        let n=max(1,Int((width-23)/unit))
        let shown=Array(items.prefix(n))
        HStack(spacing:0){
            ForEach(shown){m in
                Rock(m:m).frame(width:unit,height:height)
                    .transition(reduce ? .identity:.offset(x:-width,y:0))
            }
            if items.count>n {Text("+\(items.count-n)").font(type(10))}
            if items.isEmpty {Text("None").font(type(10))}
        }.foregroundStyle(paper).frame(width:width,height:height).clipped()
        .animation(reduce ? nil:.easeInOut(duration:0.32),value:items)
    }
}
func sampleBook(_ state:PreviewState?,_ example:String?)->Book {
    if state == .empty || state == .loading || state == .failed {return Book()}
    let q=Find(name:"Quartz",note:"Violet points in a white seam")
    return Book(finds:[q],clues:Clues(finger:"No",coin:"No",nail:"No",shine:"Glassy"),draft:example=="Record" ? q:nil)
}
struct DrawerNotice:Equatable {
    let title:String, action:String, compact:String
    init?(_ book:Book, status:String, open:Bool) {
        switch status {
        case "Loading": (title,action,compact)=("Loading","Scratch Kit","Loading")
        case "Read error": (title,action,compact)=("Read error","Open to retry","Retry")
        case "Unsaved": (title,action,compact)=("Save failed","Open to retry","Retry")
        case "Storage full": (title,action,compact)=("Storage full","Free space","Full")
        default:
            guard book.finds.isEmpty, !(open && book.clues != Clues()) else{return nil}
            (title,action,compact)=("Scratch Kit","Test a rock","Test")
        }
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var store=Cabinet.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let b=c.isPreview ? sampleBook(c.previewState,c.previewExample):store.book
        let status=c.isPreview ? (c.previewState == .loading ? "Loading":c.previewState == .failed ? "Read error":"Ready"):store.status
        let item=b.newest
        let title=item?.name ?? "Scratch Kit"
        let notice=DrawerNotice(b,status:status,open:c.isPopupOpen)
        let w=c.size.width,h=c.size.height
        let wide=w>h*1.65
        let tall=h>=54
        let rack=c.isPopupOpen && notice==nil
        let rocks=rack ? b.clues.matches : [item?.stone].compactMap{$0}
        let rw=wide ? max(20,w*0.43-6):w-6
        let rh=wide ? h-8:max(8,h-(tall ? 40:19))
        let size=min(24,max(11,h*0.29))
        Group {
            if let notice {
                noticeView(notice,w,h,wide)
            }else if wide {
                HStack(spacing:3){
                    picture(rocks,rw,rh,rack)
                    label(title,item,status,size,h>=36,w-rw-11)
                }.padding(4)
            }else{
                VStack(spacing:1){
                    picture(rocks,rw,rh,rack)
                    label(title,item,status,min(size,15),tall,w-2)
                }.padding(1)
            }
        }.frame(width:w,height:h).background(Wood())
        .brightness(c.isPressed ? -0.15:c.isHovered ? 0.11:0)
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(brass,lineWidth:c.isPopupOpen ? 2:0))
        .tileValue(notice.map{$0.title+" · "+$0.action} ?? (title+" "+(item?.label ?? "Test a rock")))
        .task {if !c.isPreview && store.status=="Loading"{await store.load()}}
    }
    func noticeView(_ n:DrawerNotice,_ w:CGFloat,_ h:CGFloat,_ wide:Bool)->some View {
        let inset:CGFloat=min(5,min(w,h)*0.07)
        let width=wide ? w*0.60-inset:w-2*inset
        let detail=h >= (wide ? 32:46)
        let shortError=n.compact=="Retry" || n.compact=="Full"
        let font=min(n.title=="Loading" ? 16:21,max(11,min(width*0.15,h*0.25)))
        let label=VStack(spacing:1){
            fitted(detail ? n.title:n.compact,font,width-6)
            if detail {fitted(n.action,max(10,font*0.77),width-6)}
        }.foregroundStyle(ink).frame(width:width).frame(maxHeight:.infinity).background(Tag())
        let span=min(88,wide ? w*0.4-3*inset:w-4*inset)
        let scale=max(0.01,min(1,span/44,h*0.32/18))
        let pull=Pull().frame(width:span/scale,height:min(26,span*0.4,h*0.32)/scale).scaleEffect(scale).frame(width:span,height:min(26,span*0.4,h*0.32))
        return Group {
            if !detail && shortError {
                VStack(spacing:0){
                    fitted(n.title,10,width-4).foregroundStyle(paper).frame(maxHeight:.infinity)
                    fitted(n.compact=="Retry" ? "Retry":"Free space",10,width-4).foregroundStyle(paper).frame(maxHeight:.infinity)
                }.background(Felt())
            }else if wide {
                HStack(spacing:0){pull.frame(maxWidth:.infinity);label}
            }else{
                VStack(spacing:0){pull.frame(height:h*0.39);label}
            }
        }.padding(inset)
    }
    func picture(_ stones:[Mineral],_ w:CGFloat,_ h:CGFloat,_ rack:Bool)->some View {
        Group {
            if rack && w>=44 && h>=13 {Rack(items:stones,width:w,height:h)}
            else if let m=stones.first {Rock(m:m).id(stones.map(\.id)).transition(reduce ? .identity:.offset(x:-w))}
            else {Text("None").font(type(10)).foregroundStyle(paper)}
        }.frame(width:w,height:h).background(Felt()).clipped()
        .animation(reduce ? nil:.easeInOut(duration:0.32),value:stones.map(\.id))
    }
    func label(_ title:String,_ item:Find?,_ status:String,_ size:CGFloat,_ detail:Bool,_ width:CGFloat)->some View {
        VStack(spacing:0){
            fitted(width<40 && item==nil ? (status=="Ready" ? "Rocks":status=="Loading" ? "Wait":"Error"):title,status=="Ready" ? size:11,width-6)
            if detail && status=="Ready" {fitted(item?.label ?? "Test a rock",max(10,size*0.66),width-6)}
            if width>122 && c.size.height>=90 {Pull().frame(width:72,height:22).padding(.top,7)}
        }.lineLimit(1).foregroundStyle(ink).padding(.horizontal,3).frame(width:width).frame(maxHeight:.infinity).background(Tag())
    }
    func fitted(_ str:String,_ size:CGFloat,_ available:CGFloat)->some View {
        let font=NSFont(name:"Georgia-Bold",size:size) ?? NSFont.boldSystemFont(ofSize:size)
        let needed=(str as NSString).size(withAttributes:[.font:font]).width+1
        return Text(str).font(Font(font)).fixedSize().scaleEffect(x:min(1,available/needed),y:1).frame(width:available)
    }
}

struct Pull:View {
    let metal=LinearGradient(colors:[pigment(0x774119),brass,paper,pigment(0xc98934),pigment(0x693714)],startPoint:.top,endPoint:.bottom)
    var body:some View {
        ZStack {
            Capsule().fill(metal).shadow(color:ink,radius:1,y:2)
            Capsule().fill(ink).padding(.horizontal,12).padding(.vertical,4)
            Capsule().fill(metal).padding(.horizontal,10).frame(height:9).offset(y:3)
            HStack {
                ForEach(0..<2,id:\.self){i in
                    if i==1 {Spacer()}
                    Circle().fill(metal).frame(width:7,height:7).overlay(Rectangle().fill(ink).frame(width:5,height:1).rotationEffect(.degrees(40)))
                }
            }.padding(.horizontal,4)
        }
    }
}
