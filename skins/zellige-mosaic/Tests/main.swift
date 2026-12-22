import SwiftUI

func corners(_ path: Path) -> Int {
    var count = 0
    path.forEach { element in
        switch element {
        case .move, .line: count += 1
        default: break
        }
    }
    return count
}

// In particular test the change from a single star to a row in both directions.
var cases = 0
for vertical in [false,true] {
    for breadth: CGFloat in [36,50,77,99] {
        for spans: [CGFloat] in [[0.65],[1],[1.48],[1.51],[0.86,1.2,2.5,3.6,1,0.55,2.2,4,1,1,1,1,1]] {
            func rect(_ a: CGFloat, _ b: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                let unit = breadth
                return vertical
                    ? CGRect(x:b*unit,y:a*unit,width:h*unit,height:w*unit)
                    : CGRect(x:a*unit,y:b*unit,width:w*unit,height:h*unit)
            }
            var x: CGFloat = vertical ? 0.32 : 0.12
            var buttons = vertical ? [rect(0.07,0.4,0.2,0.2)] : []
            var tiles = [CGRect]()
            for span in spans {
                tiles.append(rect(x,0.06,span,0.88))
                x += span+0.08
            }
            let separator = rect(x,0.18,0.02,0.64)
            x += 0.12
            for b in [0.09,0.53] { buttons.append(rect(x+0.14,b,0.38,0.38)) }
            let size = rect(0,0,x+0.7,1).size
            let inlay = Inlay(size:size,vertical:vertical,tiles:tiles,buttons:buttons,divider:separator)
            expectEqual(inlay.fields.count,tiles.count)
            expect(inlay.edge >= 3 && inlay.edge <= 6.5,"frame width")
            for field in inlay.fields {
                let bounds = field.frame.insetBy(dx:-0.001,dy:-0.001)
                let smallStars = field.cuts.filter { corners($0.path) == 16 }
                expect(!smallStars.isEmpty,"no background stars")
                if max(bounds.width,bounds.height) > breadth*1.2 {
                    expect(smallStars.count > 1,"large square repeats")
                }
                for cut in field.cuts {
                    expect(bounds.contains(cut.path.boundingRect),"piece outside panel")
                }
                for cut in smallStars {
                    let r = cut.path.boundingRect
                    expect(min(r.width,r.height) >= breadth*0.24,"tiny field star")
                    expect(abs(r.width/r.height-1)<0.1,"stretched field star")
                }
            }
            for cut in inlay.trim {
                let r = cut.path.boundingRect
                expect(!r.intersects(separator),"cut on divider")
                if corners(cut.path) == 16 {
                    expect(!buttons.contains { $0.intersects(r) },"end star on button")
                }
            }
            for (i,tile) in tiles.enumerated() {
                let frame = Enamel.plateFrame(tile,vertical:vertical)
                expect(frame.contains(tile.insetBy(dx:8,dy:8)),"text area exposed")
                let inset = vertical ? frame.minX : frame.minY
                expect(inset-inlay.edge > 0,"no glazed edge")
                let stars = inlay.cells.filter { $0.tile == i }
                expect(!stars.isEmpty,"missing star")
                for cell in stars {
                    let box = cell.star.boundingRect
                    expect(cell.frame.contains(box),"star bounds")
                    expect(min(box.width,box.height) > min(tile.height,tile.width)*0.53,"star too small")
                    expect(abs(box.width/box.height-1)<0.05,"distorted star")
                    expectEqual(cell.cuts.map(\.order).filter { $0 > 0 }.sorted(),Array(1...8))
                }
            }
            for cell in inlay.cells {
                for f in buttons + [separator] {
                    expect(!cell.star.boundingRect.intersects(f),"star touches control")
                }
            }
            let end = inlay.fields.map(\.frame) + inlay.trim.map { $0.path.boundingRect }
            let last = end.map { vertical ? $0.maxY : $0.maxX }.max() ?? 0
            expect(abs(last+inlay.edge-inlay.length)<0.001,"untiled controls")
            cases += 1
        }
    }
}
print("Geometry cases",cases)

