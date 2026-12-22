import Foundation

for side in [false,true] {
    for length in [100,280,640,1400,2400] {
        let bounds = CGRect(x:0,y:0,width:side ? 77 : length,height:side ? length : 68)
        let inset:CGFloat = side ? 2.25 : 3.25
        let rim = BorderLights(bounds.insetBy(dx:inset,dy:inset),gap:side ? 11 : 14,depth:3,corner:6)
        let n = rim.points.count
        for (i,p) in rim.points.enumerated() {
            let q = rim.points[(i+1)%n]
            expect(hypot(p.x-q.x,p.y-q.y)>5,"Distinct lamps")
            expect(bounds.insetBy(dx:inset,dy:inset).insetBy(dx:-0.01,dy:-0.01).contains(p),"Inside rim")
            func brightness(_ t:Double)->Double { BorderLights.intensity(i,count:n,time:t) }
            for tick in 0..<30 {
                let t = Double(tick)/6
                expect((0...1).contains(brightness(t)),"Range")
                expect(abs(brightness(t+5)-brightness(t))<0.00001,"Five second cycle")
                expect(abs(brightness(t+1/6)-brightness(t))<0.14,"Gentle change")
            }
            let delay = 5*((Double(n)/10).rounded())/Double(n)
            expect(abs(brightness(0)-BorderLights.intensity((i+1)%n,count:n,time:delay))<0.00001,"Clockwise chase")
        }
    }
}
for size in [CGSize(width:71,height:69),CGSize(width:274,height:65),CGSize(width:71,height:182)] {
    let r = CGRect(origin:.zero,size:size)
    let ring = BorderLights(r,gap:9,depth:0,corner:7)
    expect(ring.trim.boundingRect == r,"Hover spans full tile")
}
func luminance(_ rgb:[Double])->Double {
    var sum = 0.0
    for (c,w) in zip(rgb,[0.2126,0.7152,0.0722]) {
        let linear: Double = c <= 0.04045 ? c/12.92 : pow((c+0.055)/1.055,2.4)
        sum += w * linear
    }
    return sum
}
for text in [[1.0,0.965,0.85],[1.0,0.85,0.71]] {
    let ratio = (luminance(text)+0.05)/(luminance([0.72,0.035,0.105])+0.05)
    print("Contrast against brightest red",ratio)
    expect(ratio>4.5,"Cream on red")
}
