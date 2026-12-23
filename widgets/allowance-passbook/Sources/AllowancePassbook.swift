import SwiftUI
import DockMagicKit
import Combine
struct AllowancePassbook:DockWidget {
    let id="allowance-passbook", name="Allowance Passbook", symbol="book.closed"
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var handlesGlyphTier:Bool {true}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var popupSizing:PopupSizing {
        let s=CGSize(width:540,height:528)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View {Face(c:c,b:c.isPreview ? Bank.example(c.previewState) : Bank.shared)}
    func popup(_ c:PopupContext)->some View {Page(b:c.isPreview ? Bank.example(c.previewState) : Bank.shared,preview:c.isPreview)}
}
let ink=Color(red:0.07,green:0.19,blue:0.34)
let blue=Color(red:0.14,green:0.34,blue:0.54)
let paper=Color(red:1,green:0.967,blue:0.85)
let rust=Color(red:0.62,green:0.2,blue:0.11)
let gold=Color(red:0.94,green:0.72,blue:0.34)
struct BindingPaper:View {
    var spine:CGFloat
    var body:some View {
        ZStack(alignment:.leading){
            RoundedRectangle(cornerRadius:spine*0.6).fill(ink)
            RoundedRectangle(cornerRadius:spine*0.4).fill(Color(red:0.76,green:0.65,blue:0.46)).padding(.leading,spine).padding(.trailing,2).padding(.vertical,1)
            RoundedRectangle(cornerRadius:spine*0.4).fill(LinearGradient(colors:[paper.opacity(0.72),paper,.white.opacity(0.73),paper],startPoint:.leading,endPoint:.trailing)).padding(.leading,spine).padding(.trailing,3).padding(.bottom,3).padding(.top,1)
            Rectangle().fill(LinearGradient(colors:[ink,blue,ink],startPoint:.leading,endPoint:.trailing)).frame(width:spine).overlay{
                Path{p in p.move(to:.zero);p.addLine(to:CGPoint(x:0,y:600))}.stroke(gold,style:StrokeStyle(lineWidth:1,dash:[3,3])).offset(x:spine/2).clipped()
            }.padding(.vertical,3)
        }
    }
}
struct PressInk<Content:View>:View {
    let active:Bool
    @ViewBuilder var content:()->Content
    @State private var done=false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        content().mask(alignment:.leading){GeometryReader{g in Rectangle().frame(width:g.size.width*(done || !active || reduced ? 1:0))}}
        .overlay{if active && !reduced {
            GeometryReader{g in
                RoundedRectangle(cornerRadius:2).fill(LinearGradient(colors:[rust,gold,.white,gold,rust],startPoint:.leading,endPoint:.trailing))
                    .frame(width:6).offset(x:done ? max(0,g.size.width-6):0)
            }
        }}.onAppear{if active && !reduced {withAnimation(.linear(duration:0.6)){done=true}}}
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var b:Bank
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let w=c.size.width,h=c.size.height
        let full=h>=53, wide=w>=125, tiny=w<42
        let book=b.shelf.active
        let state=b.failure ? "Retry" : !b.ready ? "Opening" : book == nil ? "Add child" : ""
        let due=book?.due(b.day) ?? 0
        let title=book?.name ?? ""
        let shownTitle=String(title.prefix(tiny ? 3:w<60 ? 5:w<125 ? 7:w<190 ? 10:15))
        let pay=due==1 ? "Pay in 1 day":"Pay in \(due) days"
        let spine:CGFloat=wide ? 9:tiny ? 3:4
        HStack(spacing:4){
            if state.isEmpty && wide && full && !b.rows.isEmpty && b.rows.suffix(4).allSatisfy({$0.signed.count<=7 && $0.balance<10000000}) {
                Mini(rows:b.rows,printing:b.printing,detailed:w>=255 && h>=75,
                     limit:h>=100 ? 4:h>=59 ? 3:2)
                    .frame(width:w>=255 && h>=75 ? w*0.52:min(70,w*0.36))
                    .padding(.vertical,5)
            }
            VStack(spacing:0){
                if state.isEmpty {
                    Text((full && w>190 ? "PASSBOOK  ·  ":"")+shownTitle).font(.system(size:full && wide ? 12:10,weight:.bold,design:.serif)).foregroundStyle(blue)
                    PressInk(active:b.printing != nil){Text(shortMoney(b.balance,w)).font(.system(size:full ? min(28,h*0.29):tiny ? 11:min(16,h*0.4),weight:.bold,design:.serif)).monospacedDigit()}.id(b.printing)
                    if full || h>=44 {Text(pay).font(.system(size:full && wide ? 12:10,weight:.medium))}
                } else {
                    if full {Text("Passbook").font(.system(size:13,weight:.bold,design:.serif))}
                    Text(tiny ? (b.failure ? "Retry":b.ready ? "Add":"Wait"):state).font(.system(size:full && wide ? 12:10,weight:.semibold))
                }
                if full && !wide && h>=64 && state.isEmpty && !b.rows.isEmpty && b.rows.suffix(2).allSatisfy({$0.signed.count<=6}) {
                    HStack(spacing:0){
                        ForEach(b.rows.suffix(2)){r in
                            Text(r.signed).font(.system(size:10,weight:.medium)).monospacedDigit()
                                .foregroundStyle(r.delta<0 ? rust:blue)
                                .frame(maxWidth:.infinity)
                        }
                    }.frame(height:14).overlay(alignment:.top){Rectangle().fill(blue.opacity(0.6)).frame(height:1)}
                }
            }.frame(maxWidth:.infinity)
        }.lineLimit(1).minimumScaleFactor(0.76).foregroundStyle(ink)
        .padding(.leading,spine+(tiny ? 1:3)).padding(.trailing,tiny ? 4:5).padding(.bottom,2)
        .frame(width:w,height:h)
        .background(BindingPaper(spine:spine))
        .overlay(alignment:.trailing){
            if w<80 {
                Rectangle().fill(blue.opacity(0.7)).frame(width:1).padding(.trailing,3).padding(.vertical,3)
            }
        }
        .overlay{RoundedRectangle(cornerRadius:5).strokeBorder(c.isPressed ? rust:c.isPopupOpen ? blue:c.isHovered ? gold:.clear,lineWidth:2)}
        .tileValue(state.isEmpty ? title+" balance "+money(b.balance)+", "+pay:state)
        .task {if !c.isPreview {MotionPreference.reduced=reduced;await b.refresh()}}
        .onChange(of:reduced){_,v in MotionPreference.reduced=v}
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){_ in if !c.isPreview {Task{await b.refresh()}}}
    }
    func shortMoney(_ n:Int,_ width:CGFloat)->String {
        if width<42 && n<99950 {return "$"+String((n+50)/100)}
        if width<125 && n>=10000 && n<99950 {return "$"+String((n+50)/100)}
        if n<99950 || width>230 && n<10000000 {return money(n)}
        for (base,suffix) in [(100000000000000,"T"),(100000000000,"B"),(100000000,"M"),(100000,"K")] where n>=base-base/2000 {
            return "$"+String((n+base/2)/base)+suffix
        }
        return money(n)
    }
}
extension Line {
    var signed:String {(delta<0 ? "−":"+")+amount(abs(delta))}
}
struct Mini:View {
    let rows:[Line],printing:String?,detailed:Bool,limit:Int
    var body:some View {
        let end=rows.firstIndex{$0.id==printing}.map{$0+1} ?? rows.count
        let recent=rows.prefix(end).suffix(limit)
        VStack(spacing:0){
            if detailed {
                cells(["DATE","CHANGE","BALANCE"],negative:false,header:true)
                    .background(blue.opacity(0.12))
            }
            ForEach(recent){r in
                PressInk(active:r.id==printing){
                    cells([String(stamp(r.day).prefix(6)),r.signed,amount(r.balance)],negative:r.delta<0,header:false)
                }.id(r.id+(r.id==printing ? "new":""))
            }
        }.overlay(Rectangle().strokeBorder(blue.opacity(0.62)))
    }
    func cells(_ values:[String],negative:Bool,header:Bool)->some View {
        HStack(spacing:0){
            if detailed {
                Text(values[0]).frame(width:39)
                Rectangle().fill(blue.opacity(0.4)).frame(width:1)
            }
            Text(values[1]).foregroundStyle(negative ? rust:blue).frame(maxWidth:.infinity)
            if detailed {
                Rectangle().fill(blue.opacity(0.4)).frame(width:1)
                Text(values[2]).frame(maxWidth:.infinity)
            }
        }.font(.system(size:header ? 10:detailed ? 11:12,weight:header ? .bold:.medium,design:header ? .default:.serif)).monospacedDigit()
        .frame(maxHeight:header ? 17:22)
        .overlay(alignment:.bottom){Rectangle().fill(blue.opacity(0.4)).frame(height:1)}
    }
}