for length: CGFloat in [100,576,1388,2900] {
    let band = min(length*0.25,115)
    let cycle = max(15,(length+band*2.46)/68)
    let start = Sunlight.sweep(time:0,length:length,band:band)
    let middle = Sunlight.sweep(time:cycle/2,length:length,band:band)
    let end = Sunlight.sweep(time:cycle-0.01,length:length,band:band)
    expect(start < 0 && end > length && abs(middle-length/2)<0.01,"sweep coverage")
    expect(abs(Sunlight.sweep(time:cycle,length:length,band:band)-start)<0.001,"loop")
}
var brightest = 0.0
for i in 0...100 {
    for offset in -150...150 {
        let amount = Sunlight.glint(offset:CGFloat(offset),band:100,variation:Double(i)/100)
        expect(amount >= 0 && amount <= 0.19501,"glint outside bounds")
        brightest = max(brightest,amount)
    }
}
expect(brightest > 0.18,"no glint")
for i in 0...8 {
    let age = Double(i)*0.09+0.03
    expect(Sunlight.light(elapsed:age,distance:0,order:i)>0,"unlit piece")
    expect(Sunlight.light(elapsed:age,distance:0,order:i+1)==0,"pieces out of sequence")
    expect(Sunlight.light(elapsed:age,distance:120,order:i)==0,"outward delay")
    expect(Sunlight.light(elapsed:1.4,distance:500,order:i)==1,"settled hover")
}
expect(Sunlight.echo(age:0.71,distance:0,reach:80)>0.5,"no echo")
expect(Sunlight.echo(age:0.71,distance:60,reach:80)==0,"echo too early")
expect(Sunlight.echo(age:1.07,distance:60,reach:80)>0,"echo propagation")
expect(Sunlight.echo(age:1.50,distance:60,reach:80)==0,"echo not settled")
print("Motion checks complete")

func channels(_ color: Color) -> [Double] {
    let c = color.resolve(in: EnvironmentValues())
    return [Double(c.red),Double(c.green),Double(c.blue)]
}
func luminance(_ values: [Double]) -> Double {
    let a = values.map { $0 <= 0.04045 ? $0/12.92 : pow(($0+0.055)/1.055,2.4) }
    return 0.2126*a[0]+0.7152*a[1]+0.0722*a[2]
}
let plate = channels(Enamel.green).map { (1-Enamel.opacity) + $0*Enamel.opacity }
// Shimmer is under the green plate. Pure white bounds every possible glint.
for text in [Enamel.cream,Enamel.label] {
    let backgrounds = [plate,channels(Enamel.gold),channels(Enamel.jade),channels(Enamel.emerald)]
    let ratios = backgrounds.map { (luminance(channels(text))+0.05)/(luminance($0)+0.05) }
    print("Modeled contrast",ratios)
    expect(ratios.allSatisfy { $0 >= 4.5 },"text contrast")
}


// Check the visible band, separate from the glazes hidden by the text backing.
for vertical in [false,true] {
    let size = vertical ? CGSize(width:77,height:360) : CGSize(width:360,height:77)
    let frame = CGRect(origin:.zero,size:size).insetBy(dx:4,dy:4)
    let mosaic = Inlay(size:size,vertical:vertical,tiles:[frame],buttons:[],divider:nil)
    let plate = Enamel.plateFrame(frame,vertical:vertical)
    let y = (mosaic.edge+(vertical ? plate.minX : plate.minY))/2
    var colors = [Glaze:Int]()
    let cuts = mosaic.fields.flatMap { $0.cuts }
    for x in 8...352 {
        let p = vertical ? CGPoint(x:y,y:CGFloat(x)) : CGPoint(x:CGFloat(x),y:y)
        if let cut = cuts.last(where: { $0.path.contains(p) }) {
            colors[cut.glaze,default:0] += 1
        }
    }
    print("Exposed edge samples",colors)
    for color in [Glaze.jade,.honey,.milk,.lapis] {
        expect(colors[color,default:0] > 20,"glaze missing from edge")
    }
}
