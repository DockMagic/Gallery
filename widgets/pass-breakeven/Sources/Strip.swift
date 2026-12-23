import SwiftUI

struct PunchLayout {
    let card: PunchCard
    let size: CGSize
    let large: Bool
    var compact = false
    var rows: Int {
        if large {return card.target > 36 ? 3 : card.target > 14 ? 2 : 1}
        if size.width >= CGFloat(card.target)*11 {return 1}
        if size.width < 100 {return card.target <= 18 ? 2 : card.target <= 30 ? 3 : 4}
        return card.target <= 30 ? 2 : 3
    }
    var columns: Int { max(1,(card.target+rows-1)/rows) }
    var pitch: CGFloat { min(size.width/CGFloat(columns), size.height/CGFloat(rows), large ? 34:17) }
    var dots: Bool {
        guard card.target > 0, !compact else {return false}
        if large {return pitch >= 14}
        return pitch >= (rows == 4 ? 6 : 7) && (card.target <= 45 || pitch >= 8)
    }
    var diameter: CGFloat {
        if large {return max(4,pitch-5)}
        return max(4,min(pitch-(pitch < 8 ? 1.4:2),size.height >= 32 || rows == 1 ? 14:9))
    }
    var horizontalPitch: CGFloat {
        large ? pitch : min(size.width/CGFloat(columns),diameter*1.9)
    }
    func center(_ i: Int) -> CGPoint {
        let row = i/columns
        let inRow = min(columns,card.target-row*columns)
        return CGPoint(x:size.width/2 + (CGFloat(i%columns) - CGFloat(inRow-1)/2)*horizontalPitch,
                       y:size.height/2 + (CGFloat(row)-CGFloat(rows-1)/2)*pitch)
    }
    var origin: CGPoint {
        if dots {return center(max(0,card.punched-1))}
        let margin = min(6,size.width/2)
        return CGPoint(x:max(margin,min(size.width-margin,size.width*card.fraction)),y:size.height/2)
    }
}

struct Strip: View {
    let card: PunchCard
    let pulse: Int
    var large = false
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        GeometryReader { geo in
            let layout = PunchLayout(card:card,size:geo.size,large:large,compact:compact)
            let trigger = reduced ? 0 : pulse
            Color.clear.keyframeAnimator(initialValue: Double(0), trigger: trigger) { _, phase in
                let t = reduced ? 0 : phase
                ZStack(alignment:.topLeading) {
                    if card.target == 0 {
                        Canvas { g,size in
                            let n = max(1,Int(size.width/11))
                            let step = size.width/CGFloat(n)
                            let d = min(7,size.height-2,step-2)
                            for i in 0..<n {
                                let x = (CGFloat(i)+0.5)*step
                                g.stroke(Path(ellipseIn:CGRect(x:x-d/2,y:(size.height-d)/2,width:d,height:d)),with:.color(ink.opacity(0.36)),lineWidth:0.9)
                            }
                        }
                    } else if layout.dots {
                        holes(layout,t)
                    } else {
                        gauge(layout,t)
                    }
                    if t > 0 && card.rides > 0 {
                        disc(layout,t)
                    }
                }.frame(width:layout.size.width,height:layout.size.height,alignment:.topLeading)
            } keyframes: { _ in
                MoveKeyframe(0.001)
                LinearKeyframe(1, duration:0.56)
                MoveKeyframe(0)
            }
        }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("\(card.rides) rides, target \(card.target), \(card.bonus) bonus punches")
    }

    private func holes(_ layout:PunchLayout,_ t:Double)->some View {
        Canvas { g,_ in
            for i in 0..<card.target {
                let point = layout.center(i)
                let cut = i < card.punched
                let snapping = i == card.punched-1 && t > 0
                let d = layout.diameter * (snapping ? min(1,0.12+t*5.5):1)
                let rect = CGRect(x:point.x-d/2,y:point.y-d/2,width:d,height:d)
                let hole = Path(ellipseIn:rect)
                g.fill(Path(ellipseIn:rect.offsetBy(dx:0,dy:large ? 2:1)),with:.color(.white.opacity(0.8)))
                let colors:[Color] = cut ? [.black,ink,ink.opacity(0.87)] : [rust.opacity(0.3),paper.opacity(0.55)]
                g.fill(hole,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:rect.midX,y:rect.minY),endPoint:CGPoint(x:rect.midX,y:rect.maxY)))
                g.stroke(hole,with:.color(ink.opacity(0.65)),lineWidth:large ? 1.4:0.8)
                if card.bonus>0 && i==card.target-1 {
                    g.stroke(hole,with:.color(rust),lineWidth:large ? 3:1.5)
                }
            }
        }
    }

    private func gauge(_ layout:PunchLayout,_ t:Double)->some View {
        let height = min(large ? 16:8,max(4,layout.size.height-3))
        return ZStack(alignment:.leading) {
            Capsule().fill(ink.opacity(0.17))
            Rectangle().fill(card.bonus>0 ? rust:ink)
                .frame(width:layout.size.width*card.fraction)
            if t>0 {
                Circle().fill(.black).frame(width:height,height:height)
                    .scaleEffect(min(1,0.12+t*5.5)).offset(x:layout.origin.x-height/2)
            }
        }.frame(width:layout.size.width,height:height,alignment:.leading)
        .clipShape(Capsule()).overlay(Capsule().stroke(ink.opacity(0.65),lineWidth:0.8))
        .shadow(color:.white.opacity(0.85),radius:0.4,y:1)
        .frame(height:layout.size.height)
    }

    private func disc(_ layout:PunchLayout,_ t:Double)->some View {
        let d = layout.dots ? layout.diameter : (large ? 15.0:7.0)
        let fall = max(0,(t-0.1)/0.9)
        let distance = layout.size.height-layout.origin.y + (large ? 40:18)
        return Circle().fill(LinearGradient(colors:[.white,paper,Color(red:0.89,green:0.72,blue:0.44)],startPoint:.top,endPoint:.bottom))
            .overlay(Circle().stroke(ink,lineWidth:large ? 1.5:1))
            .frame(width:d,height:d)
            .rotation3DEffect(.degrees(540*fall),axis:(x:1,y:0.25,z:0))
            .opacity(min(1,(1-t)*2))
            .position(x:layout.origin.x,y:layout.origin.y+distance*fall*fall)
    }
}
