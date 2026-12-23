import SwiftUI
expectEqual(Impact.squash(0),0,"rest")
expect(Impact.squash(0.23)>0.99,"compression")
expect(Impact.squash(0.49) < -0.37,"spring")
expect(Impact.squash(0.70)>0.14,"bounce")
expect(abs(Impact.squash(1)) < 0.001,"settled")
for side in [false,true] {
    let k: CGFloat = side ? 1.14 : 1
    let height: CGFloat = side ? 57 : 50
    let gap: CGFloat = side ? 3.6 : 6.3
    let margin: CGFloat = side ? 13 : 14
    for w: CGFloat in [45,90,135,180,225] {
        let slots = (0..<3).map { i in
            CGRect(x:20+CGFloat(i)*(w+gap),y:0,width:w,height:height)
        }
        func channels(_ push: Double) -> Channels {
            Channels(length:slots[2].maxX+55,height:height,k:k,slots:slots,active:1,push:push)
        }
        let rest = channels(0)
        let edges = rest.boundaries
        expectEqual(edges.count,4,"one divider per join plus two ends")
        for i in 1...2 {
            expect(abs(edges[i]-(slots[i-1].maxX+gap/2))<0.001,"shared midpoint")
            let x = edges[i]
            let resting = rest.divider(i,x).boundingRect
            expect(resting.width > 1.9*k,"bow at rest")
            expect(abs(resting.minY-rest.inset)<0.001,"no leading stub")
            expect(abs(resting.maxY-height+rest.inset)<0.001,"no trailing stub")
            let path = channels(1).divider(i,x)
            let tip = i == 1 ? path.boundingRect.minX : path.boundingRect.maxX
            expect(abs(tip-x)>1.5*k,"visible bulge")
        }
        for t in 0...101 {
            let push = t == 101 ? 1.12 : Impact.squash(Double(t)/100)
            let corners = channels(push).fillets
            let frame = channels(push).network.strokedPath(.init(lineWidth:4.35*k))
            for r in slots {
                for x in [r.minX+4,r.midX,r.maxX-4] {
                    for y in [margin,height/2,height-margin] {
                        expect(!frame.contains(CGPoint(x:x,y:y)) && !corners.contains(CGPoint(x:x,y:y)),"content clearance \(side) \(w) \(t) \(x) \(y)")
                    }
                }
            }
        }
    }
}
