import SwiftUI

func layout(_ side: Bool, _ sizes: [CGFloat], _ h: CGFloat) -> Setting {
    let gap: CGFloat = side ? 6:10
    var x: CGFloat = side ? 24:12
    let inset: CGFloat = side ? 3:6
    var tiles = [CGRect]()
    for width in sizes {
        tiles.append(CGRect(x:x,y:inset,width:width,height:h-2*inset))
        x += width+gap
    }
    let separator = CGRect(x:x,y:15,width:1,height:h-30)
    let pin = side ? CGRect(x:4,y:h/2-8,width:16,height:16) : nil
    let d: CGFloat = side ? 22:30
    let start = x+(side ? 11:28)
    let controls = [CGRect(x:start,y:h/2-2.5-d,width:d,height:d),
                    CGRect(x:start,y:h/2+2.5,width:d,height:d)]
    return Setting(size:CGSize(width:start+d+(side ? 9:19),height:h),side:side,
                   tiles:tiles,divider:separator,pin:pin,controls:controls)
}

func check(_ setting: Setting) {
    let pieces = setting.courses.flatMap { $0.pieces }
    let all = pieces + setting.seats.flatMap { $0.border.pieces } + setting.fixed
    let bounds = CGRect(x:0,y:0,width:setting.length,height:setting.breadth).insetBy(dx:-0.01,dy:-0.01)
    expect(all.allSatisfy { bounds.contains($0.box) }, "Within the bar")
    expect(setting.seats.allSatisfy { seat in
        all.allSatisfy { !seat.control.insetBy(dx:0.01,dy:0.01).intersects($0.box) }
    }, "Plain controls")
    expect(all.enumerated().allSatisfy { i,p in
        !all.dropFirst(i+1).contains { p.box.insetBy(dx:0.01,dy:0.01).intersects($0.box) }
    }, "No overlapping ornaments")
    for (i,tile) in setting.tiles.enumerated() {
        let parts = setting.courses.filter { $0.owners.contains(i) }.flatMap { $0.pieces }
        expectEqual(parts.filter { $0.corner }.count,4,"Four corners")
        // A stepped slab has two clear spans. Check the full length between
        // the corners and the wider middle between the two long borders.
        let endClear = tile.insetBy(dx:setting.side ? 4.1:0.1,dy:setting.breadth*0.23-tile.minY)
        let middle = tile.insetBy(dx:setting.breadth*0.23,dy:(setting.side ? 8.2:8.7)*setting.breadth/77)
        expect(pieces.allSatisfy { !$0.box.intersects(endClear) }, "Clear ends")
        expect(pieces.allSatisfy { !$0.box.intersects(middle) }, "Clear middle")
        expect(parts.allSatisfy { $0.angle(0)==0 && $0.angle(1)==90 }, "Quarter turn and return")
        expect(parts.allSatisfy { $0.angle(0.39)==($0.corner ? 90:0) }, "Corners first")
        expect(parts.contains { $0.angle(0.68)>10 && $0.angle(0.68)<80 }, "Edges turning in preview")
    }
}
for side in [true,false] {
    check(layout(side,[],77))
    check(layout(side,[45],77))
    check(layout(side,[45,90,135,180,225],77))
    check(layout(side,side ? [98,69,53,107,82,69]:[196,273,65,274,353,71],77))
    check(layout(side,Array(repeating: CGFloat(72),count:20),85))
}
func luminance(_ channels:[Double]) -> Double {
    zip(channels,[0.2126,0.7152,0.0722]).reduce(0.0) { $0 + pow(($1.0+0.055)/1.055,2.4)*$1.1 }
}
let chalk = luminance([0.989,0.962,0.89].map { $0*(1-24.0/255) })
for color in [[0.085,0.165,0.215],[0.145,0.255,0.31]] {
    let contrast = (chalk+0.05)/(luminance(color)+0.05)
    print("Contrast at darkest grain",contrast)
    expect(contrast>4.5,"Text contrast")
}

let sample = layout(false,[45,225],77)
for press in [0.0,0.5,1.0] {
    for piece in sample.courses.flatMap({ $0.pieces }) {
        let fits = (0...100).allSatisfy { frame in
            let transform = piece.turn(Double(frame)/100,press:press)
            let a = transform.degrees * .pi/180
            return transform.scale * (abs(cos(a))+abs(sin(a))) <= 1.00001
        }
        expect(fits,"Rotating square stays in its joint")
        expect(abs(piece.turn(1,press:press).degrees - (90+press*20)) < 0.001,"Pressed angle")
    }
}
