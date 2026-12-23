import Foundation

for scale: CGFloat in [0.85, 1, 56.0/48, 1.5] {
    for width in 45...225 {
        let span = CGFloat(width)-12*scale
        let outer = UrchinShell.row(span,pitch:14*scale,stagger:false)
        let inner = UrchinShell.row(span,pitch:14*scale,stagger:true)
        expect(outer.count == inner.count+1,"paired rows")
        for i in inner.indices {
            expect(abs((outer[i]+outer[i+1])/2-inner[i]) < 0.001,"staggered")
            expect(outer[i+1]-outer[i] > 9*scale,"separate knobs")
        }
    }
}
for step in 0...100 {
    let delay = 1.6*Double(step)/100
    expect(Sprout.growth(-delay) == 0,"rest")
    expect(Sprout.growth(2.5-delay) == 1,"full extension")
    expect(Sprout.growth(5.59-delay) == 0,"withdrawn")
}
expect(abs(Sprout.growth(0.375)-0.5) < 0.001,"half grown")
expect(abs(Sprout.growth(3.475)-0.5) < 0.001,"half withdrawn")

for scale: CGFloat in [0.85, 1, 56.0/48, 1.5] {
    for sign: CGFloat in [-1,1] {
        for end in [true,false] {
            for inset: CGFloat in [5.05,5.6,7.3,7.5] {
                let y = (sign < 0 ? inset : 48-inset)*scale
                let knob = UrchinShell.Knob(x:20,y:y,d:5*scale,sign:sign,order:1,end:end)
                for sway: CGFloat in [-0.68,0,0.68] {
                    let v = knob.vector(unit:scale,amount:1,sway:sway)
                    let normal = sign*(end ? v.x : v.y)
                    let tangent = end ? v.y : v.x
                    expect(normal > 4*abs(tangent),"outward even at maximum sway")
                    expect(abs(tangent-sway*scale)<0.001,"only sway along edge")
                    if end {
                        expect(normal > 3*scale && normal < 6*scale,"end spine within expanded clip")
                    } else {
                        expect(normal < inset*scale && normal > 0.6*inset*scale,"rounded tip stays within rim")
                    }
                }
            }
        }
    }
}
for phase in [-1.6,0,0.25,2.5,4.5] {
    expect(Sprout.extensionAmount(phase,preview:true,reduce:false,pressed:false)==1,"preview fully grown")
    expect(Sprout.extensionAmount(phase,preview:false,reduce:true,pressed:false)==1,"still under Reduce Motion")
    expect(Sprout.extensionAmount(phase,preview:false,reduce:false,pressed:true)==0.58,"press shortens")
    expect(Sprout.extensionAmount(phase,preview:false,reduce:false,pressed:false)==Sprout.growth(phase),"live wave")
}

for inner in [true,false] {
    var previous: CGFloat = 0
    for step in 0...50 {
        let t = CGFloat(step)/100
        let size = UrchinShell.diameter(t,inner:inner)
        expect(size > previous && size >= 2 && size <= 6,"graded toward centre")
        expect(abs(size-UrchinShell.diameter(1-t,inner:inner)) < 0.001,"symmetric sizes")
        previous = size
    }
    expect(abs(previous-(inner ? 6 : 3.3)) < 0.001,"peak diameter")
}
var lengths = [CGFloat]()
for step in 0...100 {
    let knob = UrchinShell.Knob(x:20,y:7.3,d:6,sign:-1,order:CGFloat(step)/100)
    let v = knob.vector(unit:1,amount:1,sway:0)
    expect(v.x == 0 && v.y < 0 && -v.y+0.875 < 7.3,"rounded needle clears edge")
    lengths.append(-v.y)
}
expect((lengths.max() ?? 0)-(lengths.min() ?? 0) > 1,"varied lengths")
