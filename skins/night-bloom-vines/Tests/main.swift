import SwiftUI
func make(_ side:Bool,_ n:Int=6,_ b:Double=77,_ right:Bool=false) -> Garden {
 let u = b/77
 func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double)-> CGRect{
   CGRect(x:x*u,y:y*u,width:w*u,height:h*u)
 }
 var tiles = [CGRect]()
 var a = side ? 24.0 : 12
 for i in 0..<n {
   let width = side ? [98.0,69,53,107,82,69][i%6] : [196.0,273,63,274,353,71][i%6]
   tiles.append(side ? rect(3,a,71,width) : rect(a,6,width,65))
   a += width + (side ? 6 : 10)
 }
 let size = side ? CGSize(width:b,height:(a+43)*u) : CGSize(width:(a+86)*u,height:b)
 let buttons = side ? [rect(30,4,16,16),rect(14,a+10,22,22),rect(41,a+10,22,22)] : [rect(a+32,6,30,30),rect(a+32,41,30,30)]
 let line = side ? rect(15,a,46,1) : rect(a+4,15,1,46)
 return Garden(size:size,side:side,right:right,tiles:tiles,buttons:buttons,divider:line)
}

for edge in 0...2 {
    for breadth in [38.0,48,58,65,77,88,106] {
        for count in [1,2,6,18] {
            let g = make(edge != 0, count, breadth, edge == 2)
            let description = "edge \(edge) width \(breadth), \(count) tiles"
            expect(g.flights.count == 2,"both moths, " + description)
            expect(g.flowers.compactMap { $0.tile } == Array(0..<count),"one flower per tile, " + description)
            expect(g.moonRadius > 3 && g.room(g.moon) >= g.moonRadius,"whole moon, " + description)
            expect(g.flowers.allSatisfy { g.room($0.center) >= $0.radius },"whole blooms, " + description)
            for moth in g.flights {
                let path = (0..<88).map { moth.position(Double($0)*0.25) }
                expect(path.allSatisfy { p in
                    g.room(p) >= moth.radius - 0.001 &&
                    g.flowers.allSatisfy { hypot($0.center.x-p.x,$0.center.y-p.y) >= $0.radius+moth.radius }
                }, "flight clears controls, flowers and text, " + description)
            }
        }
    }
}
let garden = make(false)
for flower in garden.flowers {
    let range = (0..<240).map { flower.openness(Double($0)/8,focus:0) }
    expect(range.min()! <= 0.33 && range.max()! > 0.999,"full bloom cycle")
    expect(zip(range,range.dropFirst()).allSatisfy { abs($0-$1) < 0.024 },"slow petals")
    expect((0..<30).allSatisfy { flower.openness(Double($0),focus:1) == 1 },"hover holds open")
}
for (moth,period) in zip(garden.flights,[17.0,22.0]) {
    let start = moth.position(0)
    let finish = moth.position(period)
    expect(hypot(finish.x-start.x,finish.y-start.y) < 0.001,"closed orbit")
    expect(moth.position(period/2).x != start.x && moth.position(period/4).y != start.y,"moth travels on both axes")
}
expect(MoonflowerGarden.ease(-1) == 0 && MoonflowerGarden.ease(0.45) == 0.5 && MoonflowerGarden.ease(0.91) == 1,"hover easing")
func luminance(_ color: Color) -> Double {
    let c = color.resolve(in: EnvironmentValues())
    return Double(c.linearRed)*0.2126 + Double(c.linearGreen)*0.7152 + Double(c.linearBlue)*0.0722
}
for hex in [0x092437,0x061527,0x033a39,0x031c2a,0x031526,0x032326,0x177573,0x15445d,0x0f5c60] {
    let contrast = (luminance(.white)+0.05)/(luminance(ink(hex))+0.05)
    expect(contrast > 4.5,"white against \(hex)")
}

