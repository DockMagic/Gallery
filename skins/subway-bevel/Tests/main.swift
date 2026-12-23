import Foundation
for scale in [24,32,40,50,76,120] {
    for multiple in 1...5 {
        for side in [false,true] {
            let frame = CGRect(x:3,y:4,width:side ? scale : scale*multiple,height:side ? scale*multiple : scale)
            for right in [false,true] {
                let p = Setting.plate(frame,side:side,right:right)
                expect(frame.contains(p),"plate stays inside slot")
                let f = p.inset(min(2.2,p.short*0.065)+min(3.6,p.short*0.095))
                expect(f.short > CGFloat(scale)*0.5,"clear centre")
                let l = max(p.width,p.height)-4, s = p.short-4
                expect(Setting.front(0,l,s)<0,"off left")
                expect(Setting.front(1.45,l,s)>l+s,"clears end")
                for tick in 1...26 {
                    let t = CGFloat(tick)/18
                    expect(Setting.front(t,l,s)>Setting.front(t-1/18,l,s),"one-way wipe")
                }
            }
        }
    }
}
for pitch in 6...11 {
    let h = CGFloat(pitch)
    let a = Setting.brick(0,0,pitch:h)
    let b = Setting.brick(1,0,pitch:h)
    let c = Setting.brick(1,1,pitch:h)
    expect(abs(c.midX-a.midX-h)<0.001,"half bond")
    expect(abs(b.minX-a.maxX-1.12)<0.001 && abs(c.minY-a.maxY-1.12)<0.001,"even grout")
}
