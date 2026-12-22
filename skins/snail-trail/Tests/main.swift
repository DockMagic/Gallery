import Foundation

for width: CGFloat in [12, 20, 34, 60, 160, 1300, 2300] {
    let track = Crawl(start: 3, end: width+3, height: 18)
    var previous = track.position(0).0
    var reversed = false
    var safe = true
    for tick in 1...32000 {
        let (x,d) = track.position(Double(tick)/10)
        safe = safe && x-12.25*track.scale >= 3 && x+12.25*track.scale <= width+3
        safe = safe && abs(x-previous) <= 0.156
        reversed = reversed || d < 0
        previous = x
    }
    expect(safe && reversed,"Crawl bounds, speed and direction")
}
expect(Crawl.roll(-1)==0 && Crawl.roll(1.65)==1 && Crawl.roll(80)==1,"Roll endpoints")
expect(abs(Crawl.roll(0.825)-0.5)<0.001,"Halfway")
func luminance(_ n:Int) -> Double {
    let channels: [Int] = [n >> 16, (n >> 8) & 255, n & 255]
    let rgb: [Double] = channels.map { channel in
        let v = Double(channel)/255.0
        return v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*rgb[0]+0.7152*rgb[1]+0.0722*rgb[2]
}
for paper in [0xbbe862,0x72e6dc,0x49cabb,0xaedc54] {
    for ink in [0x092f1d,0x184628] {
        expect((luminance(paper)+0.05)/(luminance(ink)+0.05)>4.5,"Contrast")
    }
}
