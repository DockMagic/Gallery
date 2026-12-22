import SwiftUI

typealias P = CGPoint
func point(_ x: Double,_ y: Double) -> P { P(x:x,y:y) }
func polygon(_ points: [P]) -> Path {
    var path = Path()
    path.addLines(points)
    path.closeSubpath()
    return path
}
struct Figure {
    let name: String
    let outline: Path
    let parts: [Path]
    let anchors: [P]
    init(_ name:String,_ x:Double,_ y:Double,_ data:String) {
        self.name = name
        let groups = data.split(separator:"|").map { group in
            group.split(separator:" ").map { pair in
                let n = pair.split(separator:",").map { Double($0)! }
                return point(n[0],n[1])
            }
        }
        let raw = polygon(groups.flatMap{$0}).boundingRect
        let s = 304/max(raw.width,raw.height)
        func fit(_ p:P)->P { point((p.x-raw.midX)*s,(p.y-raw.midY)*s) }
        outline = polygon(groups.flatMap{$0}.map(fit))
        let center = fit(point(x,y))
        let cuts: [[P]] = groups.enumerated().map { i,g in
            let end = fit(g[0])
            let dx = Double(end.x-center.x), dy = Double(end.y-center.y)
            func step(_ t:Double,_ offset:Double)->P {
                point(center.x+t*dx-offset*dy,center.y+t*dy+offset*dx)
            }
            let k = i%2 == 0 ? 0.065 : -0.078
            return [center,step(0.32,k),step(0.55,-k/2),step(0.73,k/3)]
        }
        let pieces = groups.indices.map { i -> Path in
            let j = (i+1)%6
            return polygon(cuts[i] + groups[i].map(fit) + [fit(groups[j][0])] + cuts[j].reversed())
        }
        parts = pieces
        anchors = pieces.map { point($0.boundingRect.midX,$0.boundingRect.midY) }
    }
}
let reef = [
 Figure("Starfish",50,53,"40,38 48,6 51,2 54,9|61,38 94,40 99,43 95,47|69,64 78,94 76,98 71,96|50,78 24,97 21,95 30,64|15,54 1,43 4,40|27,39"),
 Figure("Sea turtle",50,51,"40,23 42,17 40,9 44,2 51,0 58,4 60,11 57,19 60,23|70,29 85,19 95,21 100,28 91,29 84,35 75,48|75,60 70,72 83,83 84,93 76,91 63,82|50,89 44,86 37,82 24,91 16,93 17,83 30,72|25,60 25,48 16,35 9,29 0,28 5,21 15,19|30,29"),
 Figure("Butterflyfish",57,50,"34,35 47,23 56,12 68,10 65,21|74,26 87,35 100,49 96,52|88,61 76,70 66,74|54,77 60,88 43,78 34,68|25,58 2,75 7,51 2,27 25,44|29,39"),
 Figure("Manta ray",50,42,"40,26 37,13 46,21 54,21 63,13 60,26|76,30 100,28 94,38 81,50|65,58 54,70 51,86 49,99|48,71 44,67|35,58 19,50 6,38 0,28|24,30"),
 Figure("Scallop",50,55,"13,58 3,43 2,33 7,26 14,25|19,15 28,12 35,14 40,6 50,4 60,6|65,14 72,12 81,15 86,25 93,26 98,33 97,43|87,58 66,79 72,92 58,89|50,94 42,89 28,92 34,79|22,68"),
 Figure("Whale",56,54,"35,47 51,36 71,32|85,33 96,39 100,50 98,60|92,67 81,71|64,72 49,85 42,84 48,70|31,64 18,51 12,36 2,31 0,19 13,23 17,30 24,22 35,21 30,31 19,36 25,44|30,48"),
 Figure("Jellyfish",50,43,"9,37 15,21 30,8|50,3 70,8 85,21|91,37 94,55 85,60 83,83 77,94 78,76 76,59|65,55 62,62 65,81 60,99 56,82 55,60|45,60 44,82 40,99 35,81 38,62|35,55 24,59 22,76 23,94 17,83 15,60 6,55"),
 Figure("Crab",50,54,"34,38 36,29 42,29 43,36 57,36 58,29 64,29 66,38|75,44 84,34 72,23 72,12 85,22 92,6 99,23 94,35 79,51|78,57 95,51 100,66 91,59 76,64 93,69 94,82 86,74|69,70 81,83 78,94 73,84 60,76 40,76 27,84 22,94 19,83|31,70 14,74 6,82 7,69 24,64 9,59 0,66 5,51|22,57 21,51 6,35 1,23 8,6 15,22 28,12 28,23 16,34 25,44"),
 Figure("Squid",50,49,"31,32 37,15 50,0 63,15|69,32 85,54 67,49|65,61 80,87 68,80 59,68|55,69 60,100 50,81 40,100 45,69|41,68 32,80 20,87 35,61|33,49 15,54"),
 Figure("Pufferfish",54,51,"28,29 29,14 41,21 53,7 60,19|72,17 75,27 88,30 87,40|99,49 92,54 95,63 84,66|81,78 69,77 61,91 51,82|36,86 34,74 21,70 23,60 1,71 5,51 1,31 23,42 18,32|24,31"),
 Figure("Seal",49,57,"31,43 54,38 66,30 72,17 82,14 90,20 100,24 96,31 85,34|80,45 71,61|60,68 64,83 55,80|44,71 34,73|21,70 5,80 8,68 0,55 18,59|24,51"),
 Figure("Octopus",50,53,"25,35 24,23 30,10 42,3 58,3 70,10 76,23|75,35 69,47 83,54 95,49 100,41 98,57 86,64|70,59 87,71 99,69 91,80 77,79|61,68 77,89 89,90 78,98 65,94 52,74 48,74 35,94 22,98 11,90 23,89|39,68 23,79 9,80 1,69 13,71|30,59 14,64 2,57 0,41 5,49 17,54 31,47")
]
