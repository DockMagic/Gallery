import SwiftUI

func dress(_ g: inout GraphicsContext, _ p: BlockPlan, _ i: Int, _ lift: CGFloat) {
    let s = p.scale, r = p.front(lift), home = p.rest
    let k = min(3.2*s,2.6)
    let v = max(0,lift)
    let horizontal = p.horizontal
    let seed = 231+i*19
    let dx = CGFloat(p.direction)
    let shadow = home.union(r).offsetBy(dx:-dx*0.75*s, dy:horizontal ? 1.05*s : 0)
    let seam = home.insetBy(dx:horizontal ? -0.95 : -1.3,dy:horizontal ? -1.35 : -0.85)
    g.fill(cut(seam,k+0.55),with:.color(sand(0xffe8b3)))
    g.fill(cut(shadow,k),with:.color(sand(0x6a3511,0.85)))
    let fall = (1+7*v)*s
    if horizontal {
        let y = min(p.size.height-0.4, shadow.maxY+fall)
        wash(&g,CGRect(x:home.minX+0.35,y:r.maxY-k,width:r.width-0.7,height:y-r.maxY+k),
             [0x251003,0x422006,0x934d16],k)
    } else {
        let x = dx > 0 ? max(0.4,shadow.minX-fall) : r.maxX-k
        let end = dx > 0 ? r.minX+k : min(p.size.width-0.4,shadow.maxX+fall)
        let dark = [0x66320e,0x381906,0x2c1002]
        wash(&g,CGRect(x:x,y:r.minY+0.4,width:end-x,height:r.height-0.8),
             dx > 0 ? dark : dark.reversed(),k,across:true)
    }

    let thickness = p.returnDepth(lift)
    let body = r.union(r.offsetBy(dx:-dx*thickness,dy:horizontal ? thickness : 0))
    var side = g
    side.clip(to: cut(body,k))
    wash(&side,body,[0xb6772e,0x723811,0x9b5e27])
    if horizontal {
        let wr = CGRect(x:r.minX,y:r.maxY-1,width:r.width,height:thickness+1)
        wash(&side,wr,[0xb97732,0x904919,0x592606])
        toolBand(side,from:.init(x:r.maxX-2,y:wr.maxY),to:.init(x:r.minX+2,y:wr.maxY),
                 width:thickness,seed:seed+8,scale:s,light:false)
    } else {
        let wr = CGRect(x:dx > 0 ? body.minX : r.maxX-1,y:body.minY,width:thickness+1,height:r.height)
        let brown = [0x5a2b0e,0x914814,0xba7026]
        wash(&side,wr,dx > 0 ? brown : brown.reversed(),across:true)
        toolBand(side,from:.init(x:dx>0 ? wr.minX : wr.maxX,y:dx>0 ? wr.maxY : wr.minY),
                 to:.init(x:dx>0 ? wr.minX : wr.maxX,y:dx>0 ? wr.minY : wr.maxY),
                 width:thickness,seed:seed+8,scale:s,light:false)
    }
    texture(side,body,0.58,seed)

    let l = r.minX, t = r.minY, b = r.maxY, h = r.maxX
    let faceTop = [0xffe198,0xffe9ae,0xffe4a1,0xffdc8e,0xffe8aa,0xffdf9a][i%6]
    var c = g
    c.clip(to:cut(r,k))
    wash(&c,r,[0xfff2bf,0xd49037,0x8a4515])
    let inset = r.insetBy(dx:0.98*s,dy:1.42*s)
    wash(&c,inset,[0xf3bf65,0xffde95,0xf7c979,0xe5a954],k*0.75)
    var top: CGFloat, bottom: CGFloat, left: CGFloat, right: CGFloat
    if horizontal {
        top = p.compact ? (3.7 + 2.5*v)*s : min(9.3*s, p.crown-t)
        bottom = p.compact ? 4.2*s : max(1.35*s,min(6.0*s,b-(p.size.height-p.crown)))
        left = p.compact ? p.smallEnd : 3.0
        right = left
    } else {
        top = p.compact ? 4.1*s : min(5.7*s, r.height*0.093)
        bottom = top
        left = max(1.12*s,p.sideLimit - l)
        right = max(1.12*s,p.sideLimit - (p.size.width-h))
    }
    let face = CGRect(x:l+left,y:t+top,width:r.width-left-right,height:r.height-top-bottom)
    let relaxed = p.compact ? CGRect(x:face.minX,y:t+1.3*s,width:face.width,height:r.height-2.6*s) : face
    let plain = cut(relaxed,1.0*s)
    let smooth = GraphicsContext.Shading.linearGradient(
        Gradient(colors:[sand(faceTop),sand(0xffe2a0),sand(0xf8d18a)]),
        startPoint:face.origin,endPoint:CGPoint(x:face.minX,y:face.maxY))
    c.fill(plain,with:smooth)
    if p.compact {
        // Part the short bevel at the gauge's poles on very small stones.
        let keepOut = Path(ellipseIn:p.gaugeClearance)
        c.fill(keepOut,with:smooth)
        var mask = Path(r)
        mask.addPath(keepOut)
        c.clip(to:mask,style:FillStyle(eoFill:true))
    }
    texture(c,r,0.24,seed)
    let unit = horizontal ? s : s*1.07
    toolBand(c,from:.init(x:l+1,y:t+s),to:.init(x:h-1,y:t+s),width:top-s,
             seed:seed,scale:unit,light:true,cornerOnly:p.compact)
    toolBand(c,from:.init(x:h-1,y:b-s),to:.init(x:l+1,y:b-s),width:bottom-s,
             seed:seed+1,scale:unit,light:false,cornerOnly:p.compact)
    toolBand(c,from:.init(x:l+s,y:b-bottom+1),to:.init(x:l+s,y:t+top-1),
             width:left-s,seed:seed+2,scale:unit,light:true)
    toolBand(c,from:.init(x:h-s,y:t+top-1),to:.init(x:h-s,y:b-bottom+1),
             width:right-s,seed:seed+3,scale:unit,light:false)
    c.fill(polygon([(l,t),(h,t),(h-s*1.6,t+1.4*s),(l+s,t+1.4*s)]),with:.color(sand(0xfff3be)))
    c.fill(polygon([(l,t),(l+s,t+s),(l+s,b-s),(l,b)]),with:.color(sand(0xffe9a5)))
    c.fill(polygon([(l,b),(l+s,b-1.35*s),(h-s,b-1.35*s),(h,b)]),with:.color(sand(0x844615,0.84)))
}

