import SwiftUI
import AppKit
let cases: [(side:Bool, w:CGFloat, h:CGFloat)] = [
    (false,63,65), (false,45,45), (false,71,65), (false,90,90),
    (true,71,53), (true,62.82,46.82), (true,71,69), (true,71,98), (true,71,107),
    (true,94,146), (false,225,45), (false,196,65), (false,353,65), (false,450,90)
]
let mounts = cases.enumerated().map { index, size in
    let (side,w,h) = size
    let rect = CGRect(x:side ? 3:12,y:side ? 24:6,width:w,height:h)
    let bar = CGSize(width:w+(side ? 6:120),height:h+(side ? 54:12))
    return Mount(r:rect,side:side,bar:bar,index:index)
}
for m in mounts {
    let r = m.r
    let mid = point(r.midX,r.midY)
    var edge = CGFloat.infinity
    var ropeDepth: CGFloat = 0
    func measure(_ p: CGPoint) {
        let c = m.canvas
        edge = min(edge,p.x-c.minX,c.maxX-p.x,p.y-c.minY,c.maxY-p.y)
    }
    for i in 0...720 {
        let d = m.length*CGFloat(i)/720
        let width = m.thickness(m.location(d))
        let inner = m.location(d,-0.585*width-0.31)
        ropeDepth = max(ropeDepth,min(inner.x-r.minX,r.maxX-inner.x,inner.y-r.minY,r.maxY-inner.y))
        measure(inner)
        measure(m.location(d,0.57*width))
    }
    for s in m.stones {
        let angle = m.stoneAngle*CGFloat.pi/180
        // Exact projections of the offset, rotated shadow ellipse on both axes.
        let x = m.stoneSize.width/2+0.65
        let y = m.stoneSize.height/2+0.65
        let dx = hypot(x*cos(angle),y*sin(angle))
        let dy = hypot(x*sin(angle),y*cos(angle))
        let shadow = point(s.x-0.32*sin(angle),s.y+0.32*cos(angle))
        measure(point(shadow.x-dx,shadow.y-dy))
        measure(point(shadow.x+dx,shadow.y+dy))
        let xDepth = min(shadow.x-r.minX,r.maxX-shadow.x)+dx
        let yDepth = min(shadow.y-r.minY,r.maxY-shadow.y)+dy
        expect(yDepth<8 && (m.wide || xDepth<8),"bezel projections at \(r.size)")
    }
    expect(edge>0,"stays inside canvas at \(r.size)")
    expect(ropeDepth<=6,"rope depth \(ropeDepth) at \(r.size)")
    expect(m.location(0)==m.location(m.length),"closed rope")
    var previous = -1.0
    for i in 0...27 {
        let p = Polish(rect:m.track,progress:CGFloat(i)/27)
        let a = p.amount(mid)
        expect(a>=previous && a<=1,"polish advances")
        previous = a
        if i==0 || i==27 {
            for s in m.stones { expectEqual(p.amount(s),CGFloat(i)/27) }
        }
    }
    let p = Polish(rect:m.track,progress:0.53)
    expect(p.amount(m.stones[0])>0.98 && p.amount(m.stones[1])<0.02,"one polished stone at midpoint")
}
for h in stride(from:32.0,through:130.0,by:1.0) {
    for multiple in [1.5,2,3,4,5] {
        let r = CGRect(x:12,y:6,width:h*multiple,height:h)
        let m = Mount(r:r,side:false,bar:CGSize(width:r.width+96,height:h+12),index:0)
        expect(m.track.minY-r.minY+0.585*m.rope+0.31<6,"rope inside allowance")
        let angle = m.stoneAngle*Double.pi/180
        let yExtent = hypot((m.stoneSize.width/2+0.65)*sin(angle),(m.stoneSize.height/2+0.65)*cos(angle))+0.32*abs(cos(angle))
        for s in m.stones {
            expect(min(s.y-r.minY,r.maxY-s.y)+yExtent < 8,"rotated bezel and shadow")
        }
    }
}
// Check the straight runs through the full transition from short to tall plates.
for w: CGFloat in [45, 52, 62.82, 71, 94, 110] {
    for h in stride(from:32.0,through:180.0,by:1.0) {
        let r = CGRect(x:3,y:24,width:w,height:h)
        let m = Mount(r:r,side:true,bar:CGSize(width:w+6,height:h+78),index:0)
        let top = point(r.midX,m.track.minY)
        let left = point(m.track.minX,r.midY)
        expect(top.y-r.minY+0.585*m.thickness(top)+0.31 <= 6,"top and bottom rope")
        expect(left.x-r.minX+0.585*m.thickness(left)+0.31 <= 6,"left and right rope")
    }
}
for side in [true,false] {
    let profile = CuffProfile(w:380,h:77,side:side)
    // Use Core Graphics for containment at the exact line/curve junction.
    let limit = profile.solderLimit.cgPath
    let cuff = profile.boundary(0).cgPath
    for x in stride(from:0.0, through:76.0, by:0.5) {
        for y in stride(from:0.0,through:15.0,by:0.5) {
            for p in [point(x,y), point(380-x,77-y)] {
                let q = side ? point(p.y,p.x) : p
                if limit.contains(q) && !cuff.contains(p) { expect(false,"solder outside cuff") }
            }
        }
    }
    expect(!limit.contains(point(2,2)), "corner excluded")
    expect(limit.contains(point(32,32)), "solder allowed on band")
}

// Rasterize only the ornament layers so even a curved strand crossing the
// padded rectangle shows up in the alpha channel.
@MainActor func verifyDrawing(_ m: Mount, _ progress: CGFloat, _ pressure: CGFloat, ropeOnly: Bool) {
    let tile = Setting(m:m,progress:progress,pressure:pressure)
    let view = Canvas { g,_ in
        g.translateBy(x:-m.canvas.minX,y:-m.canvas.minY)
        tile.drawRope(g)
        if !ropeOnly {
            for (i,s) in m.stones.enumerated() { tile.drawStone(g,center:s,tail:i == 1) }
        }
    }
        .frame(width:m.canvas.width,height:m.canvas.height)
    let renderer = ImageRenderer(content:view)
    renderer.scale = 3
    guard let image = renderer.cgImage else { expect(false,"Image unavailable"); return }
    let bitmap = NSBitmapImageRep(cgImage:image)
    let r = m.r.offsetBy(dx:-m.canvas.minX,dy:-m.canvas.minY)
    let inset: CGFloat = ropeOnly ? 6 : 8
    let protected = r.insetBy(dx:inset,dy:inset)
    var found = false
    var intrusion = false
    var maxDepth: CGFloat = 0
    for i in 0..<image.width {
        for j in 0..<image.height {
            let pos = point((CGFloat(i)+0.5)/3,(CGFloat(j)+0.5)/3)
            guard let color = bitmap.colorAt(x:i,y:j), color.alphaComponent > 0.06 else { continue }
            found = true
            if protected.contains(pos) { intrusion = true }
            maxDepth = max(maxDepth,min(pos.x-r.minX,r.maxX-pos.x,pos.y-r.minY,r.maxY-pos.y))
        }
    }
    expect(found,"ornaments rendered")
    expect(!intrusion,"\(m.r.size) depth \(maxDepth), limit \(inset), polish \(progress), press \(pressure)")
}

MainActor.assumeIsolated {
    for m in mounts {
        for (progress,pressure) in [(0.0,0.0),(0.53,0),(1,0),(1,1)] {
            verifyDrawing(m,progress,pressure,ropeOnly:true)
            verifyDrawing(m,progress,pressure,ropeOnly:false)
        }
    }
}
