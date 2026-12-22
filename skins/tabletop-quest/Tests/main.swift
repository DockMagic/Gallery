import SwiftUI
import simd

func fixture(_ side: Bool, _ right: Bool, _ count: Int, _ depth: CGFloat, _ hover: Int?) -> Board {
    let unit = depth / (side ? 56 : 48)
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x:x*unit,y:y*unit,width:w*unit,height:h*unit)
    }
    var cursor: CGFloat = side ? 18 : 8
    var tiles = [CGRect]()
    for i in 0..<count {
        let length: CGFloat = side ? [72,50,38,79,60,51][i%6] : [123,171,40,172,222,44][i%6]
        tiles.append(side ? box(2,cursor,52,length) : box(cursor,4,length,40))
        cursor += length + (side ? 4 : 6)
    }
    let buttons = side ? [box(10,cursor+9,16,16),box(30,cursor+9,16,16),box(22,3,11,12)] :
                         [box(cursor+21,4,19,19),box(cursor+21,25,19,19)]
    let divider = side ? box(10,cursor+2,36,1) : box(cursor+2,9,1,30)
    return Board(size:side ? CGSize(width:depth,height:(cursor+32)*unit) : CGSize(width:(cursor+55)*unit,height:depth),
                 side:side,right:right,tiles:tiles,buttons:buttons,separator:divider,hover:hover)
}

for edge in 0...2 {
    for count in [1,2,3,6,15] {
        for d: CGFloat in [32,40,48,56,70,85] {
            let b = fixture(edge>0,edge==2,count,d,nil)
            let title = "edge \(edge) count \(count) depth \(d)"
            let bounds = CGRect(origin:.zero,size:b.size)
            if let die = b.die {
                expect(bounds.contains(die),title+" die fits")
                expect(!(b.obstacles+b.tiles).contains(where: { $0.intersects(die) }),title+" die is clear")
            } else { expect(false,title+" missing die") }
            let dieRect = b.die ?? .null
            var last = b.destination
            for i in 0..<count {
                let active = fixture(edge>0,edge==2,count,d,i)
                expect(active.destination > last,title+" pawn advances")
                last = active.destination
                let outline = cartouche(active.tiles[i]).boundingRect
                let expected = active.tiles[i]
                expect(outline.insetBy(dx:-0.001,dy:-0.001).contains(expected) && expected.insetBy(dx:-0.001,dy:-0.001).contains(outline),title+" hover size")
            }
            for u in stride(from:b.destination,through:last,by:4.5) {
                let size = b.pawnSize
                for lift: CGFloat in [0,0.26*size] {
                    let p = b.seat(u,lift:lift,height:size)
                    let r = CGRect(x:p.x-0.46*size,y:p.y-(b.side ? 0.59 : 1.08)*size,width:size*0.92,height:1.17*size)
                    expect(bounds.contains(r),title+" pawn fits")
                    expect(!r.intersects(dieRect),title+" pawn clear of die")
                    expect(!b.obstacles.contains(where: { $0.intersects(r) }),title+" pawn clear of controls")
                }
            }
        }
    }
}

for distance: CGFloat in [0,32,102,-165,1280] {
    let w = Walk(200,200+distance,now:100)
    expect(w.sample(100).position == 200,"starts at old position")
    expect(w.sample(100+w.duration).position == 200+distance,"lands at destination")
    expect(w.sample(105).lift == 0,"settles")
    for i in 0..<w.count {
        let t = 100+(Double(i)+0.45)*0.31
        let sample = w.sample(t)
        expect(abs(sample.lift-1) < 0.001,"hop apex")
        expect(Walk(sample.position,37,now:t).sample(t).position == sample.position,"mid-trip retarget")
    }
}
expect(turn(4)==0 && turn(7)==0 && turn(25)==0,"die rests")
expect(abs(turn(5.825) - .pi) < 0.001,"half roll")
expect(abs(turn(26.825) - .pi) < 0.001,"roll repeats")
expect(Icosahedron.triangles.count == 20,"twenty faces")
for i in 0...24 {
    let pts = Icosahedron.rotated(Double(i)*0.26)
    for tri in Icosahedron.triangles {
        let a = pts[tri[0]], b = pts[tri[1]], c = pts[tri[2]]
        expect(abs(simd_length(a)-1)<1e-8,"contained in bounding circle")
        expect(abs(simd_distance(a,b)-simd_distance(a,c))<1e-8,"rigid triangular faces")
    }
}

func luminance(_ rgb: Int) -> Double {
    let c = ink(rgb).resolve(in:EnvironmentValues())
    return 0.2126*Double(c.linearRed) + 0.7152*Double(c.linearGreen) + 0.0722*Double(c.linearBlue)
}
for paper in [0xffe9b5,0xffebac,0xffd47b,0xe1b36b,0xe1ac62,0xc1967d] {
    for sepia in [0x352012,0x492a13] {
        expect((luminance(paper)+0.05)/(luminance(sepia)+0.05) > 4.5,"text contrast")
    }
}
