import Foundation
var response = Response()
response.update(true,false,at:10)
let rest = response.sample(10)
let full = response.sample(11.6)
func near(_ x: CGFloat, _ y: CGFloat) -> Bool { abs(x-y) < 0.00001 }
expect(near(rest.fill,0) && near(response.sample(10.5).fill,1),"the panel fills in five tenths")
expect(near(rest.light,0.08) && near(response.sample(11.1).light,0.92),"the reflection travels across the binding")
expect(near(full.envelope,0) && near(response.until,11.6),"the wave stops")
let wide = Panel(span:283.8,chord:77,width:274,side:false,index:1)
let center = wide.edge(0.5,lower:false,wind:full)
expect(near(wide.edge(0.5,lower:false,wind:rest) - center,5),"five point bow")
let gusts = (0...48).map { response.sample(10+Double($0)/30) }
let waves = gusts.map { $0.ripple(0.5,lower:false) }
expect((waves.max() ?? 0) > 1.6 && (waves.min() ?? 0) < -1.2,"the hem oscillates")
response.update(true,true,at:12)
let push = response.sample(12.2)
expect(near(wide.edge(0.5,lower:false,wind:push) - center,4),"press takes four points out of the bow")
response.update(true,false,at:12.25)
expect(near(response.sample(12.57).fill,1),"press releases")
response.update(false,false,at:13)
expect(near(response.sample(13.4).fill,0),"relax")
response.update(true,false,at:14)
let half = response.sample(14.25)
response.update(true,true,at:14.25)
expect(near(response.sample(14.25).fill,half.fill),"mid-flight press")
response.update(false,false,at:14.4)
expect(near(response.sample(14.81).fill,0),"interrupted hover settles")

for side in [true,false] {
    for h: CGFloat in [45,57,69,77,96] {
        for length in [1.15,2,4.6,11,28] {
            let profile = TrailingEdge(span:h*length,chord:h,side:side,squares:[])
            let steps = zip(profile.cuts,profile.cuts.dropFirst())
            expect(steps.allSatisfy { $0 < $1 },"ordered panels")
            expect(profile.cuts.allSatisfy { near(profile.border(at:$0),0.65) || $0 == h*length },"scallop ends")
        }
        for ratio: CGFloat in [0.68,0.88,1,2,3.2,5] {
            let w = h*ratio
            let p = Panel(span:w+(side ? 4.9 : 9.8),chord:h,width:w,side:side,index:0)
            expect(p.x1>p.x0 && p.end - p.endLift(full) > 0,"no clipping on short ends")
            for lower in [false,true] {
                var okay = true
                for wind in gusts + [push] {
                    for i in 0...32 {
                        let u = CGFloat(i)/32
                        let d = p.edge(u,lower:lower,wind:wind)
                        okay = okay && d > 0 && d < h*0.23
                        if i == 0 || i == 32 { okay = okay && near(d,p.edge(u,lower:lower,wind:rest)) }
                    }
                }
                expect(okay,"protected face and fixed anchors")
            }
        }
    }
    // Ring samples from the layout renderer, including the inner seam.
    let w: CGFloat = side ? 53 : 63
    let panel = Panel(span:w+(side ? 4.9 : 9.8),chord:77,width:w,side:side,index:2)
    let radius: CGFloat = side ? 20 : 24
    let mid = panel.span / 2
    var nearest = mid - panel.end
    for wind in gusts + [push] {
        for i in 0...100 {
            let u = CGFloat(i)/100
            let x = panel.x0 + (panel.x1-panel.x0)*u
            let d = panel.edge(u,lower:false,wind:wind)
            nearest = min(nearest,hypot(x-mid,38.5-d))
            let cx = panel.end+panel.dart*u
            let cy = 15 + (panel.edge(0,lower:false,wind:wind)-15)*u
            nearest = min(nearest,hypot(cx-mid,38.5-cy))
        }
    }
    let room = nearest - radius - 1.65 * panel.seamWeight
    print("Ring clearance",side ? "side" : "bottom",room)
    expect(room >= 8,"ring has eight clear points")
}

// Side clock with the larger of the two labels. The white reserve is
// measured to the inside of the double seam, including during the gust.
let narrow = Panel(span:73.9,chord:77,width:69,side:true,index:1)
var reserve = CGFloat.greatestFiniteMagnitude
for wind in gusts + [push] {
    for lower in [true,false] {
        for i in 0...100 {
            let u = CGFloat(i)/100
            let d = narrow.edge(u,lower:lower,wind:wind)
            let y = max(d,4.55)
            let lip = min(1.7*wind.fill,max(0,narrow.edge(u,lower:lower,wind:rest)-y)*0.38)
            reserve = min(reserve,19.2-y-lip-1.65*narrow.seamWeight)
        }
    }
}
expect(reserve >= 8,"narrow side clock reserve")
print("Side clock clearance",reserve)
expect(near(full.light,0.92) && near(full.envelope,0),"no idle reflection")
