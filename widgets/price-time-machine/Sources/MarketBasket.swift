import SwiftUI

struct MarketBasket:View {
    let count:Double
    @Environment(\.accessibilityReduceMotion) var reduce

    // Fill the left side first, then the second row and finally the heap.
    private let slots:[(x:CGFloat,y:CGFloat,kind:Int)] = [
        (52,110,0),(55,77,2),(87,110,1),(121,110,0),
        (156,110,1),(90,77,3),(151,77,2),(121,78,0),
        (103,36,1),(71,42,0),(136,42,0)
    ]
    var body:some View {
        GeometryReader { bounds in
            let side = min(bounds.size.width,bounds.size.height)
            let unit = side/208
            let visible = Int(min(Double(slots.count),max(0,count)))
            ZStack {
                Circle().fill(RadialGradient(colors:[sea,deep],center:.center,startRadius:2,endRadius:side/2))
                Circle().strokeBorder(gold.opacity(0.6),lineWidth:2*unit)
                Circle().inset(by:7*unit).strokeBorder(mint.opacity(0.7),style:StrokeStyle(lineWidth:6*unit,dash:[2*unit,8*unit]))
                BasketLayer(front:false)
                ForEach(0..<visible,id:\.self) { index in
                    let slot = slots[index]
                    let tall = slot.kind >= 2
                    Grocery(kind:slot.kind,small:side < 160)
                        .frame(width:36*unit,height:(tall ? 57 : 38)*unit)
                        .rotationEffect(.degrees(slot.kind == 2 ? (slot.x < 100 ? -15 : 15) : 0))
                        .transition(.offset(y:-min(slot.y-6,88)*unit).combined(with:.scale(scale:0.01)))
                        .position(x:slot.x*unit,y:slot.y*unit)
                        .zIndex(Double(slot.y))
                }
                BasketLayer(front:true).zIndex(120)
                if count > Double(slots.count) {
                    Text("+" + (count-Double(slots.count)).formatted(.number.locale(IndexBook.english).notation(.compactName).precision(.significantDigits(1...3))))
                        .font(.system(size:20*unit,weight:.heavy,design:.rounded))
                        .foregroundStyle(cream).lineLimit(1).minimumScaleFactor(0.65)
                        .padding(.horizontal,6*unit).frame(maxWidth:106*unit)
                        .background(deep,in:Capsule())
                        .position(x:104*unit,y:156*unit).zIndex(121)
                }
            }
            .frame(width:side,height:side)
            .animation(reduce ? nil : .easeInOut(duration:0.4),value:visible)
        }.accessibilityHidden(true)
    }
}

private struct Grocery:View {
    let kind:Int
    let small:Bool
    var body:some View {
        Canvas { ctx,s in
            let u = s.width/36
            ctx.scaleBy(x:u,y:u)
            let brown = Color(red:0.52,green:0.18,blue:0.03)
            func paint(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat,_ colors:[Color],_ angle:Double = 0) {
                var g = ctx
                g.translateBy(x:x+w/2,y:y+h/2)
                g.rotate(by:.degrees(angle))
                let shape = Path(roundedRect:CGRect(x:-w/2,y:-h/2,width:w,height:h),cornerRadius:radius)
                g.fill(shape,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:-w/2,y:-h/3),endPoint:CGPoint(x:w/2,y:h/3)))
            }
            if kind == 2 {
                paint(3,1,30,55,15,[cream,gold,.orange,brown])
                for i in 0..<3 {
                    paint(8,10+CGFloat(i)*12,20,5,3,[brown,cream,gold],-28)
                }
            } else if kind == 3 {
                paint(5,1,26,9,2,[mint,.blue,sea])
                paint(2,9,32,47,5,[.white,cream,.cyan])
                paint(2,17,32,18,2,[.cyan,.blue,sea])
                if !small {
                    ctx.draw(Text("MILK").font(.system(size:11,weight:.black)).foregroundStyle(.white),at:CGPoint(x:18,y:26))
                }
            } else {
                paint(16,3,4,13,2,[gold,brown],-12)
                paint(18,2,15,7,4,[.yellow,.green,sea],-22)
                let skin:[Color] = kind == 1 ? [.yellow,.green,sea] : [.orange,.red,Color(red:0.62,green:0.04,blue:0.05)]
                paint(2,10,21,26,11,skin,-14)
                paint(13,10,21,26,11,skin,14)
                paint(6,14,5,8,3,[cream,.white.opacity(0.2)],28)
            }
        }.shadow(color:deep.opacity(0.8),radius:1,y:1)
    }
}

private struct BasketLayer:View {
    let front:Bool
    var body:some View {
        Canvas { ctx,s in
            ctx.scaleBy(x:s.width/208,y:s.height/208)
            let brown = Color(red:0.55,green:0.2,blue:0.045)
            func plate(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ radius:CGFloat,_ colors:[Color]) {
                let shape = Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:radius)
                ctx.fill(shape,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x,y:y+h)))
            }
            if !front {
                let handle = Path(roundedRect:CGRect(x:41,y:66,width:126,height:90),cornerRadius:32)
                ctx.stroke(handle,with:.color(deep),lineWidth:16)
                ctx.stroke(handle,with:.color(mint),lineWidth:11)
                ctx.stroke(handle,with:.color(cream),lineWidth:3)
                plate(24,102,160,37,17,[gold,brown,deep,deep])
                return
            }
            var shell = Path()
            shell.move(to:CGPoint(x:24,y:125))
            shell.addLine(to:CGPoint(x:184,y:125))
            shell.addLine(to:CGPoint(x:157,y:178))
            shell.addLine(to:CGPoint(x:51,y:178))
            shell.closeSubpath()
            ctx.fill(shell,with:.linearGradient(Gradient(colors:[brown,.orange,gold,.orange,brown]),startPoint:CGPoint(x:0,y:131),endPoint:CGPoint(x:0,y:179)))
            for i in -3...3 {
                plate(99+CGFloat(i)*16,140,10,29,5,[brown,deep,deep,cream])
            }
            plate(20,121,168,15,8,[cream,gold,.orange,brown])
            for x:CGFloat in [42,166] {
                plate(x-10,118,20,20,10,[cream,mint,sea])
                plate(x-5,123,10,10,5,[cream,gold,brown])
            }
        }
    }
}