func grit(_ g: inout GraphicsContext, _ p: BlockPlan, _ i: Int, _ lift: CGFloat, _ phase: CGFloat) {
    let r = p.front(lift)
    let origin = p.front(0.48)
    var rng = Quarry(i+907)
    for j in 0..<24 {
        let age = (phase-rng.pick(0.06,0.28))/0.72
        let radius = rng.pick(0.67,1.6)*min(1,p.scale)
        let drop = rng.pick(6,12)*min(1,p.scale)
        let drift = rng.pick(-2,2)
        let x: CGFloat, y: CGFloat
        if p.horizontal {
            x = r.midX + r.width*(j.isMultiple(of:2) ? -1 : 1)*rng.pick(0.16,0.46) + drift*age
            y = origin.maxY+0.6+age*age*min(drop,p.bounds.maxY-origin.maxY-radius-1)
            if y-radius < r.maxY { continue }
        } else {
            let off = rng.pick(1.6,6.95)*p.scale + drift*age*0.48
            if off < radius { continue }
            x = p.direction > 0 ? r.minX-off : r.maxX+off
            y = r.minY+r.height*rng.pick(0.13,0.67)+age*age*drop
        }
        guard age>0 && age<1 && y+radius < p.bounds.maxY && x-radius>0 && x+radius<p.size.width else { continue }
        let stone = polygon([(x-radius,y),(x,y-radius),(x+radius,y-radius*0.3),(x+radius*0.3,y+radius)])
        g.fill(stone,with:.color(sand(j%3 == 1 ? 0xffeba9 : 0xf4b953, min(1,(1-age)*4))))
    }
}
