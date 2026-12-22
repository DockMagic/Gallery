import Foundation

for side in [false,true] {
    for count in [1,2,6,24] {
        for gap: CGFloat in [4,10,48] {
            let length = 24 + CGFloat(count)*(70+gap) + 72
            func box(_ a:CGFloat,_ b:CGFloat,_ l:CGFloat,_ w:CGFloat) -> CGRect {
                side ? CGRect(x:b,y:a,width:w,height:l) : CGRect(x:a,y:b,width:l,height:w)
            }
            let tiles = (0..<count).map { box(24+CGFloat($0)*(70+gap),3,70,71) }
            let controls = [box(4,30,16,16),box(length-66,15,1,46),
                            box(length-36,6,30,30),box(length-36,41,30,30)]
            let size = box(0,0,length,77).size
            let plants = Plant.layout(size,side,tiles,controls)
            expect(plants.count >= count+1,"end plants and seams")
            for t in tiles.dropLast() {
                let seam = (side ? t.maxY : t.maxX)+gap/2
                expectEqual(plants.filter { (side ? $0.p.y : $0.p.x) == seam }.count,1,"single rosette")
            }
            for (i,p) in plants.enumerated() {
                let r = p.radius
                let along = side ? p.p.y : p.p.x
                let inset = r+6
                expect(r >= 8 && p.p.x >= inset && p.p.y >= inset &&
                       p.p.x <= size.width-inset && p.p.y <= size.height-inset,"whole bloom inside gravel")
                expect(controls.allSatisfy { p.distance($0) >= r+1 },"buttons and divider")
                if i < count-1 {
                    expect(tiles.allSatisfy { p.distance($0) >= r-10 },"seam tips limited to end padding")
                    expect(plants.prefix(i).allSatisfy { hypot(p.p.x-$0.p.x,p.p.y-$0.p.y) >= r+$0.radius+2 },"distinct seams")
                } else {
                    expect(side ? along+r <= 24+77*0.21 : along-r >= length-72-gap,"end pocket")
                    if let main = plants.last, i != plants.count-1 {
                        let d = hypot(p.p.x-main.p.x,p.p.y-main.p.y)
                        expect(d < (r+main.radius)*0.81 && d > (r+main.radius)*0.48,"overlapping offsets")
                    }
                }
            }
        }
    }
}
for t in 0...300 {
    let v = sunlight(Double(t))
    expect(v >= 0.0149 && v <= 0.1051,"subtle light")
    expect(abs(v-sunlight(Double(t+300))) < 0.00001,"five minutes")
}
expect(sunlight(75)-sunlight(225) > 0.089,"light changes")

func luminance(_ rgb:Int) -> Double {
    func channel(_ shift:Int) -> Double {
        let v = Double((rgb >> shift) & 255)/255
        return v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for ink in [0x182e29,0x443632] {
    for surface in [0xe1bb90,0xffdf73,0xfff7e2] {
        expect((luminance(surface)+0.05)/(luminance(ink)+0.05) >= 4.5,"text contrast")
    }
}
