import SwiftUI
import DockMagicKit

struct KrautCrock: DockWidget {
    let id = "kraut-crock", name = "Kraut Crock", symbol = "waterbottle"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool {true}
    var popupSizing:PopupSizing {
        let size = CGSize(width:430,height:510)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["New batch","Open jar","Cellar"]}
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Shelf(c:c) }
}
let ink = Color(red:0.075,green:0.15,blue:0.16)
let chalk = Color(red:1,green:0.96,blue:0.84)
let mint = Color(red:0.66,green:0.85,blue:0.77)
let honey = Color(red:1,green:0.76,blue:0.46)
func hand(_ n:CGFloat)->Font { .custom("ChalkboardSE-Bold",size:n) }
struct Wood:View {
    var body:some View {
        LinearGradient(colors:[honey,Color.brown,Color.brown.opacity(0.6),.black.opacity(0.6)],startPoint:.top,endPoint:.bottom)
            .overlay(alignment:.top){Rectangle().fill(chalk.opacity(0.45)).frame(height:1)}
    }
}
struct Pot:View {
    var blue = false
    var open = false
    var compact = false
    var bare = false
    var body:some View {
        Canvas { ctx,s in
            ctx.scaleBy(x:s.width/100,y:s.height/100)
            let clay = blue ? [0x355657,0x709691,0xb1c9b7,0x91b4a7,0x567876,0x2e5056] : [0x885638,0xd3a26b,0xffe7b8,0xf1d19f,0xc59562,0x78482f]
            let glaze = [0x39211f,0x78402b,0xbe7244,0x914b32,0x622f22,0x321f20]
            func shade(_ list:[Int])->GraphicsContext.Shading {
                .linearGradient(Gradient(colors:list.map{Color(red:Double($0>>16)/255,green:Double(($0>>8)&255)/255,blue:Double($0&255)/255)}),startPoint:.init(x:4,y:0),endPoint:.init(x:96,y:0))
            }
            func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat,_ fill:GraphicsContext.Shading) {
                ctx.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:fill)
            }
            box(9,93,82,7,4,.color(.black.opacity(0.4)))
            box(0,31,100,16,7,shade(glaze))
            box(12,81,76,17,6,shade(clay))
            box(6,21,88,74,16,shade(clay))
            var grain = Grain()
            if s.height > 40 {
                for _ in 0..<470 {
                    let x = 10+grain.next()*80, y = 29+grain.next()*62
                    let d = 0.28+grain.next()*1.05
                    box(x,y,d,d*0.8,d/2,.color((grain.next()>0.26 ? pigment(0x392a21):chalk).opacity(0.46)))
                }
            }
            box(13,32,5,47,2.5,.color(.white.opacity(0.24)))
            box(19,33,2,12,1,.color(.white.opacity(0.5)))
            for y:CGFloat in [85,88] { box(8,y,84,1.3,0.7,.color(ink.opacity(0.72))) }
            box(7,19,86,11,5,shade(glaze))
            box(11,21,25,2,1,.color(chalk.opacity(0.6)))
            box(10,29,80,2,1,.color(.black.opacity(0.22)))
            if open {
                func oval(_ rect:CGRect,_ color:Color) {
                    ctx.fill(Path(ellipseIn:rect),with:.color(color))
                }
                oval(CGRect(x:7,y:10,width:86,height:17),pigment(0xc38150))
                oval(CGRect(x:10,y:11,width:80,height:15),pigment(0x311e15))
                oval(CGRect(x:13,y:14,width:74,height:11),pigment(0x9daa57))
                oval(CGRect(x:22,y:16,width:47,height:5),pigment(0xe3d879))
                box(21,20,15,1,0.5,.color(chalk))
            } else {
                box(39,2,22,13,6,shade(glaze))
                box(16,10,68,10,5,shade(glaze))
                box(22,11,40,1.5,1,.color(honey.opacity(0.55)))
            }
            if bare {
                for y:CGFloat in [45,68] { box(6,y,88,4,1,.color(ink.opacity(0.8))) }
                for x in stride(from:15,through:85,by:14) {
                    box(CGFloat(x)-3,55,6,6,3,.color(ink.opacity(0.75)))
                }
                return
            }
            let small = s.height < 42 || compact
            let left:CGFloat = small ? 5:11
            let top:CGFloat = small ? 33:39
            let height:CGFloat = small ? 51:42
            let width = 100-2*left
            func cord(_ path:Path) {
                ctx.stroke(path,with:.color(pigment(0x623d21)),lineWidth:2.5)
                ctx.stroke(path,with:.color(pigment(0xeacf93)),lineWidth:1.45)
                ctx.stroke(path,with:.color(.brown.opacity(0.7)),style:StrokeStyle(lineWidth:1.4,dash:[0.6,1.4]))
            }
            var rope = Path()
            rope.move(to:.init(x:8,y:30))
            rope.addQuadCurve(to:.init(x:92,y:30),control:.init(x:47,y:36))
            cord(rope)
            box(left+1,top+2,width,height,3,.color(.black.opacity(0.32)))
            box(left,top,width,height,3,.color(pigment(0x483326)))
            box(left+1,top+1,width-2,height-2,2,.color(pigment(0x293632)))
            if !small {
                for _ in 0..<125 {
                    let x = left+3+grain.next()*(width-12)
                    let y = top+3+grain.next()*(height-6)
                    box(x,y,1+grain.next()*6,grain.next(),0.3,.color(chalk.opacity(0.08)))
                }
                for _ in 0..<2 {
                    var edge = Path()
                    for i in 0..<120 {
                        let a = CGFloat(i%30)/30
                        let side = i/30
                        let u:CGFloat = side == 0 ? a:side == 1 ? 1:side == 2 ? 1-a:0
                        let v:CGFloat = side == 0 ? 0:side == 1 ? a:side == 2 ? 1:1-a
                        let point = CGPoint(x:left+2.4+u*(width-5)+grain.next(),y:top+2.4+v*(height-5)+grain.next())
                        if i == 0 {edge.move(to:point)} else {edge.addLine(to:point)}
                    }
                    edge.closeSubpath()
                    ctx.stroke(edge,with:.color(chalk.opacity(0.57)),lineWidth:0.67)
                }
                for x:CGFloat in [19,81] {
                    box(x-2.1,42,4.2,4.2,2.1,.color(.black))
                    var tie = Path()
                    tie.move(to:.init(x:50,y:32))
                    tie.addLine(to:.init(x:x,y:44))
                    cord(tie)
                }
                box(47,30,6,5,2,.color(honey))
            }
        }
    }
}
struct Lid:View {
    var body:some View {
        let glaze = LinearGradient(colors:[0x442319,0xb86d3f,0x814026,0x38211c].map(pigment),startPoint:.leading,endPoint:.trailing)
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            Capsule().fill(glaze).frame(width:w*0.3,height:h*0.68).position(x:w/2,y:h*0.35)
            Capsule().fill(glaze).frame(height:h*0.57).position(x:w/2,y:h*0.7)
            Capsule().fill(honey.opacity(0.65)).frame(width:w*0.46,height:1.5).position(x:w*0.34,y:h*0.48)
        }
    }
}
struct Fizz:View {
    let index:Int
    let size:CGSize
    let preview:Bool
    @State var rise = false
    var body:some View {
        let d = CGFloat([9,14,7,11,6][index])
        let x = size.width*(0.29+CGFloat(index)*0.115)
        let y = size.height*0.19
        Circle().fill(LinearGradient(colors:[chalk,mint,pigment(0x509e83)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Circle().fill(.white).frame(width:d*0.33).offset(x:-d*0.15,y:-d*0.2))
            .frame(width:d,height:d)
            .position(x:x+(rise ? (index%2 == 0 ? 6:-4):0),y:preview ? y-CGFloat([7,25,13,31,6][index]):rise ? -8:y)
            .opacity(preview ? 1:rise ? 0:1)
            .onAppear {
                if !preview {
                    withAnimation(.easeIn(duration:0.85).delay(Double(index)*0.105)) {rise = true}
                }
            }
    }
}
struct Crock:View {
    var label:String
    var blue = false
    var opened = false
    var preview = false
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var lifted = false
    @State var resting = false
    var body:some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let down = resting || preview || reduced
            ZStack {
                Pot(blue:blue,open:opened)
                Text(label).font(hand(max(11,min(h*0.272,w*0.24)))).foregroundStyle(chalk).lineLimit(1).minimumScaleFactor(0.38)
                    .frame(width:w*(h < 42 ? 0.85:0.69)).position(x:w/2,y:h*0.585)
                if opened {
                    if (down || lifted) && !reduced {
                        ForEach(0..<5,id:\.self) { i in Fizz(index:i,size:g.size,preview:preview) }
                    }
                    Lid().frame(width:w*0.71,height:h*0.18)
                        .rotationEffect(.degrees(down ? -74 : lifted ? -9:0))
                        .position(x:w*(down ? -0.044 : lifted ? 0.175:0.5),y:h*(down ? 0.644 : lifted ? 0.033:0.106))
                }
            }.onAppear {
                if opened && !reduced && !preview {
                    withAnimation(.easeOut(duration:0.32)) {lifted = true} completion: {
                        withAnimation(.easeInOut(duration:0.46)) { resting = true }
                    }
                }
            }
        }
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var store = Pantry.shared
    var body:some View {
        let h = c.size.height, w = c.size.width
        let full = c.tier == .full, horizontal = w/h > 2
        let jar = c.isPreview ? (c.previewState == .empty || c.previewState == .failed || c.previewState == .loading ? nil:Pantry.example.active.first) : store.book.active.first
        let fail = c.isPreview ? c.previewState == .failed:store.failed
        let wait = c.isPreview ? c.previewState == .loading:!store.ready && !fail
        let title = fail ? "Retry":wait ? "Wait": "New"
        let value = jar.map{"Day \($0.day(Date()))"} ?? title
        let name = jar?.recipe.name ?? "Kraut Crock"
        let date = jar.map{$0.taste.map{"Taste "+stamp($0)} ?? "Taste unset"} ?? (fail ? "Open to retry":wait ? "Loading":"Start a jar")
        ZStack {
            if full && horizontal { Wall() } else { LinearGradient(colors:[ink,ink,Color(red:0.21,green:0.34,blue:0.34)],startPoint:.top,endPoint:.bottom) }
            VStack(spacing:0) {
                if horizontal {
                    HStack(spacing:2) {
                        Group {
                            if full { Crock(label:value,blue:jar?.recipe.brine ?? false) }
                            else { Pot(blue:jar?.recipe.brine ?? false,bare:true) }
                        }.frame(width:min(w*0.46,h*(full ? 1.06:1.02)))
                        VStack(alignment:.leading,spacing:0) {
                            Text(full ? name:value).font(hand(h*(full ? 0.245:0.395))).minimumScaleFactor(full ? 0.78:0.58)
                            if full {Text(date).font(.system(size:max(10,h*0.185),weight:.semibold,design:.rounded)).foregroundStyle(mint).minimumScaleFactor(0.85)}
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }.padding(.horizontal,3).zIndex(1)
                } else if full {
                    Crock(label:value,blue:jar?.recipe.brine ?? false).frame(width:min(w,h*1.12))
                    Text(date).font(.system(size:max(10,h*0.155),weight:.bold,design:.rounded)).foregroundStyle(mint).padding(.bottom,3)
                } else {
                    ZStack {
                        Pot(blue:jar?.recipe.brine ?? false,compact:true)
                        Text(value).font(hand(max(10,h*0.365))).minimumScaleFactor(0.4).frame(width:w*0.86).offset(y:h*0.045)
                    }
                }
                if full && horizontal {
                    Plank(thickness:h*0.17).padding(.top,-h*0.04).padding(.bottom,h*0.035)
                } else {
                    Wood().frame(height:max(2,h*0.055))
                }
            }
        }.foregroundStyle(chalk).lineLimit(1).clipShape(RoundedRectangle(cornerRadius:h*0.15))
        .overlay(RoundedRectangle(cornerRadius:h*0.15).strokeBorder(c.isPressed ? chalk:c.isPopupOpen ? honey:c.isHovered ? mint:.clear,lineWidth:c.isPressed ? 3:1.5))
        .tileValue(name+" "+value+" "+date)
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){_ in store.objectWillChange.send()}
    }
}
