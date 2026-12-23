import SwiftUI

for side in [false,true] {
    let size = side ? CGSize(width:56,height:420) : CGSize(width:872,height:48)
    let loom = Loom(size,side:side)
    let r = CGRect(x:7,y:14,width:51,height:40)
    expectEqual(loom.rect(loom.rect(r)),r,"Orientation is reversible")
    if side {
        let left = Loom(size,side:true,mirror:true)
        expectEqual(left.rect(r).minY, size.width-r.maxX,"Wave sits on outer left")
        expectEqual(loom.rect(r).maxY, r.maxX,"Wave sits on outer right")
    }
    for frame in 0...96 {
        let time = CGFloat(frame)/8
        var lo = loom.breadth
        var hi:CGFloat = 0
        for x in stride(from:0.0,to:loom.length,by:3.0) {
            let y = loom.hem(x,time)
            lo = min(lo,y)
            hi = max(hi,y)
        }
        expect(hi-lo > 3.95 && hi<=loom.breadth-0.33 && lo>=loom.breadth-4.36,"Four point moving hem")
    }
    for w in 40...220 {
        let band = Band(width:CGFloat(w),height:side ? 51:40,breadth:loom.breadth,side:side)
        let columns = band.columns()
        expect(columns.count >= 2,"Corner anchors")
        if !band.square {
            let gaps = zip(columns,columns.dropFirst()).map { $1-$0 }
            expect(gaps.allSatisfy { $0>=7 && $0<=9 },"Regular pitch at width \(w)")
        }
        let motifs = band.motifs(loom,w%6)
        expect(motifs.contains { $0.extra },"Hover adds motifs")
        for m in motifs where m.extra {
            let stage = Band.phase(0.64,m.position,preview:true)
            expect(stage==0 || stage==1,"Only complete motifs in the preview")
        }
    }
}

for edge in 0...2 {
    let side = edge != 0
    let loom = Loom(side ? CGSize(width:56,height:420) : CGSize(width:872,height:48),
                    side:side,mirror:edge==1)
    let band = Band(width:40,height:side ? 51:40,breadth:loom.breadth,side:side)
    let center = loom.screen(20,loom.breadth/2)
    let motifs = band.motifs(loom,2)
    var minimum: CGFloat = 100
    var closest = CGPoint.zero
    for step in 0...20 {
        let fold = CGFloat(step)/20
        for motif in motifs {
            for r in motif.courses(fold,1) {
                let rect = r.insetBy(dx:-0.38-(side ? 0 : 1),dy:-0.34-(side ? 0.72 : 0))
                let dx = max(0,rect.minX-center.x,center.x-rect.maxX)
                let dy = max(0,rect.minY-center.y,center.y-rect.maxY)
                let gap = hypot(dx,dy)-14.5
                if gap<minimum {
                    minimum = gap
                    closest = motif.center
                }
                let bounds = side ? CGRect(x:0,y:-4,width:56,height:48) : CGRect(x:-4,y:0,width:48,height:48)
                expect(bounds.contains(r.insetBy(dx:-0.38,dy:-0.34)),"Room for the thread backing")
            }
        }
    }
    print("Ring clearance on edge \(edge): \(minimum), closest \(closest)")
    expect(minimum>=8,"Ring clearance through hover, press and sway")
    if side {
        let clock = Band(width:50,height:51,breadth:56,side:true)
        let extras = clock.motifs(loom,1).filter { $0.extra }
        for x in [0,48] {
            let row = extras.filter { $0.center.x >= CGFloat(x) && $0.center.x <= CGFloat(x+8) }
            expect(row.count>=3,"Three or more new motifs down each side of the clock")
            expect(row.filter { $0.position<=0.64 }.count>=2,"Side preview reaches both rows")
        }
    }
}

expect(Band.stitch(0.64,0.25)==1 && Band.stitch(0.64,0.95)==0,"Hover preview mid weave")
for i in 0...100 {
    let u = CGFloat(i)/100
    expect(Band.stitch(0,u)==0 && Band.stitch(1,u)>0.999,"Full range of stitches")
    expect(Band.stitch(u,0.1) >= Band.stitch(u,0.6),"Travel order")
}
func luminance(_ rgb:[Double])->Double {
    zip(rgb,[0.2126,0.7152,0.0722]).reduce(0) { $0 + pow(($1.0+0.055)/1.055,2.4)*$1.1 }
}
for ink in [[0.10,0.18,0.23],[0.22,0.29,0.33]] {
    expect((luminance([0.84,0.83,0.80])+0.05)/(luminance(ink)+0.05)>4.5,"Slate on shadowed ivory")
}

// The gallery sheet scales a 77 pt bar down to fit the image.
for edge in 0...2 {
    let side = edge != 0
    let loom = Loom(side ? CGSize(width:77,height:580) : CGSize(width:1400,height:77),
                    side:side,mirror:edge==1)
    let widths = side ? [98,69,53,107,82,69] : [196,273,63,274,353,71]
    let height: CGFloat = side ? 71 : 65
    for (index,w) in widths.enumerated() {
        let band = Band(width:CGFloat(w),height:height,breadth:77,side:side)
        let motifs = band.motifs(loom,index)
        let cols = band.columns()
        expect(zip(cols,cols.dropFirst()).allSatisfy { (7...9).contains($1-$0) },"Pitch")
        for motif in motifs {
            let phase = Band.phase(0.64,motif.position,preview:true)
            expect(phase==0 || phase==1,"Whole motifs at preview")
            if !motif.extra || phase==1 {
                expectEqual(motif.courses(0,1).count,motif.kind.picks.count,"All picks present")
            }
        }
        if index==1 && side {
            for x in [CGFloat(0),66] {
                let row = motifs.filter { $0.extra && $0.center.x>=x && $0.center.x<x+11 }
                expect(row.count>=4,"Four new motifs per side on the 9:41 tile")
                expect(row.filter { $0.position<=0.64 }.count>=2,"Half woven clock")
            }
        }
        if index != 2 { continue }
        let center = loom.screen(CGFloat(w)/2,38.5)
        var nearest:CGFloat = 100
        var anchor = CGPoint.zero
        for step in 0...20 {
            for m in motifs {
                for pick in m.courses(CGFloat(step)/20,1) {
                    let r = pick.insetBy(dx:side ? -0.38 : -1.38,dy:side ? -1.06 : -0.34)
                    let dx = max(0,center.x-r.maxX,r.minX-center.x)
                    let dy = max(0,center.y-r.maxY,r.minY-center.y)
                    let gap = hypot(dx,dy)-(side ? 20.25 : 23.25)
                    if gap<nearest {
                        nearest = gap
                        anchor = m.center
                    }
                }
            }
        }
        print("Preview ring gap at edge \(edge): \(nearest), nearest \(anchor)")
        expect(nearest>=8,"Ring in the gallery preview")
    }
}
