import SwiftUI

for side in [false,true] {
    for length in [90.0,360,1500,2400] {
        let size = side ? CGSize(width:54,height:length) : CGSize(width:length,height:54)
        let faces = Face.mesh(size,vertical:side)
        var area = 0.0
        for f in faces {
            var points = [CGPoint]()
            f.shape.forEach { element in
                switch element {
                case .move(let p), .line(let p): points.append(p)
                default: break
                }
            }
            let a = points[0], b = points[1], c = points[2]
            let delta = (b.x-a.x)*(c.y-a.y)-(c.x-a.x)*(b.y-a.y)
            expect(side ? delta < 0 : delta > 0,"no folded triangles")
            area += abs(delta)*0.5
            expect((0...1).contains(f.x) && (0...1).contains(f.y),"centroid")
        }
        expect(abs(area-length*54)<0.001,"full coverage")
    }
}
for i in 0...100 {
    let phase = Double(i)/100
    let peak = 0.85*phase+0.23
    expect(Cut.flash(peak,phase)>0.999,"peak")
    expect(Cut.flash(peak+0.0625,phase)>0.8,"visible at 8 fps")
    expect(Cut.flash(1.32,phase)==0,"settled")
    let l = Cut.light(phase*32,0.98,0.5,0)
    expect((0...1).contains(l),"light range")
}
expect(Cut.light(0,0.98,0.5,0)>0.99 && Cut.light(16,0.98,0.5,0)<0.01,"moving light")
expect(abs(Cut.light(32,0.98,0.5,0)-1)<0.0001,"continuous loop")
let env = EnvironmentValues()
for f in Face.mesh(CGSize(width:1600,height:48), vertical:false) {
    let base = f.color.resolve(in:env)
    let light = f.edge ? 0.46 : 0.18
    func channel(_ value: Float, _ highlight: Double, _ plate: Double) -> Double {
        let lit = Double(value)*(1-light) + highlight*light
        return lit*0.43+plate*0.57
    }
    let r = channel(base.red,0.38,0.002)
    let g = channel(base.green,1,0.036)
    let b = channel(base.blue,0.92,0.115)
    func linear(_ c: Double) -> Double { pow((c+0.055)/1.055,2.4) }
    let lum = 0.2126*linear(r)+0.7152*linear(g)+0.0722*linear(b)
    expect(1.05/(lum+0.05)>4.5,"white contrast on plate at peak light")
}
