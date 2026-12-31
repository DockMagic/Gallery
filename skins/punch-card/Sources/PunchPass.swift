import SwiftUI

struct PunchPass: View, Animatable {
    let card: Card
    let moving: Bool
    var phase: Double
    var pressure: Double
    var bar: CGSize = .zero
    var animatableData: AnimatablePair<Double, Double> {
        get { .init(phase,pressure) }
        set { phase = newValue.first; pressure = newValue.second }
    }

    var body: some View {
        Canvas { g, size in
            g.translateBy(x: size.width/2-card.plate.midX,y: size.height/2-card.plate.midY)
            draw(&g,size: bar)
        }
    }

    func draw(_ g: inout GraphicsContext, size: CGSize) {
        for die in card.dies {
            let t = card.age(die,progress: phase)
            guard die.open || t > 0 else { continue }
            let hole = die.box
            var stamp = g
            stamp.translateBy(x: hole.midX,y: hole.midY)
            stamp.rotate(by: .degrees(die.tilt))
            let fraction = die.open ? 1 : min(1, t/0.1)
            let kick = t > 0 && t < 0.22 ? sin(.pi*t/0.22) : 0
            let height = hole.height * (1-(1-fraction)*(1-fraction))
            let depression = min(hole.height * 0.16,0.9)*pressure
            let r = CGRect(x: -hole.width/2, y: -hole.height/2 + depression,
                           width: hole.width, height: max(0.1,height-depression))
            if !die.open {
                let halo = die.halo
                let extent = max(halo.width,halo.height)/2
                stamp.fill(Path(roundedRect: halo,cornerRadius: 2),
                           with: .radialGradient(Gradient(colors: [Color(ink: 0x02ffdd),
                                                                  Color(ink: 0x00edc8,0.82+0.18*kick),
                                                                  Color(ink: 0x1be4ca,0)]),
                                                center: halo.middle,startRadius: 1,endRadius: extent))
                stamp.block(r.insetBy(dx:-0.42,dy:-0.42),0x00a794,fraction)
            }
            stamp.hole(r,light: (die.open ? 0 : fraction)*(1-pressure*0.67),pressure: pressure)
            if moving && kick > 0 {
                let y = die.edge == .bottom ? r.maxY : r.minY-1.95*kick
                let lip: CGRect
                if die.edge == .left || die.edge == .right {
                    let x = die.edge == .left ? r.minX - 1.95*kick : r.maxX
                    lip = CGRect(x: x,y: r.minY,width: 2*kick,height: r.height)
                } else {
                    lip = CGRect(x: r.minX,y: y,width: r.width,height: 2*kick)
                }
                stamp.wash(Path(lip),lip,[0xffffd5,0xd89b54])
            }
        }
        if moving {
            for die in card.dies {
                let t = card.age(die,progress: phase)
                if t > 0 && t < 0.52 { chad(die,t/0.52,&g,size) }
            }
        }
    }

    struct Piece {
        let center: CGPoint
        let angle: Double
        let shape: CGRect
        let shadow: CGSize
        let bounds: CGRect
    }

