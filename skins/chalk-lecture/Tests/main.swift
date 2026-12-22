import Foundation
expectEqual(Sketch.phase(1,0).draw,1)
expectEqual(Sketch.phase(14.8,0).wipe,1)
expectEqual(Sketch.phase(15,0).draw,0)
expect(Sketch.phase(16,0).draw > 0.4,"drawing")
expect(Sketch.phase(14.2,0).wipe > 0.5,"wiping")
for n in [1,2,6,18] {
    for side in [true,false] {
        let length = Double(n)*105
        var rects = (0..<n).map { i -> CGRect in
            let a = Double(i)*105
            return side ? CGRect(x:3,y:24+a,width:71,height:99) : CGRect(x:12+a,y:6,width:95,height:65)
        }
        if side {
            rects += [CGRect(x:30,y:4,width:16,height:16),CGRect(x:15,y:length+27,width:46,height:1),CGRect(x:14,y:length+37,width:49,height:22)]
        } else {
            rects += [CGRect(x:length+14,y:16,width:1,height:45),CGRect(x:length+44,y:6,width:30,height:60)]
        }
        let size = side ? CGSize(width:77,height:length+70) : CGSize(width:length+95,height:78)
        let b = Board(size:size,obstacles:rects,side:side,tiles:Array(rects.prefix(n)))
        expect(b.sketches.count >= 2,"doodles")
        expect(b.supplies.count >= 3,"chalk and eraser")
        expect(b.supplies.dropFirst().allSatisfy{$0.0.width > $0.0.height*2},"flat chalk")
        if n >= 6 {
            expect(Set(b.sketches.map{$0.kind}).count == 3,"all motifs")
            expect(b.sketches.count >= n,"distributed")
        }
        for r in b.sketches.map({$0.box}) + b.supplies.map({$0.0}) {
            expect(!rects.dropFirst(n).contains(where:{$0.intersects(r)}),"clear controls")
            for tile in rects.prefix(n) {
                expect(!tile.insetBy(dx:3,dy:3).intersects(r.insetBy(dx:-0.85,dy:-0.85)),"clear content")
                expect(b.clearsPlate(r,tile),"clear rounded plate")
            }
            expect(CGRect(origin:.zero,size:size).contains(r),"whole")
        }
        for r in rects.prefix(n) {
            let points = (0...216).map { loopPoint(r,Double($0)*Double.pi/100-1.22) }
            expect(points.allSatisfy{CGRect(origin:.zero,size:size).contains($0)},"fits")
            expect(points.map{$0.x}.max()! - points.map{$0.x}.min()! >= r.width-1,"full width")
            expect(points.map{$0.y}.max()! - points.map{$0.y}.min()! >= r.height-1,"full height")
        }
    }
}
func luminance(_ r:Double,_ g:Double,_ b:Double) -> Double {
    func linear(_ x:Double) -> Double { pow((x+0.055)/1.055,2.4) }
    return 0.2126*linear(r)+0.7152*linear(g)+0.0722*linear(b)
}
for ink in [luminance(1,0.995,0.95),luminance(1,0.92,0.59)] {
    expect((ink+0.05)/(luminance(0.12,0.33,0.265)+0.05) > 4.5,"slate contrast")
}
for side in [true,false] {
    let size = side ? CGSize(width:77,height:576) : CGSize(width:1386,height:77)
    let frames = side ? [CGRect(x:30,y:4,width:16,height:16),CGRect(x:3,y:24,width:71,height:503),CGRect(x:15,y:535,width:46,height:1),CGRect(x:14,y:545,width:49,height:22)] : [CGRect(x:12,y:6,width:1279,height:65),CGRect(x:1306,y:16,width:1,height:45),CGRect(x:1334,y:6,width:30,height:60)]
    let board = Board(size:size,obstacles:frames,side:side,tiles:[frames[side ? 1 : 0]])
    expectEqual(board.shelf,side ? 9 : 6)
    expect(Set(board.supplies.map{$0.1}) == Set([0,1,2]),"complete set")
    for m in board.sketches {
        expect(max(m.box.width,m.box.height) >= 9,"large doodle")
        expect(!board.supplies.contains{$0.0.intersects(m.box.insetBy(dx:-1.5,dy:-1.5))},"clear of supplies")
    }
}
