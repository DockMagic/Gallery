import Foundation

expect(Wool.image?.width == 384,"woven repeat")
for i in 0..<128 { expect(Wool.yarn(i) == Wool.yarn(i+128),"matching seam") }
for s: CGFloat in [0.58, 0.8, 1, 1.2, 1.5] {
    for ratio in 1...5 {
        let r = CGRect(x:0,y:0,width:CGFloat(ratio)*65*s,height:65*s)
        func cut(_ p: CGFloat) -> Cut { Cut(r:r,s:s,pull:p) }
        let rest = cut(0), hover = cut(1), press = cut(1.28)
        expect(abs(hover.buckle-rest.buckle-6*s)<0.001,"one notch from each end")
        expect(rest.face.contains(hover.face) && hover.face.contains(press.face),"progressive fit")
        expect(press.buckle+7*s < r.width/2,"hardware stays at its end")
        expect((5...6).contains(rest.fringe),"fringe length")
        for gap: CGFloat in [4,6,10,18] {
            let last = r.maxX+gap+rest.endInset
            let folds = Cut.folds(from:rest.face.maxX,to:last,height:r.height,scale:s)
            expect((2...3).contains(folds.count),"knife pleats")
            expect(abs(folds.reduce(0){ $0+$1.width }-(last-rest.face.maxX))<0.001,"gap covered")
            for pair in zip(folds,folds.dropFirst()) {
                expect(abs(pair.0.maxX-pair.1.minX)<0.001,"adjacent folds")
            }
        }
        for half in [hover.face.width/2,hover.face.height/2] {
            var previous: CGFloat = 0
            for j in 1...10 {
                let d = cut(CGFloat(j)/10).glowDistance(half:half,sett:s)
                expect(d>previous,"light spreads outward")
                previous = d
            }
            expect(previous>half,"reaches edges")
            expect(cut(0.65).glowDistance(half:half,sett:s)<half,"preview in progress")
        }
    }
}
