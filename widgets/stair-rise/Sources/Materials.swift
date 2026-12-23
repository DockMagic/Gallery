import SwiftUI

extension Color {
    static let ink = Color(red: 0.075, green: 0.185, blue: 0.245)
    static let rust = Color(red: 0.58, green: 0.20, blue: 0.085)
    static let pine = Color(red: 0.04, green: 0.32, blue: 0.24)
    static let chalk = Color(red: 1, green: 0.945, blue: 0.775)
    static let ochre = Color(red: 0.79, green: 0.425, blue: 0.17)
}

struct Kraft: View {
    var grid = false
    var body: some View {
        LinearGradient(colors: [Color(red: 0.96, green: 0.82, blue: 0.62),
                                Color(red: 0.90, green: 0.73, blue: 0.51),
                                Color(red: 0.86, green: 0.66, blue: 0.43)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Canvas { c, size in
                    if grid {
                        let pitch: CGFloat = size.height > 100 ? 15 : 7
                        for i in 0...Int(max(size.width,size.height)/pitch) {
                            let d = CGFloat(i)*pitch
                            let ink = Color.ink.opacity(i.isMultiple(of: 5) ? 0.16 : 0.085)
                            c.line([(d,0),(d,size.height)], ink, 0.65)
                            c.line([(0,d),(size.width,d)], ink, 0.65)
                        }
                    }
                    var seed: UInt64 = 71
                    func unit() -> CGFloat {
                        seed = seed &* 6364136223846793005 &+ 1
                        return CGFloat(seed >> 32) / CGFloat(UInt32.max)
                    }
                    for k in 0..<4 {
                        var fibres = Path()
                        for _ in 0..<Int(size.width * size.height / 38) {
                            let x = unit() * size.width, y = unit() * size.height
                            fibres.move(to: CGPoint(x:x,y:y))
                            fibres.addLine(to: CGPoint(x:x+unit()*(k == 1 ? 3.6 : 1.1), y:y+unit()-0.5))
                        }
                        c.stroke(fibres, with:.color(k < 2 ? .rust.opacity(k == 0 ? 0.19 : 0.09) : .chalk.opacity(0.33)), lineWidth: 0.7)
                    }
                }.clipped()
            }
    }
}

typealias XY = (CGFloat,CGFloat)
extension GraphicsContext {
    func outline(_ points: [XY], close: Bool = false) -> Path {
        var path = Path()
        if let start = points.first {
            path.move(to: CGPoint(x:start.0,y:start.1))
            for p in points.dropFirst() { path.addLine(to:CGPoint(x:p.0,y:p.1)) }
            if close { path.closeSubpath() }
        }
        return path
    }
    func line(_ points: [XY], _ ink: Color = .ink, _ width: CGFloat = 1, dash: [CGFloat] = []) {
        stroke(outline(points), with:.color(ink), style: StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round,dash:dash))
    }
    func piece(_ points: [XY], _ tint: Color, edge: CGFloat = 0) {
        let p = outline(points,close:true)
        fill(p,with:.color(tint))
        if edge > 0 { stroke(p,with:.color(.ink),style:StrokeStyle(lineWidth:edge,lineJoin:.round)) }
    }
    func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ ink: Color) {
        fill(Path(ellipseIn: CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.color(ink))
    }
    func note(_ label: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat = 12, ink: Color = .ink) {
        draw(Text(label).font(.system(size:size,weight:.bold,design:.monospaced)).foregroundColor(ink),at:CGPoint(x:x,y:y))
    }
    // Profile in a 40 x 100 drafting stencil, facing up the flight.
    func carpenter(_ x: CGFloat, _ floor: CGFloat, _ height: CGFloat) {
        var d = self
        d.translateBy(x:x-height*0.2,y:floor-height)
        d.scaleBy(x:height/100,y:height/100)
        d.piece([(14,45),(26,46),(25,60),(16,76),(8,94),(11,97),(11,100),(1,100),(0,97),(4,90),(9,71),(12,62)],.ink)
        d.piece([(18,48),(26,46),(32,70),(30,92),(38,97),(38,100),(25,100),(23,94),(24,74),(15,59)],.ink)
        d.line([(16,60),(20,70),(23,76)],.chalk.opacity(0.7),0.9)
        d.piece([(17,11),(16,18),(12,22),(10,31),(12,44),(11,52),(27,53),(26,43),(29,30),(24,22),(23,18),(27,18),(28,14),(30,13),(27,8),(23,4),(17,5)],.ink)
        d.dot(21,8,6.5,.ink)
        d.piece([(13,9),(15,3),(19,0),(24,0),(28,3),(29,6),(34,7),(34,8)],.rust,edge:0.7)
        d.line([(16,6),(24,5)],.chalk,1)
        d.piece([(12,24),(16,20),(18,26),(26,30),(26,48),(11,46),(12,36)],.rust)
        d.line([(13,40),(25,41)],.chalk,1)
        d.piece([(17,24),(22,24),(24,29),(20,39),(28,49),(26,53),(22,51),(13,40)],.ink)
        d.line([(17,25),(13,40),(21,49)],.chalk,0.9)
        d.piece([(8,43),(15,44),(15,51),(9,52)],.ochre,edge:1)
        d.line([(1,99),(10,99)],.rust,1.5)
        d.line([(26,99),(37,99)],.rust,1.5)
    }
    func pencil(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ angle: Double) {
        var g = self
        g.translateBy(x:x,y:y)
        g.rotate(by:.degrees(angle))
        g.scaleBy(x:width/100,y:width/100)
        g.piece([(0,2),(14,-3),(100,-3),(100,8),(14,8)],.ink.opacity(0.25))
        g.piece([(0,0),(14,-6),(99,-6),(99,6),(14,6)],.chalk,edge:1.2)
        g.piece([(14,-6),(98,-6),(98,6),(14,6),(16,2),(13,0),(16,-3)],.rust)
        g.line([(18,-3),(97,-3)],.ochre,3)
        g.line([(17,4),(98,4)],.ink.opacity(0.6),2)
        g.piece([(0,0),(5,-2),(5,2)],.ink)
        g.line([(91,-5),(91,5)],.chalk,2)
        g.line([(95,-5),(95,5)],.ink,4)
    }
}
