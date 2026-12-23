import DockMagicKit
import SwiftUI

let gold=Color(red:1,green:0.83,blue:0.51)
let cream=Color(red:1,green:0.95,blue:0.83)
let wine=Color(red:0.24,green:0.046,blue:0.065)
let ink=Color(red:0.19,green:0.1,blue:0.08)
struct Leather:View {
    var stitch=true
    var body:some View {
        RoundedRectangle(cornerRadius:8)
            .fill(LinearGradient(colors:[Color(red:0.59,green:0.22,blue:0.17),wine,Color(red:0.39,green:0.1,blue:0.09)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay {
                Canvas { g,s in
                    for i in 0..<Int(s.width*s.height/9) {
                        let x=CGFloat((i*173)%997)/997*s.width
                        let y=CGFloat((i*i+51*i)%991)/991*s.height
                        g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:1.6,height:0.65)),with:.color(i%2==0 ? .white.opacity(0.09):.black.opacity(0.15)))
                    }
                }.clipShape(RoundedRectangle(cornerRadius:8))
            }
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(gold.opacity(0.46)))
            .overlay {if stitch {RoundedRectangle(cornerRadius:5).inset(by:3).stroke(gold.opacity(0.55),style:StrokeStyle(lineWidth:0.7,dash:[3,2]))}}
    }
}
struct Emblem:View {
    var body:some View {
        Image(systemName:"globe").resizable().scaledToFit().foregroundStyle(gold)
            .shadow(color:.black,radius:0.4,y:1)
    }
}
struct TravelPapers:DockWidget {
    let id="travel-papers"
    let name="Travel Papers"
    let symbol="wallet.pass"
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var handlesGlyphTier:Bool {true}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["New trip"]}
    var popupSizing:PopupSizing {
        let size=CGSize(width:406,height:530)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Desk(c:c)}
}
struct Pressed:View {
    let label:String
    var body:some View {
        Text(label).foregroundStyle(gold)
            .shadow(color:.black,radius:0,y:-1)
            .shadow(color:Color.orange.opacity(0.65),radius:0,y:0.7)
            .bold()
    }
}
struct DryInk:ViewModifier {
    func body(content:Content)->some View {
        content.mask {
            ZStack {
            Color.white
            Canvas { g,s in
                for i in 0..<Int(s.width*s.height/5) {
                    let x=CGFloat((i*233)%997)/997*s.width
                    let y=CGFloat((i*i+31*i)%953)/953*s.height
                    g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:i%7==0 ? 1.7:0.7,height:0.8)),with:.color(.black.opacity(0.67)))
                }
            }.blendMode(.destinationOut)
            }.compositingGroup()
        }
    }
}
private struct WalletSize {
    let width: CGFloat
    let height: CGFloat
    let large: Bool
    let row: Bool
    let lip: CGFloat

    init(_ size: CGSize) {
        width = size.width
        height = size.height
        row = width > height * 1.75
        large = height >= 49 && width >= 68
        lip = large ? max(17, height * 0.30) : max(4, height * 0.15)
    }
}

struct Pocket:View {
    var date:String=""
    var warning=false
    var body:some View {
        GeometryReader { geo in
            layers(WalletSize(geo.size))
        }
    }

    private func layers(_ size: WalletSize) -> some View {
        let b = size.width
        let lip = size.lip
        return ZStack(alignment:.top) {
            RoundedRectangle(cornerRadius:5).fill(wine).padding(.top,lip*0.42)
            RoundedRectangle(cornerRadius:3).fill(Color.teal)
                .frame(width:b*0.62,height:lip*1.3)
                .rotationEffect(.degrees(-4)).offset(x:-b*0.12,y:lip*0.3)
            ticket(b,lip,size.large)
            cover(size).padding(.top,lip)
        }
    }

