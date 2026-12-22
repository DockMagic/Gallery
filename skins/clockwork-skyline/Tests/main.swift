import Foundation

func contrast(_ p: Pigment) -> Double {
    func linear(_ c: Double) -> Double {
        let v = c/255
        return v < 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 1.05/(0.05 + 0.2126*linear(p.r) + 0.7152*linear(p.g) + 0.0722*linear(p.b))
}

let ink = Pigment(0x080e30)
var minimum = 21.0
for m in 0..<1440 {
    let hour = Double(m)/60
    let l = Daylight(hour:hour)
    expect(l.night == (m < 360 || m >= 1080), "Local sunrise/sunset")
    expect(abs(l.phase - Double((m+360)%720)/720) < 0.00001, "Local arc")
    expect(l.elevation >= 0 && l.elevation <= 1, "Within the sky")
    for p in [l.top,l.mist,l.disc,l.horizon] {
        let covered = p.toward(ink,0.555)
        minimum = min(minimum,contrast(covered))
    }
}
print("Minimum contrast of white against plated palette samples",minimum)
expect(minimum > 4.5,"Plated sky contrast")
expect(Daylight(hour:0).top.b == Daylight(hour:24).top.b,"Continuous at midnight")
expect(Daylight(hour:12).elevation == 1,"Sun high at noon")
expect(Daylight(hour:0).elevation == 1,"Moon high at midnight")
let now = Calendar.autoupdatingCurrent.date(from:DateComponents(year:2026,month:6,day:7,hour:9,minute:30))!
expect(abs(Daylight(date:now).phase - 3.5/12) < 0.0001,"Wall clock conversion")

for layer in 0...1 {
    let speed = layer == 0 ? 1.6 : 3.3
    let dx = City.drift(time:0.125,layer:layer,length:100)
    expect(abs(dx - speed/8) < 0.001, "Smooth subpoint motion")
    expect(abs(City.drift(time:100/speed+0.125,layer:layer,length:100)-dx) < 0.001,"Seamless haze loop")
}

var samples = 0
var missing = 0
var flat = 0
for side in [false,true] {
    for u: Double in [32,40,48,56,72,96] {
        for count in [1,2,6,21] {
            let start: Double = side ? 18 : 6
            let tiles = (0..<count).map { i -> CGRect in
                let along = start + Double(i)*u*0.88
                return side ? CGRect(x:2,y:along,width:u-4,height:u*0.88-3)
                            : CGRect(x:along,y:4,width:u*0.88-3,height:u-8)
            }
            let stop = start + u*0.88*Double(count) + 5
            let divider = side ? CGRect(x:6,y:stop,width:u-12,height:1)
                               : CGRect(x:stop,y:6,width:1,height:u-12)
            let size = side ? CGSize(width:u,height:stop+33) : CGSize(width:stop+50,height:u)
            let bar = CGRect(origin:.zero,size:size).insetBy(dx:-0.01,dy:-0.01)
            for hr in [0.0,4.75,6,9,12,14.25,17.99,18,21.3] {
                let city = City(size:size,side:side,tiles:tiles,stop:divider,light:Daylight(hour:hr))
                samples += 1
                expect(bar.contains(city.orb) && !city.orb.intersects(divider),"Whole disc, clear of divider")
                expect(city.layers.count == 3,"All three depths")
                for towers in city.layers {
                    for t in towers {
                        expect(bar.contains(t.frame) && t.frame.height > 0,"Towers fit")
                        expect(!t.frame.intersects(city.orb),"No cropped disc")
                    }
                    expect(abs(towers.last!.frame.maxX - size.width) < 0.01,"Art goes to end")
                    expect(abs(towers.last!.frame.maxY - size.height) < 0.01,"Art reaches bottom")
                }
                for i in tiles.indices {
                    var last = -1.0
                    for t in city.layers[2] where t.district == i {
                        expect(!t.frame.intersects(divider),"Lighting stops before control area")
                        var prev = -1.0
                        var priorY = Double.infinity
                        for (r,delay) in t.panes(unit:u) {
                            expect(t.frame.contains(r) && r.minY >= t.frame.minY+t.cap,"Whole pane below roof")
                            expect(min(r.width,r.height) >= 2.4,"Readable windows")
                            if r.minY < priorY { expect(delay > prev,"Bottom to top") }
                            expect(delay + 0.19 <= 1,"All on by end")
                            prev = delay
                            priorY = r.minY
                            last = max(last,delay)
                        }
                    }
                    if last < 0 { missing += 1 }
                    if last < 0.7 {
                        if flat < 15 { print("One row",side,u,count,i,hr, city.layers[2].filter{$0.district == i}.map{$0.frame.height - $0.cap - 1.4}) }
                        flat += 1
                    }
                }
            }
        }
    }
}
print("Scenes",samples,"Missing or single row",missing,flat)
expect(missing == 0,"Every tile lights up")
expect(flat == 0,"Every tile gets a sequence")
