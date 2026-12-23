import SwiftUI

for edge in 0...2 {
    let vertical = edge != 0
    for count in [1,6,18] {
        var x:CGFloat = vertical ? 26 : 8
        let h:CGFloat = vertical ? 80 : 48
        var tiles = [CGRect]()
        for i in 0..<count {
            let span = CGFloat(45*(1+i%5))
            tiles.append(vertical ? CGRect(x:3,y:x,width:h-6,height:span) :
                          CGRect(x:x,y:4,width:span,height:h-8))
            x += span+6
        }
        let end = x+52
        let route = Route(h:h,end:end,vertical:vertical,left:edge == 1,tiles:tiles)
        let u = min(1.38,h/48)
        let margin = (vertical ? 3.25 : 2.8)*u
        func across(_ p:CGPoint) -> CGFloat { vertical ? (edge == 1 ? p.x : h-p.x) : h-p.y }
        expect(abs(route.width/u-1.3)<0.001,"fine ink")
        let first = route.position(0)
        let final = route.position(route.length)
        expect(abs(across(first)-margin)<0.001 && abs(across(final)-margin)<0.001,"straight ends")
        expect(abs((vertical ? final.y : final.x)-end)<0.001,"sampled path reaches exit")
        var prev = first
        var smooth = true
        for d in stride(from:CGFloat(1.6),to:route.length,by:1.6) {
            let p = route.position(d)
            if hypot(p.x-prev.x,p.y-prev.y)>1.601 { smooth = false }
            prev = p
        }
        expect(smooth,"30 frames per second at 48 points per second")
        var moves = 0
        route.line.forEach { if case .move = $0 { moves += 1 } }
        expectEqual(moves,1,"one unbroken stroke")
        expectEqual(route.loops.count,count,"one loop per tile")
        let bounds = CGRect(x:0,y:0,width:vertical ? h : end,height:vertical ? end : h)
        for loop in route.loops {
            var curves = [CGPoint]()
            loop.forEach { if case .curve(let p,_,_) = $0 { curves.append(p) } }
            expectEqual(curves.count,8,"four curl arcs and four corners")
            if curves.count >= 4 {
                let diameter = hypot(curves[0].x-curves[2].x,curves[0].y-curves[2].y)
                expect(abs(diameter/u-5.6)<0.001,"round curl diameter")
                if let exit = loop.currentPoint {
                    expect(abs(across(exit)-margin)<0.001 && abs(across(curves[3])-margin)<0.001,"exactly retraced edge")
                }
            }
            expect(bounds.contains(loop.boundingRect.insetBy(dx:-1.425*route.width,dy:-1.425*route.width)),"pressed ink fits")
        }
        let samples = (1...500).compactMap { route.line.trimmedPath(from:0,to:CGFloat($0)/500).currentPoint }
        expectEqual(samples.count,500,"dot follows route")
        expect(samples.allSatisfy { bounds.insetBy(dx:-0.01,dy:-0.01).contains($0) },"dot stays on bar")
        if let p = samples.last { expect(abs((vertical ? p.y : p.x)-end)<0.1,"dot exits far end") }
    }
}
