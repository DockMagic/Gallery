import SwiftUI

struct DiskArt {
    let g: GraphicsContext
    let fit: DiskFit
    let index: Int
    var s: CGFloat { fit.unit }
    var w: CGFloat { fit.width }
    var a: CGFloat { -fit.overhang }
    var b: CGFloat { w + fit.overhang }
    var t: CGFloat { fit.top }
    var f: CGFloat { fit.foot }
    var palette: [Int] {
        let colors = [[0x528aff,0x174bc5,0x0b329d,0x051746],
                      [0xffed65,0xffc617,0xf0a306,0x894603],
                      [0xff7565,0xe82f27,0xc91721,0x6b0816],
                      [0x4fdd9a,0x00975f,0x00764e,0x013827]]
        return colors[[0,1,2,3,0,2,1,3,2,0,3,1][index%12]]
    }
    func draw() {
        let p = palette
        let cut = fit.cut
        // The shadow stays down in the tray as the shell comes up.
        let gap = fit.seatedFoot - f
        g.ramp(box(a+0.2*s,f,b-a-0.4*s,gap+1.2*s,0.9*s),
               [0x070708,0x101013,0x292827,0x52504a])
        let pocket = polygon([(b-cut-1.2*s,t),(b,t),(b,t+cut+1.2*s)])
        g.ramp(pocket,[0x272623,0x100f0e,0x3b3a38])
        let shell = polygon([(a,t),(b-cut,t),(b,t+cut),(b,f),(a,f)])
        var shadow = g
        shadow.translateBy(x:0,y:1.55*s)
        shadow.paint(shell,ink(p[3]))
        g.ramp(shell,[p[0],p[1],p[1],p[2]])
        g.rim(shell,ink(p[3]),0.8*s)
        g.paint(polygon([(a+0.4,t+0.4),(b-cut,t+0.4),(b-0.5,t+cut),
                         (b-cut-0.65*s,t+1.75*s),(a+1.6*s,t+1.75*s),(a+0.4,f-0.6)]),ink(0xffffff,0.42))
        g.paint(polygon([(b-1.7*s,t+cut),(b-0.4,t+cut),(b-0.4,f-0.3),(a+0.4,f-0.3),
                         (a+1.6*s,f-1.7*s),(b-1.7*s,f-1.7*s)]),ink(p[3],0.55))
        let bevel = polygon([(b-cut,t),(b,t+cut),(b-1.8*s,t+cut+1.5*s),
                             (b-cut-1.6*s,t+1.8*s)])
        g.ramp(bevel,[0xfffcee,0xe5e2d5,0x989792])
        g.paint(bevel, ink(p[0],0.36))
        if fit.laneX-a > 6*s {
            arrow(p)
        }
        label()
        shutter()
    }
    func arrow(_ p: [Int]) {
        let u = min(s, (fit.laneX-a)/14)
        let cx = a + 7*u
        let cy = t + fit.shutterH * 0.53
        let dy = min(2.7*u,fit.shutterH*0.36)
        let arrow = polygon([(cx-3.6*u,cy+dy),(cx,cy-dy),(cx+3.6*u,cy+dy)])
        g.rim(arrow,ink(0xffffff,0.45),1.2*u)
        g.paint(arrow,ink(p[3],0.85))
    }
    func label() {
        let x = fit.labelX
        let y = fit.labelTop
        let end = fit.labelBase
        let p = palette
        let gauge = fit.tight
        let upper = gauge ? min(6*s,w*0.1) : 1.4*s
        let step = gauge ? max(0,fit.notch - (f-end)) : 0
        let paper = polygon([(x,y+1.2*s),(x+1.2*s,y),(w-x-upper,y),(w-x,y+upper),
                             (w-x,end-step),(w-x-step,end-step),(w-x-step,end),
                             (x+step,end),(x+step,end-step),(x,end-step)])
        g.rim(paper,ink(p[3],0.85),1.25*s)
        g.paint(paper,ink(0xfffefb))
        let rule = ink(0x5283a6,0.67)
        if gauge {
            // Short ends of the rulings leave the round gauge completely clear.
            let run = w*0.09
            for rx in [x+2*s, w-x-upper-run] {
                g.paint(box(rx,y+1.3*s,run,0.82*s),rule)
            }
        } else {
            let inset = fit.side ? 3.5*s : (fit.small ? 6*s : 13*s)
            for v in [y+1.0*s,end-1.8*s] {
                g.paint(box(x+inset,v,w-2*x-2*inset,0.9*s),rule)
            }
            if fit.side && fit.height > 1.19*fit.depth {
                for v in [y+6.8*s,end-7.7*s] {
                    g.paint(box(x+inset,v,w-2*x-2*inset,0.9*s),rule)
                }
            }
        }
        let inset = (fit.side || gauge ? 1.85 : 3.0) * s
        let d = min(s*6, w*0.116, gauge ? fit.notch-2*s : 6*s)
        for hx in [a+inset,b-inset-d] {
            let hole = box(hx,f-d-1.9*s,d,d,0.65*s)
            g.rim(hole,ink(0xffffff,0.64),1.25*s)
            g.ramp(hole,[0x100f0e,0x24232a,0x4a4847])
        }
    }
    func shutter() {
        let m = fit.metalW
        let x = fit.metalX
        let h = fit.shutterH
        let p = palette
        let ledge = (fit.tight ? 0.65 : 1.4)*s
        let step = box(fit.laneX-0.65*s,t,fit.laneWidth+1.3*s,h+ledge,1.5*s)
        g.ramp(step,[p[3],p[3],p[0]])
        g.paint(box(fit.laneX,t+h,fit.laneWidth,ledge*0.85),ink(0xffffff,0.42))
        let groove = box(fit.laneX,t,fit.laneWidth,h+ledge*0.3,1.1*s)
        g.ramp(groove,[p[3],p[2],p[1],p[2]])
        g.rim(groove,ink(p[3],0.77),0.85*s)
        let slot = box(fit.slotX,t+0.65*s,fit.slotW,h-1.25*s,0.8*s)
        g.ramp(slot,[0x060609,0x16151b,0x494150,0x29232c,0x100e16,0x050507],along:true,tilt:0.28)
        var recording = g
        recording.clip(to:slot)
        for k in [0.46,0.61,0.73] {
            let r = fit.slotW * (0.6 + k)
            let mid = CGPoint(x: fit.slotX + fit.slotW*1.54, y:t+h*1.31)
            let arc = Path(ellipseIn:CGRect(x:mid.x-r,y:mid.y-r,width:2*r,height:2*r))
            recording.rim(arc,ink(0xe9cfc9,k == 0.61 ? 0.49 : 0.21),0.9*s)
        }
        g.rim(slot,ink(0x050508),0.9*s)

        let metal = box(x,t,m,h,1.25*s)
        let d = fit.window
        let opening = box(x+m-d-1.65*s,t+(h-d)/2,d,d,0.55*s)
        var sheet = metal
        sheet.addPath(opening)
        var steel = g
        steel.clip(to:sheet,style:FillStyle(eoFill:true))
        steel.ramp(metal,[0x737880,0xd1d4d6,0xfafbf7,0xc3c7ca,0x838a93,0xb9bec3,0xf6f6f0,0xa7acb0],along:true,tilt:0.19)
        // Irregular fine brush marks are confined to the moving steel.
        for k in 1...15 {
            let v = t + CGFloat(k)*h/16
            let start = x + CGFloat(k*13%9)*m/24
            let length = m * CGFloat(12+k*7%11)/24
            steel.paint(box(start,v,length,0.47*s),k%2 == 0 ? ink(0x242832,0.25) : ink(0xffffff,0.6))
        }
        steel.paint(box(x,t,m,1.15*s),ink(0xffffff,0.91))
        steel.paint(box(x,t+h-1.25*s,m,1.25*s),ink(0x292d36,0.72))
        steel.rim(opening,ink(0xffffff,0.9),2.2*s)
        g.rim(metal,ink(0x272933),0.85*s)
        g.rim(opening,ink(0x2a2930),0.95*s)
    }
}
