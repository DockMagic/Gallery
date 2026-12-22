import Foundation

expectEqual(Set(Preserve.fruits.map { $0.0 }).count,4)
for (_,bright,_) in Preserve.fruits {
    expect(bright <= 0xffffff && bright > 0,"valid jam highlight")
}
for side in [true,false] {
    for count in [1,6,35] {
        var last = CGFloat.zero
        for i in 0..<count {
            let length = CGFloat([40,90,330][i%3])
            let tile = side ? CGRect(x:3,y:last+4,width:64,height:length) : CGRect(x:last+8,y:5,width:length,height:50)
            let jar = Preserve.frame(tile,side:side)
            expect(jar.contains(tile),"label backing spans tile")
            expect((side ? jar.minY : jar.minX) > last,"no overlap")
            last = side ? jar.maxY : jar.maxX
            let w = jar.width, h = jar.height
            func tilt(_ t: Double) -> Double { Preserve.tilt(t,width:w,height:h) }
            expect(tilt(0)==0 && tilt(1)==0 && tilt(0.16)>0 && tilt(0.5)<0 && tilt(0.84)>0,"settling wobble")
            for step in 0...65 {
                let t = Double(step)/65
                expect(abs(tilt(t))*max(w,h)/2 <= 1.81,"bounded swing")
                expect((0...1).contains(Preserve.glow(t)),"glow range")
            }
        }
    }
}
expect(Preserve.glow(0)==0 && Preserve.glow(0.35)==1 && Preserve.glow(1)==1,"light stays on after wobble")
func luminance(_ rgb:Int) -> Double {
    func channel(_ shift:Int) -> Double {
        let x = Double((rgb >> shift)&255)/255
        return x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for (beam,flare,stain) in Preserve.lit {
    expect(luminance(flare)>luminance(beam),"jam catches light")
    for cream in [0xfff5db,0xffe3ba] {
        expect((luminance(cream)+0.05)/(luminance(stain)+0.05)>4.5,"cream on illuminated label tint")
    }
}
for w:CGFloat in [36,64,250] {
    for h:CGFloat in [40,60,100] {
        let (x,y) = Preserve.margins(w,h)
        expect(w-2*x >= w*0.74 && y <= h*0.16,"label has room for content")
    }
}
