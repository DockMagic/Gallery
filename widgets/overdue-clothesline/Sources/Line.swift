import SwiftUI

struct Release {
    let invoice:Invoice
    let before:[Invoice]
    var start=Date()
    func frame()->Flight { Flight(invoice:invoice,before:before,time:Date().timeIntervalSince(start)) }
}
enum InvoiceStage {
    static let height:CGFloat=176
    static let dropHeight:CGFloat=414
    static let width:CGFloat=148
    static func drop(_ progress:Double)->CGFloat {
        dropHeight*progress*(0.55+0.55*progress)
    }
}
struct Flight {
    let invoice:Invoice, before:[Invoice], time:Double
    var open:Double { min(1,max(0,time/0.12)) }
    var lift:Double { min(1,max(0,(time-0.10)/0.32)) }
    var fall:Double { min(1,max(0,(time-0.12)/1.13)) }
    var recoil:Double {
        let t=max(0,time-0.12)
        return exp(-3.6*t)*cos(15*t)
    }
}
func paper(_ wear:Double)->LinearGradient {
    let top=Color(red:1-0.30*wear,green:1-0.29*wear,blue:0.99-0.27*wear)
    let base=Color(red:1-0.46*wear,green:0.91-0.35*wear,blue:0.70-0.12*wear)
    return LinearGradient(colors:[top,base],startPoint:.topLeading,endPoint:.bottomTrailing)
}
struct Peg:View {
    var big=false
    var opening=0.0
    var detail=false
    var body:some View {
        let length:CGFloat=detail ? 36:(big ? 17:7)
        ZStack {
            ForEach([-1.0,1.0],id:\.self){sign in
                RoundedRectangle(cornerRadius:0.8)
                    .fill(LinearGradient(colors:[.brown,wheat,.orange],startPoint:.leading,endPoint:.trailing))
                    .frame(width:length*0.21,height:length)
                    .rotationEffect(.degrees(sign*(3+opening*42)))
                    .offset(x:sign*length*0.07)
            }
            Circle().fill(ink).frame(width:length*0.26,height:length*0.26)
                .overlay(Circle().strokeBorder(.white.opacity(0.6),lineWidth:0.6))
        }.rotationEffect(.degrees(-8)).shadow(color:.black.opacity(0.5),radius:0.7,x:0.6,y:0.8)
    }
}
struct Cord:View {
    var sag:CGFloat
    var body:some View {
        Canvas { ctx,s in
            var p=Path()
            p.move(to:.init(x:1,y:2))
            p.addQuadCurve(to:.init(x:s.width-1,y:2),control:.init(x:s.width/2,y:2+sag*2))
            ctx.stroke(p,with:.color(.brown),lineWidth:3)
            ctx.translateBy(x:0,y:-0.7)
            ctx.stroke(p,with:.color(wheat),lineWidth:1.4)
        }
    }
}
struct MiniInvoice:View {
    let wear:Double, late:Bool
    var body:some View {
        Rag(wear:wear).fill(paper(wear))
            .overlay {
                Canvas {ctx,s in
                    let h=s.height,w=s.width
                    guard h>7 else{return}
                    ctx.fill(Path(CGRect(x:w*0.12,y:max(3,h*0.18),width:w*0.76,height:max(1.5,h*0.1))),with:.color(late ? .red:.teal))
                    if h>15 {
                        for n in 0..<(h>34 ? 3:1) {
                            let y=h*(0.41+Double(n)*0.105)
                            ctx.fill(Path(CGRect(x:w*0.14,y:y,width:w*(n==2 ? 0.42:0.71),height:max(1,h*0.035))),with:.color(ink.opacity(0.55)))
                        }
                    }
                }
            }.shadow(color:.black.opacity(0.38),radius:1,y:1)
    }
}
struct LineArt:View {
    let items:[Invoice], now:Int
    var active=false
    var large=false
    var detail=false
    var flight:Flight?
    @Environment(\.accessibilityReduceMotion) var reduce

