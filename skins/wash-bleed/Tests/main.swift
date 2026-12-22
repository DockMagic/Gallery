import SwiftUI

func luminance(_ r:Double,_ g:Double,_ b:Double) -> Double {
    func lin(_ c:Double) -> Double { c < 0.04045 ? c/12.92 : pow((c+0.055)/1.055,2.4) }
    return 0.2126*lin(r)+0.7152*lin(g)+0.0722*lin(b)
}

@MainActor
func contrast(side: Bool, length: Int, thickness: Int, age: Double?, second: Double) -> Double {
    let w = Double(side ? thickness : length)
    let h = Double(side ? length : thickness)
    let bar = CGSize(width:w,height:h)
    let space = Sheet(size:bar, side:side,tiles:[],pin:nil,divider:nil)
    let buttonSpace = 0.7*Double(thickness)
    let divider = space.frame(space.length-buttonSpace,space.breadth/2,2,space.breadth*0.6)
    let pin = side ? space.frame(11,space.breadth/2,15,15) : nil
    let start = side ? 24.0 : 10.0
    let available = space.length-buttonSpace-start-6
    let n = max(1,Int(available/(space.breadth*(side ? 1:2.4))))
    let pitch = available/Double(n)
    var tiles: [CGRect] = []
    for index in 0..<n {
        tiles.append(space.frame(start + (Double(index)+0.5)*pitch,space.breadth/2,pitch-9,space.breadth-(side ? 6:12)))
    }
    let sheet = Sheet(size:bar,side:side,tiles:tiles,pin:pin,divider:divider)
    let preview = ZStack {
        Canvas { g,_ in sheet.drawPaper(&g) }
        Canvas { g,_ in sheet.drift(&g,time:second) }.blendMode(.sourceAtop)
        if let age {
            Canvas { g,_ in
                for tile in tiles { PaintDrop(age:age).draw(&g,tile:tile,sheet:sheet,pressed:true) }
            }.blendMode(.sourceAtop)
        }
    }.compositingGroup().frame(width:w,height:h)
    let img = ImageRenderer(content:preview).cgImage!
    let data = img.dataProvider!.data! as Data
    var worst = 100.0
    var low = 0
    var pixels = 0
    let text = luminance(0.075,0.155,0.23)
    for tile in tiles {
        for y in Int(tile.minY+4)..<Int(tile.maxY-4) {
            for x in Int(tile.minX+4)..<Int(tile.maxX-4) {
                let i = y*img.bytesPerRow+x*4
                let lum = luminance(Double(data[i])/255,Double(data[i+1])/255,Double(data[i+2])/255)
                let ratio = (lum+0.05)/(text+0.05)
                worst = min(worst,ratio)
                if ratio < 4.5 { low += 1 }
                pixels += 1
            }
        }
    }
    let id = "\(Int(w))x\(Int(h)) age \(age ?? -1) time \(second)"
    expect(low == 0, "\(id) \(low)/\(pixels) below threshold, worst ratio \(worst)")
    return worst
}
MainActor.assumeIsolated {
    var minimum = 100.0
    for side in [true,false] {
        for (length,breadth) in [(152,56),(576,77),(1388,77),(600,39),(986,96)] {
            for t: Double? in [nil,0.15,0.35,0.94,1.5,3] {
                for time in [0.0,15.5] {
                    let ratio = contrast(side:side,length:length,thickness:breadth,age:t,second:time)
                    minimum = min(minimum, ratio)
                }
            }
        }
    }
    print("Lowest contrast",minimum)
}

expect(abs(Sheet.bloom(0)) < 0.0001, "starts at rest")
expect(abs(Sheet.bloom(15.5)-1) < 0.0001, "opposite wash at half a cycle")
expect(abs(Sheet.bloom(31)) < 0.0001, "seamless loop")
let bead = PaintDrop(age:0)
let impact = PaintDrop(age:0.15)
let wet = PaintDrop(age:0.55)
let dry = PaintDrop(age:2.25)
expect(bead.fall == 1 && impact.fall == 0, "initial fall")
expect(bead.spread < impact.spread && impact.spread < wet.spread && wet.spread < dry.spread, "wet front growth")
expect(wet.dry == 0 && PaintDrop(age:1.4).dry > 0 && dry.dry == 1, "drying finishes")
expect(PaintDrop(age:50).spread == 1 && PaintDrop(age:50).dry == 1, "stays dry")
for side in [false,true] {
    for length in [97.0,160,456,1400,2500] {
        let size = side ? CGSize(width:66,height:length) : CGSize(width:length,height:66)
        let sheet = Sheet(size:size,side:side,tiles:[],pin:nil,divider:nil)
        expect(sheet.count >= 3,"all three pigments fit")
        let wide = min(300,length-16)
        let tile = sheet.frame(length/2,33,wide,60)
        let start = bead.bounds(tile,sheet:sheet)
        let finish = dry.bounds(tile,sheet:sheet)
        expect(start.width == start.height && start.midY < finish.midY, "upright bead")
        expect(finish.width >= tile.width && finish.height >= tile.height, "covers both tile dimensions")
        expect(CGRect(origin:.zero,size:size).contains(finish),"full drop remains inside the sheet")
        expect(sheet.deckle().boundingRect.width < size.width && sheet.deckle().boundingRect.height < size.height,"transparent margin")
    }
}