    func flight(_ die: Die, _ t: Double, _ size: CGSize) -> Piece {
        // Keep the offcut at its original size throughout the throw. The
        // shadow trails the rotating paper by about a point as it lifts.
        let r = die.box
        let tile = card.tile
        let across = die.edge.horizontal
        let sign: CGFloat = (die.edge == .left || die.edge == .top) ? -1 : 1
        let spin = (variation(die.key+5) > 0.5 ? 1.0 : -1.0) * (100 + 60*variation(die.key-5))
        let angle = die.tilt + spin*t*t*(3-2*t)
        let a = abs(cos(angle * .pi/180)), b = abs(sin(angle * .pi/180))
        let lift = sin(.pi*t)
        let shadow = CGSize(width: 0.4+0.25*lift,height: 0.75+0.65*lift)
        let dx = (a*r.width+b*r.height)/2 + 0.42
        let dy = (b*r.width+a*r.height)/2 + 0.42
        let half = across ? dy : dx
        let span = across ? dx : dy
        let normalShadow = across ? shadow.height : shadow.width
        let alongShadow = across ? shadow.width : shadow.height
        let outer = sign < 0 ? half : half+normalShadow
        let inner = sign < 0 ? half+normalShadow : half

        let edgeCenter = across ? tile.midX : tile.midY
        let start = across ? r.midX : r.midY
        let length = (across ? tile.width : tile.height)/2
        let cross = (across ? tile.height : tile.width)/2
        let axis = across ? tile.midY : tile.midX
        let limit = across ? size.height : size.width
        let bound = axis+sign*cross
        let room = sign < 0 ? bound : limit-bound
        let margin = min((card.side ? 4.6 : 6.0),room) - 0.25
        let origin = sign*((across ? r.midY : r.midX)-bound)
        let travel = 15+7*variation(die.key-17)
        let tangent: CGFloat
        if across {
            let direction: CGFloat = start < edgeCenter ? 1 : -1
            tangent = start + direction*travel*t
        } else {
            // Launch up the side first, then fall down the same column.
            let jump: CGFloat = start > edgeCenter ? travel : 5
            let fall: CGFloat = start > edgeCenter ? 9 : travel
            tangent = start - jump*min(1,t/0.4)*(2-min(1,t/0.4)) + fall*pow(max(0,(t-0.4)/0.6),2)
        }
        let rise = min(1,t/0.34)
        let drop = max(0,(t-0.34)/0.66)
        let kick = rise*(2-rise) - (die.edge == .top ? drop*drop : 0)
        var offset = min(margin-outer,max(inner-6.75,origin+(margin-outer-origin)*kick))
        var along = tangent
        if card.guardRadius > 0 {
            // Follow the outside of the ring, including the cast shadow.
            let clearance = card.guardRadius
            // Plan the path for the whole turn, so a changing projected
            // width never switches the chip from one side of the gauge to the other.
            let envelope = hypot(r.width,r.height)+0.84+(across ? 1.4 : 0.65)
            let reach = max(0,cross+margin-envelope)
            if reach < clearance {
                let gap = sqrt(clearance*clearance-reach*reach) + envelope/2
                let room = length-1.5
                let u = abs(start-edgeCenter)
                let direction: CGFloat = start < edgeCenter ? -1 : 1
                let outward = u < (room+gap)*0.5
                let destination = outward ? min(room,u+travel) : max(gap,u-travel)
                // In a short lane a lifted scrap tumbles back down
                // instead of pausing at the end of the available run.
                let progress = abs(destination-u) < 12 ? sin(t * .pi * 0.94) : 1-pow(1-t,3)
                let path = u+(destination-u)*progress
                let now = max(0,cross+margin-outer-inner)
                let required = sqrt(max(0,clearance*clearance-now*now))
                let buffer = span+(direction < 0 ? alongShadow : 0)
                let guardBand = required+buffer*min(1,max(0,1+(clearance-now)/1.5))
                along = edgeCenter+direction*max(path,guardBand)
            }
            let dist = max(0,abs(along-edgeCenter)-span-(along < edgeCenter ? alongShadow : 0))
            let safe = sqrt(max(0,clearance*clearance-dist*dist)) - cross + inner
            offset = min(margin-outer,max(offset,safe))
        }
        let maxAlong = across ? size.width : size.height
        let low = max(0.25, edgeCenter-length-2.5)+span
        let high = min(maxAlong-0.25,edgeCenter+length+2.5)-span-alongShadow
        along = min(high,max(low,along))
        let normal = bound+sign*offset
        let center = across ? CGPoint(x:along,y:normal) : CGPoint(x:normal,y:along)
        let bounds = CGRect(x:center.x-dx,y:center.y-dy,width:dx*2+shadow.width,height:dy*2+shadow.height)
        return Piece(center:center,angle:angle,shape:CGRect(center:.zero,w:r.width,h:r.height),
                     shadow:shadow,bounds:bounds)
    }

    func chad(_ die: Die, _ t: Double, _ g: inout GraphicsContext, _ size: CGSize) {
        let piece = flight(die,t,size)
        let chip = piece.shape
        var shade = g
        shade.translateBy(x: piece.center.x+piece.shadow.width,y: piece.center.y+piece.shadow.height)
        shade.rotate(by: .degrees(piece.angle))
        shade.block(chip,0x3a190e,0.65)
        var layer = g
        layer.translateBy(x: piece.center.x, y: piece.center.y)
        layer.rotate(by: .degrees(piece.angle))
        layer.wash(Path(chip),chip,[0xfff7d4,0xfbd391,0xb56824],diagonal: true)
        layer.stroke(Path(chip),with: .color(Color(ink: 0x80441e)),style: StrokeStyle(lineWidth: 0.8,lineJoin: .round))
        layer.block(CGRect(x:chip.minX+0.3,y:chip.minY+0.3,width:chip.width-0.6,height:0.9),0xfff9dc)
    }
}