    func sag(_ count:Int,_ h:CGFloat)->CGFloat {
        h*(count==0 ? 0.028:0.10+0.095*Double(count)/Double(count+2))
    }
    func slip(_ i:Invoice,_ k:Int,_ count:Int,_ span:CGFloat,_ h:CGFloat,_ top:CGFloat,_ dip:CGFloat,_ original:CGFloat)->some View {
        let t=(Double(k)+0.5)/Double(count)
        let x=t*span
        let f=flight?.invoice.id==i.id ? flight:nil
        let fall=f?.fall ?? 0
        let lift=f?.lift ?? 0
        let wear=min(1,max(0,Double(now-i.due)/75))
        let slot=span/Double(count)
        let width=detail ? InvoiceStage.width:min(h*0.76,slot*0.68)
        let y=top+4*t*(1-t)*(f==nil ? dip:original)
        let ratio=min(1,sqrt(Double(i.remaining)/200000))
        let length=max(4,(h-y-3)*(0.68+0.16*ratio+0.15*wear))
        let sign=k%2==0 ? -1.0:1.0
        let tilt=active ? (count==1 ? 13:8+sign*1.5):sign*(2+wear*2.5)
        let sway=sin(fall*Double.pi*3.3)
        let drift=sway*(detail ? 75:min(span*0.13,h*0.18))
        let travel=detail ? InvoiceStage.drop(fall):fall*(0.42+fall)*h
        let safeTilt=min(tilt,atan(max(0,x-width/2-0.7)/length)*180 / .pi)
        let bounded=max(safeTilt,-atan(max(0,span-x-width/2-0.7)/length)*180 / .pi)
        let angle=bounded+32*sway+fall*24
        let big=detail || h>80
        return ZStack(alignment:.topLeading){
            MiniInvoice(wear:wear,late:i.due<now)
                .frame(width:width,height:length)
                .scaleEffect(x:1-0.79*pow(sin(fall*Double.pi*3),2),y:1-0.20*abs(sway),anchor:.top)
                .rotationEffect(.degrees(angle),anchor:.top)
                .position(x:x+drift,y:y+length/2+travel)
            Peg(big:big,opening:f?.open ?? 0,detail:detail)
                .rotationEffect(.degrees(lift*64))
                .position(x:x+lift*h*0.16,y:y-1-lift*h*0.57)
        }
    }
    var body:some View {
        GeometryReader { g in
            let w=g.size.width,h=detail ? InvoiceStage.height:g.size.height
            let before=flight.map{detail ? [$0.invoice]:$0.before} ?? items
            let list=(flight?.fall ?? 0)>=1 ? items:before
            let capacity=max(1,Int(w/15))
            let n=list.count>capacity ? max(1,capacity-1):list.count
            let extra=list.count-n
            let label=extra>0 && w>=25
            let span=max(1,w-(label ? min(w*0.51,25):0))
            let shown=Array(list.prefix(n))
            let top:CGFloat=detail ? 21:(large || h>80 ? 12:(h<16 ? 4:6))
            let original=sag(before.count,h)
            let final=sag(items.count,h)
            let recoil=flight?.recoil ?? 0
            let kick=flight.map{max(0,$0.time-0.12)} ?? 0
            let dip=large ? 12:max(0,final+(original-final)*recoil-h*0.22*exp(-3.6*kick)*sin(15*kick))
            ZStack(alignment:.topLeading){
                Cord(sag:dip).frame(width:span,height:dip+5).offset(y:top-2)
                if list.isEmpty && !detail {
                    ForEach([0.26,0.71],id:\.self){ t in
                        Peg(big:large).rotationEffect(.degrees(active ? 32:0)).position(x:w*t,y:top+4*dip*t*(1-t)+1)
                    }
                }
                ForEach(shown){ i in
                    slip(i,shown.firstIndex(of:i) ?? 0,n,span,h,top,dip,original)
                }
                if let f=flight, f.fall<1, !shown.contains(where:{$0.id==f.invoice.id}) {
                    slip(f.invoice,n/2,max(1,n),span,h,top,dip,original)
                }
                if label {
                    Text("+\(extra)").font(.system(size:10,weight:.bold)).lineLimit(1).minimumScaleFactor(0.8).frame(width:w-span,height:h).offset(x:span)
                }
            }.frame(width:w,height:g.size.height,alignment:.topLeading)
            .animation(reduce || flight != nil ? nil:.easeInOut(duration:0.32),value:active)
            .animation(reduce ? nil:.easeInOut(duration:0.6),value:now)
        }.clipped()
    }
}