    private func cover(_ size: WalletSize) -> some View {
        let b = size.width
        let edge: CGFloat = warning ? max(1.5,size.height*0.04) : 0
        let dark = Color.black.opacity(0.6)
        let shine = Color.white.opacity(0.2)
        let spine = LinearGradient(colors:[dark,shine,dark],startPoint:.leading,endPoint:.trailing)
        return ZStack(alignment:.leading) {
            Leather(stitch:size.height>65)
            RoundedRectangle(cornerRadius:2).fill(spine)
                .frame(width:max(2,b*0.035)).padding(.vertical,3).padding(.leading,b*0.045)
        }
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(Color.orange,lineWidth:edge))
        .shadow(color:.black.opacity(0.7),radius:1,y:-1)
    }

    func ticket(_ b:CGFloat,_ lip:CGFloat,_ large:Bool)->some View {
        let width:CGFloat=b>110 ? b*0.77:b*0.93
        let pointSize: CGFloat = b>110 ? max(10,lip*0.57):10
        let stampFont = Font.system(size:pointSize,weight:.black,design:.monospaced).width(.condensed)
        let shift: CGFloat = b>110 ? b*0.045:0
        return HStack(spacing:1){
            if b>110 { Image(systemName:"airplane").foregroundStyle(ink).font(.system(size:lip*0.65)) }
            if large && !date.isEmpty {
                Text(Dates.label(date).uppercased()).font(stampFont)
                    .lineLimit(1).minimumScaleFactor(0.87)
                    .padding(.horizontal,2).overlay(Rectangle().stroke(lineWidth:1))
                    .foregroundStyle(Color(red:0.65,green:0.095,blue:0.04)).modifier(DryInk()).rotationEffect(.degrees(-2))
            } else {
                ForEach(1..<10,id:\.self){i in Rectangle().fill(ink).frame(width:i%3==0 ? 2:1,height:lip*0.6)}
            }
        }.frame(width:width,height:lip)
            .background(cream,in:RoundedRectangle(cornerRadius:3))
            .offset(x:shift,y:1)
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var w=Wallet.shared
    var body:some View {
        let fail=c.isPreview ? c.previewState == .failed : w.failed
        let wait=c.isPreview ? c.previewState == .loading : !w.ready && !fail
        let book=c.isPreview ? (c.previewState == .empty || fail || wait ? Book():Book.sample):w.book
        let today=c.isPreview ? "2027-01-12":w.today
        let doc=book.docs.first
        let warning=book.needsRenewal(today)
        let title=fail ? "Retry" : wait ? "Loading" : doc.map{Dates.left($0.date,today)} ?? "Add papers"
        let size = WalletSize(c.size)
        let symbol = fail ? "arrow.clockwise" : wait ? "clock" : "wallet.pass"
        let label=doc.map{$0.holder+" · "+$0.name} ?? "Travel Papers"
        let expiry = doc.map { Dates.label($0.date) } ?? ""
        let spoken = "\(label) \(title) \(expiry)" + (warning ? " Renew" : "")
        return ZStack {
            Pocket(date:doc?.date ?? "",warning:warning)
            WalletText(size:size,label:label,title:title,symbol:symbol,
                       empty:doc==nil,quiet:fail || wait)
        }.frame(width:size.width,height:size.height).foregroundStyle(cream).lineLimit(1)
        .brightness(c.isPressed ? -0.12:c.isHovered ? 0.1:0)
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(gold,lineWidth:c.isPopupOpen ? 2:0))
        .scaleEffect(c.isPressed ? 0.94:1)
        .tileValue(spoken)
        .task {if !c.isPreview {await w.load()}}
    }
}

private struct WalletText: View {
    let size: WalletSize
    let label: String
    let title: String
    let symbol: String
    let empty: Bool
    let quiet: Bool

    var value: String {
        guard size.width<66 || (!size.row && title.count>9) else { return title }
        return title.replacingOccurrences(of:" months",with:"mo")
            .replacingOccurrences(of:" month",with:"mo")
            .replacingOccurrences(of:" days",with:"d")
            .replacingOccurrences(of:" day",with:"d")
    }
    var valueFont: Font {
        let fraction: CGFloat = size.large ? 0.30 : 0.41
        let points: CGFloat = quiet ? 11 : max(11,size.height*fraction)
        return Font.system(size:points,weight:.bold).width(.condensed)
    }
    @ViewBuilder var heading: some View {
        if size.row {
            Pressed(label:label).font(.system(size:max(10,size.height*0.19),design:.serif)).minimumScaleFactor(0.92)
        } else if size.large {
            Pressed(label:label).font(.system(size:10).width(.compressed)).minimumScaleFactor(0.95)
        }
    }
    var body: some View {
        HStack(spacing:3) {
            if size.row && size.large { Emblem().frame(width:size.height*0.4) }
            VStack(spacing:0) {
                heading
                if size.width<50 && empty {
                    Image(systemName:symbol).foregroundStyle(gold)
                } else {
                    Text(value).font(valueFont).minimumScaleFactor(0.74).allowsTightening(true)
                }
            }
        }
        .padding(.leading,size.width*0.105).padding(.trailing,size.width*0.055)
        .padding(.top,size.lip)
    }
}
