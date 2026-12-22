import SwiftUI
import DockMagicKit

struct Train {
    let c: SkinContext
    var bottom: Bool { c.edge == .bottom }
    var length: CGFloat { bottom ? c.size.width : c.size.height }
    var depth: CGFloat { bottom ? c.size.height : c.size.width }
    var controls: [CGRect] { [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 } }
    var field: [Feather] = []
    var accents: [Feather] = []

    init(_ context: SkinContext) {
        c = context
        guard min(depth,length) > 8 else { return }
        if bottom {
            // Stagger two ranks along the full bar, including the control end.
            for row in 0...1 {
                let h = min(depth, length)
                let n = max(1,Int((length/(h*0.79)).rounded()))
                let stride = length/CGFloat(n)
                for i in 0..<n {
                    let t = CGFloat(i)
                    let w = min(h*(row == 0 ? 0.91 : 0.63), length*0.8)
                    let x = min(length-w*0.50,max(w*0.50,(t+(row == 0 ? 0.78 : 0.32))*stride))
                    let y = h*(row == 0 ? 0.158+0.022*sin(t*1.4) : 0.405+0.10*sin(t*1.92))
                    let dx = h*(row == 0 ? -0.44 : 0.34+0.14*sin(t*0.7))
                    field.append(Feather(tip: CGPoint(x:x,y:y),
                        root:CGPoint(x:min(length-w*0.20,max(w*0.20,x+dx)),y:depth-1),
                        width:w,jade:(i+row)%3 != 0))
                }
            }
        } else {
            // Side bars have their own composition of upright, crossing sprays.
            let n = max(1,Int((length/(depth*1.15)).rounded()))
            let step = length/CGFloat(n)
            for i in 0..<n {
                let y = CGFloat(i)*step
                let flip = i%2 == 0
                for k in 0...2 {
                    let side: CGFloat = (k == 0) == flip ? 1 : -1
                    let center = k == 2
                    let h = min(step*(center ? 0.86 : 1.04),length-4)
                    let top = max(depth*0.10,y+step*[0.04,0.27,0.70][k])
                    if top+h*0.68 > length-2 { continue }
                    let x = depth*(center ? 0.5 : 0.5 + 0.215*side)
                    let base = depth*(center ? 0.5-0.1*side : 0.5-0.27*side)
                    field.append(Feather(tip:CGPoint(x:x,y:top),
                        root:CGPoint(x:base,y:min(top+h,length-2)),width: min(depth*(center ? 0.55 : 0.63),h*0.69),
                        jade:k == 1 || (center && flip)))
                }
            }
        }
        // Locate free intervals using real frames. The pin and action buttons
        // often leave large pockets beside them even on the narrowest bar.
        let taken = c.occupied + [c.separator].compactMap { $0 }
        let spans = taken.map { bottom ? ($0.minX,$0.maxX) : ($0.minY,$0.maxY) }.sorted { $0.0 < $1.0 }
        var start:CGFloat = 2
        for (end,next) in spans + [(length-2,length)] {
            let space = end-start
            if bottom && space >= 7.5 {
                let available = min((space-0.7)*0.96,depth*0.60)
                let h = min(depth*0.88,available*2.77)
                let x = (start+end)*0.5
                let y = (depth-h)*0.5 + (depth-h)*0.20*sin(x*0.13)
                accents.append(Feather(tip: CGPoint(x:x,y:y),root:CGPoint(x:x,y:y+h),
                                       width:available,jade:true,bright:true))
            } else if !bottom && space >= 15 {
                let h = min(space-1.5,depth*1.25)
                accents.append(Feather(tip: CGPoint(x:depth*0.50,y:start+1),
                        root:CGPoint(x:depth*0.50,y:start+1+h),width:h*0.69,jade:true,bright:true))
            }
            start = max(start,next)
        }
        guard !bottom else { return }
        for b in controls {
            let pin = b == c.pinButton
            let y = pin ? 0.60 : max((c.separator?.maxY ?? 0)+1,b.midY-depth*0.25)
            let end = pin ? (c.tiles.first?.minY ?? b.maxY+2) : length-2
            let h = min(depth*0.50,end-y-0.20)
            let areas = [CGRect(x:2,y:y,width:max(0,b.minX-3),height:h),
                         CGRect(x:b.maxX+1,y:y,width:max(0,depth-b.maxX-3),height:h)]
            for a in areas where a.width >= 10 && a.height >= 13 {
                let w = min(a.width*0.92,a.height*0.88)
                let f = Feather(tip:CGPoint(x:a.midX,y:a.minY),root:CGPoint(x:a.midX,y:a.maxY),
                                width:w,jade:true,bright:true)
                if !taken.contains(where: { $0.intersects(a) }) &&
                    !accents.contains(where: { a.contains($0.tip) || a.contains($0.root) }) {
                    accents.append(f)
                }
            }
        }
    }

    static func phase(_ time: Double, _ index: Int) -> Double {
        time*(2*Double.pi/11.0) + Double(index)*0.93
    }
}
