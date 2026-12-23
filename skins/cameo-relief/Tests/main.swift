import SwiftUI

// Clearances for the 1x sample text and 30 pt diameter ring.
func clearance(_ path: Path, _ plate: Plate) -> CGFloat {
    var nearest: CGFloat = 100
    for k in 1...36 {
        let point = path.trimmedPath(from:0,to:CGFloat(k)/36).currentPoint ?? .zero
        let u = abs(point.x-plate.width/2)
        let v = abs(point.y-plate.depth/2)
        if plate.compact {
            nearest = min(nearest,hypot(u,v)-15)
        } else {
            let dx = max(0,u-plate.width/2+(plate.side ? 14 : 4))
            let dy = max(0,v-plate.depth/2+(plate.side ? 14 : 15))
            nearest = min(nearest,hypot(dx,dy))
        }
    }
    return nearest
}

for side in [true,false] {
    for w: CGFloat in [40,45,51,72,123,172,200,222] {
        let plate = Plate(slot:CGRect(x:0,y:0,width:w,height:40),side:side,depth:side ? 56:48,index:2)
        let c = Circuit(plate:plate,previousGauge:false,nextGauge:w == 172)
        let mark = "side \(side), width \(w)"
        let required: CGFloat = side || plate.compact ? 8 : 5
        var last: CGFloat = -1
        for edge in WreathEdge.allCases {
            var nearest: CGFloat = 100
            var margin: CGFloat = 100
            var minimumBud: CGFloat = 100
            let transform = edge.transform(plate)
            for i in 0..<c.count(edge) {
                let d = c.distance(edge,i)
                expect(d>last,"Strict progression around frame")
                last=d
                expect(Wreath.progress(1.1*d/1.4,d)<0.001,"Tucked")
                expect(abs(Wreath.progress((1.1*d+0.15)/1.4,d)-0.5)<0.001,"Half open")
                expect(Wreath.progress((1.1*d+0.3)/1.4,d)>0.999,"Fully open")
                for k in 0...10 {
                    let f = CGFloat(k)/10
                    for press: CGFloat in [0,1] {
                        let t = c.blade(edge,i,f,press).concatenating(transform)
                        let p = Acanthus.outline.applying(t)
                        let r = p.boundingRect
                        if press == 0 { minimumBud=min(minimumBud,max(r.width,r.height)) }
                        margin=min(margin,r.minY,plate.depth-r.maxY)
                        if k%2 == 0 { nearest=min(nearest,clearance(p,plate)) }
                    }
                }
            }
            expect(minimumBud >= 3.05,"Readable opening \(mark) \(edge) \(minimumBud)")
            expect(nearest >= required-0.001,"Clear \(mark) \(edge) \(nearest)")
            expect(margin >= 0,"In canvas \(mark) \(edge) \(margin)")
        }
        expect(last==1,"Circuit closes")
        if plate.compact {
            var nearest: CGFloat = 100
            var margin: CGFloat = 100
            for k in 0...30 {
                for press: CGFloat in [0,0.5,1] {
                    let t = c.shoulder(false,CGFloat(k)/30,press)
                    let p = Acanthus.outline.applying(t)
                    nearest=min(nearest,clearance(p,plate))
                    margin=min(margin,p.boundingRect.minY)
                }
            }
            expect(nearest>=8-0.001,"Shoulder \(mark) \(nearest)")
            expect(margin>=0,"Shoulder inside canvas \(mark) \(margin)")
        }
        for v:CGFloat in [-1,0,1] {
            let x: CGFloat = side ? -1.7 : -2.75
            let len: CGFloat = side ? (plate.compact ? 8.8:10) : (plate.compact ? 6.7:9)
            let high: CGFloat = plate.compact ? (side ? 6.5 : 3.25) : 6.5
            let a = Acanthus.fitted(Acanthus.pose(x,4,len,6.6,47+5*v,1,0),1...(side ? 12.7:9.1))
            let b = Acanthus.fitted(Acanthus.pose(x,3.6,12+v,5.45,12+3*v,1,0),0.85...high)
            for t in [a,b] {
                let d = clearance(Acanthus.outline.applying(t),plate)
                expect(d>=required-0.001,"Resting corner \(mark) \(d)")
            }
        }
    }
}
let pressed = Acanthus.pose(0,0,10,6,7,1,1)
expect(abs(hypot(pressed.a,pressed.b)*11-7.4)<0.01,"Press shortens blade")
expect(abs(hypot(pressed.c,pressed.d)*5.7-3)<0.01,"Press flattens blade")
