import SwiftUI

for length in [40.0, 56, 117, 230] {
    let span = min(length*0.73,72)
    for i in 0..<6 {
        var previous = cloudX(0,i,length,span)
        var movement = 0.0
        for frame in 1...1200 {
            let x = cloudX(Double(frame)/6,i,length,span)
            expect(x >= 0 && x+span <= length,"whole cloud")
            expect(abs(previous-x) < 0.31,"gentle drift")
            movement += abs(previous-x)
            previous = x
        }
        expect(movement > 10,"cloud moves")
    }
}
for side in [true,false] {
    for thickness in [32.0,50,80] {
        for count in [2,6,22] {
            let length = Double(count)*44
            let size = CGSize(width:side ? thickness : length,height:side ? length : thickness)
            func tile(_ i:Int) -> CGRect {
                let x = Double(i)*44
                return side ? CGRect(x:2,y:x,width:thickness-4,height:40) : CGRect(x:x,y:4,width:40,height:thickness-8)
            }
            let tiles = (0..<count).map(tile)
            let frames = sites(size,side:side,tiles:tiles,controls:[],divider:nil)
            expect(frames.isEmpty,"skip unworkably small gaps")
        }
    }
}
for n in [1,2,6,22] {
    for side in [false,true] {
        let length = CGFloat(n*56+80)
        let size = CGSize(width:side ? 56 : length,height:side ? length : 50)
        let tiles = (0..<n).map { i -> CGRect in
            let origin = CGFloat(20+i*56)
            return side ? CGRect(x:3,y:origin,width:50,height:53) : CGRect(x:origin,y:4,width:50,height:42)
        }
        let controls = side ? [CGRect(x:22,y:4,width:12,height:12),CGRect(x:10,y:length-24,width:16,height:16),CGRect(x:30,y:length-24,width:16,height:16)] : [CGRect(x:length-34,y:4,width:18,height:18),CGRect(x:length-34,y:26,width:18,height:18)]
        let divider = side ? CGRect(x:10,y:length-32,width:36,height:1) : CGRect(x:length-51,y:8,width:1,height:34)
        let frames = sites(size,side:side,tiles:tiles,controls:controls,divider:divider)
        expect(!frames.isEmpty,"retain scenery")
        if !side && n > 1 { expect(frames.contains { $0.width < 16 },"columns present") }
        expect(frames.count <= (side ? 2 : n+1),"one end structure per margin")
        for r in frames {
            expect(CGRect(origin:.zero,size:size).insetBy(dx:4,dy:4).contains(r),"whole architecture")
            for obstacle in tiles+controls.map({$0.insetBy(dx:-3,dy:-3)})+[divider.insetBy(dx:-4,dy:-4)] {
                expect(r.intersection(obstacle).isEmpty,"clear of content and controls")
            }
        }
    }
}
func luminance(_ rgb:[Double]) -> Double {
    zip(rgb,[0.2126,0.7152,0.0722]).reduce(0) { $0 + $1.1 * pow(($1.0+0.055)/1.055,2.4) }
}
let bg = zip([0.065,0.035,0.18],[0.82,0.62,1]).map { $0.0*0.68+$0.1*0.32 }
for text in [[1.0,0.9,0.95],[1,0.79,0.9]] {
    let ratio = (luminance(text)+0.05)/(luminance(bg)+0.05)
    print(ratio)
    expect(ratio > 4.5,"contrast above lilac clouds")
}

let spacious = sites(CGSize(width:180,height:50),side:false,
    tiles:[CGRect(x:35,y:4,width:60,height:42)],
    controls:[CGRect(x:146,y:4,width:20,height:42)],
    divider:CGRect(x:105,y:8,width:1,height:34))
expect(spacious.count == 2 && spacious.allSatisfy { $0.width >= 16 },"open arch at both spacious ends")
let narrow = sites(CGSize(width:110,height:50),side:false,
    tiles:[CGRect(x:10,y:4,width:60,height:42)],
    controls:[CGRect(x:88,y:4,width:16,height:42)],
    divider:CGRect(x:74,y:8,width:1,height:34))
expect(narrow.count == 2 && narrow.allSatisfy { $0.width < 16 },"columns in narrow ends")
