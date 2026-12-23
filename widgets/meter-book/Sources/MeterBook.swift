import SwiftUI
import DockMagicKit

struct MeterBook:DockWidget {
    let id="meter-book", name="Meter Book", symbol="bolt.fill"
    var tileWidth:TileWidth{.extraWide}
    var tileChrome:TileChrome{.fullBleed}
    var handlesGlyphTier:Bool{true}
    var previewStates:[PreviewState]{[.loading,.failed,.empty]}
    var popupSizing:PopupSizing{
        let s=CGSize(width:510,height:700)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Cupboard(c:c) }
}
let cream=Color(red:1,green:0.92,blue:0.74)
let ink=Color(red:0.065,green:0.12,blue:0.12)
let brass=Color(red:0.91,green:0.63,blue:0.29)
let rust=Color(red:0.75,green:0.21,blue:0.11)
let enamel=Color(red:0.11,green:0.29,blue:0.28)
func sheen(_ colors:[Color])->LinearGradient{LinearGradient(colors:colors,startPoint:.top,endPoint:.bottom)}
struct Shell:View {
    var radius:CGFloat=9
    var body:some View {
        RoundedRectangle(cornerRadius:radius).fill(sheen([enamel,ink,Color.black.opacity(0.94)]))
            .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(sheen([cream.opacity(0.75),.black,brass.opacity(0.5)]),lineWidth:1.5))
    }
}
struct Screw:View{
    var body:some View{
        Circle().fill(sheen([cream,brass,.brown])).overlay(Rectangle().fill(ink).frame(height:2).rotationEffect(.degrees(-35))).padding(2).background(.black,in:Circle()).frame(width:14,height:14)
    }
}
struct Gauge:View{
    let value:Int?
    var body:some View{
        GeometryReader{g in
            let s=min(g.size.width,g.size.height)
            ZStack{
                Circle().fill(sheen([cream,.brown,brass,cream]))
                Circle().fill(sheen([Color.brown,cream,cream])).padding(s*0.08)
                ForEach(0..<20,id:\.self){i in
                    Rectangle().fill(ink).frame(width:i%2==0 ? 1.6:1,height:s*(i%2==0 ? 0.12:0.055)).offset(y:-s*0.32).rotationEffect(.degrees(Double(i)*18))
                }
                if let value{
                    Capsule().fill(rust).frame(width:max(2,s*0.075),height:s*0.42).offset(y:-s*0.12).rotationEffect(.degrees(Double(value%10)*36))
                }
                Circle().fill(ink).frame(width:s*0.18,height:s*0.18)
            }.frame(width:s,height:s)
        }.aspectRatio(1,contentMode:.fit)
    }
}
struct Strip:View,Animatable {
    var phase:Double
    var animatableData:Double {get{phase} set{phase=newValue}}
    var body:some View {
        GeometryReader{g in
            let base=Int(floor(phase))
            ForEach(-1...1,id:\.self){i in
                Text(String((base+i+10)%10)).font(.system(size:min(g.size.height*0.86,g.size.width*1.38),weight:.bold,design:.rounded))
                    .frame(width:g.size.width,height:g.size.height)
                    .offset(y:(Double(base+i)-phase)*g.size.height)
            }
        }.clipped()
    }
}
private struct SpinKey:EnvironmentKey { static let defaultValue=0 }
extension EnvironmentValues {
    var spinEvent:Int {
        get {self[SpinKey.self]}
        set {self[SpinKey.self]=newValue}
    }
}
struct Wheel:View {
    @Environment(\.spinEvent) var spin
    let digit:Int
    let reading:Int
    @State var travel=0.0
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Strip(phase:travel).onAppear{travel=Double(digit)}
            .onChange(of:[reading,digit,spin]){_,_ in
                let jump=(digit-Int(travel)%10+10)%10
                withAnimation(reduce ? nil:.easeInOut(duration:0.8)){travel+=Double(jump==0 ? 10:jump)}
            }
    }
}
struct Register:View {
    let reading:Int?
    var count=5
    var body:some View{
        let v=reading ?? 0
        let digits=Array(String(v).reversed())
        HStack(spacing:1.5){
            ForEach((0..<max(count,digits.count)).reversed(),id:\.self){i in
                ZStack{
                    
                        Wheel(digit:i<digits.count ? digits[i].wholeNumberValue ?? 0:0,reading:v)
                        .opacity(reading == nil ? 0:1)
                    if reading==nil {Capsule().frame(height:2).padding(.horizontal,3)}
                }.frame(maxWidth:.infinity,maxHeight:.infinity).foregroundStyle(Color.white)
                .background(sheen([.black,.gray.opacity(0.6),.gray.opacity(0.32),.black]))
            }
        }.padding(2).background(.black,in:RoundedRectangle(cornerRadius:4))
        .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(sheen([.black,cream.opacity(0.6)])))
    }
}
func shortValue(_ x:Double,_ limit:Int)->String{
    if num(x).count<=limit{return num(x)}
    if x<999.5{return x<1 ? "<1":num(x.rounded())}
    for (scale,suffix) in [(1e12,"T"),(1e9,"B"),(1e6,"M"),(1e3,"k")] where x>=scale*0.9995 {
        return num((x/scale).rounded())+suffix
    }
    return num(x)
}
struct RateWheels:View {
    let str:String
    let reading:Int
    var body:some View{
        let chars=Array(str)
        HStack(spacing:0.5){
            ForEach(chars.indices,id:\.self){j in
                if let d=chars[j].wholeNumberValue{
                    Wheel(digit:d,reading:reading).background(sheen([.black,.gray.opacity(0.6),.black]))
                }else{Text(String(chars[j])).fixedSize()}
            }
        }.background(.black)
    }
}
struct Face:View{
    let c:TileContext
    @ObservedObject var store=Store.shared
    var body:some View{
        let b=c.isPreview ? Ledger.sample(c.previewState):store.book
        let h=b.home
        let m=h?.meters.first ?? Meter()
        let w=c.size.width, ht=c.size.height
        let wide=w>ht*1.8
        let full=c.tier == .full
        let failed=c.isPreview ? c.previewState == .failed:store.failed
        let loading=c.isPreview ? c.previewState == .loading:(!store.ready && !failed)
        let status=failed ? "Retry":loading ? "Loading":h==nil ? "Add home":m.readings.isEmpty ? "Add reading":"Read again"
        let late=m.due(store.today).map{$0<=day(store.today)} ?? false
        let cost=m.forecast(store.today).map{cash($0).count>9 ? "£"+shortValue($0.rounded(),6):cash($0)}
        let main=m.rate.map{shortValue($0,w>200 ? 10:6)+" kWh/d"} ?? status
        let label=h?.name ?? "Power"
        let reading=m.readings.last?.value
        let alert=late || (!c.isPreview && store.unsaved)
        let spin=c.isPreview ? 0:store.spin
        return Group{
            if !full && w<80 {
                VStack(spacing:0){
                    HStack(spacing:1){
                        Image(systemName: alert ? "exclamationmark.triangle.fill":"bolt.fill").foregroundStyle(brass)
                        Text(String(label.prefix(w<40 ? 4:7))).minimumScaleFactor(0.85)
                    }.font(.system(size:10,weight:.bold)).frame(height:10)
                    Disc(event:spin).frame(width:w*0.80,height:ht<27 ? 3:5)
                    if let rate=m.rate{
                        HStack(spacing:0){
                            RateWheels(str:shortValue(rate,w<40 ? 4:6),reading:reading ?? 0)
                            Text("/d").font(.system(size:10,weight:.bold))
                        }.frame(height:ht-(ht<27 ? 14:17)).background(.black)
                    }else{Text(failed ? "Retry":loading ? "Wait":"Add").font(.system(size:10))}
                }
            }else if wide {
                HStack(spacing:4){
                    VStack(spacing:1){
                        if full {
                            Register(reading:reading).frame(height:ht*0.39)
                            Disc(event:spin).frame(height:ht*0.13)
                            HStack(spacing:2){
                                Gauge(value:reading.map{$0/100})
                                Gauge(value:reading.map{$0/10})
                                Gauge(value:reading)
                            }.frame(height:ht*0.31)
                        }else{
                            Gauge(value:reading).frame(height:ht*0.54)
                            Disc(event:spin).frame(height:ht*0.17)
                        }
                    }.frame(width:w*(full ? 0.38:0.30))
                    VStack(alignment:.leading,spacing:0){
                        HStack(spacing:2){Image(systemName:alert ? "exclamationmark.triangle.fill":"bolt.fill");Text(alert && full ? String(label.prefix(5))+(late ? " · Due":" · Unsaved"):label)}.foregroundStyle(brass)
                        if !full,let rate=m.rate{
                            HStack(spacing:1){
                                RateWheels(str:shortValue(rate,4),reading:reading ?? 0)
                                Text("kWh/d").font(.system(size:10,weight:.bold))
                            }.frame(height:ht*0.46)
                        }else{
                            Text(main).font(.system(size:m.rate==nil ? (full ? ht*0.22:11):ht*0.30,weight:.bold)).minimumScaleFactor(0.65)
                        }
                        if full,let cost{Text(cost+(cost.count>7 ? " / mo":" / month")).minimumScaleFactor(0.85)}
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            }else{
                VStack(spacing:0){
                    HStack(spacing:2){
                        Image(systemName:alert ? "exclamationmark.triangle.fill":"bolt.fill").foregroundStyle(brass)
                        Text(alert ? String(label.prefix(4))+(late ? " due":" !"):label).layoutPriority(-1)
                        if !full {Register(reading:reading,count:2).frame(width:w*0.34,height:ht*0.42)}
                    }
                    if full {Register(reading:reading).frame(height:ht*0.25).padding(.horizontal,4)}
                    Disc(event:spin).frame(width:w*0.76,height:ht*0.085)
                    Text(main).font(.system(size:max(12,ht*0.23),weight:.bold)).minimumScaleFactor(0.78)
                    if full,let cost{Text(cost+" / mo").minimumScaleFactor(0.86)}
                }
            }
        }.font(.system(size:max(10,ht*0.17),weight:.semibold,design:.rounded)).lineLimit(1)
        .foregroundStyle(cream).padding(!full && w<80 ? 1:4).frame(width:w,height:ht)
        .background(Shell(radius:6))
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(c.isPressed ? .white:c.isPopupOpen ? brass:c.isHovered ? cream:alert ? rust:.clear,lineWidth:2))
        .environment(\.spinEvent,spin)
        .tileValue(label+" electricity, "+main+(cost.map{", "+$0+" per month"} ?? "")+(late ? ", reading due":""))
    }
}
