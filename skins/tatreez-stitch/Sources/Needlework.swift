import SwiftUI

struct Cross {
    let center: CGPoint
    let span, tilt, order: Double
    let green: Bool

    // The length of a stroke is sqrt(2) times its horizontal reach.
    func end(_ diagonal: Int, _ fraction: Double, tension: Double = 0) -> CGPoint {
        let d = (fraction - 0.5) * span * (1 - tension * 0.18)
        let a = diagonal == 0 ? d : -d
        return CGPoint(x: center.x + d * cos(tilt) - a * sin(tilt),
                       y: center.y + a * cos(tilt) + d * sin(tilt))
    }
}

struct Sampler {
    let width, height: Double
    let side: Bool
    var stitches = [Cross]()
    var duration: Double { 1.6 + min(0.8, max(0, (width + height - 130) / 360)) }

    init(_ size: CGSize, side: Bool) {
        width = size.width
        height = size.height
        self.side = side
        if min(width,height) >= 14 { plan() }
    }

    // Work from the centre in both directions. Small stitches in a motif
    // are ordered by column, then by row, on the same route as the big Xs.
    mutating func put(_ x: Double, _ y: Double, _ length: Double, _ olive: Bool, _ position: Double) {
        let n = Double(stitches.count)
        let fine = length < 2.8
        let wiggle = fine ? 0.024 : (length < 3.9 ? 0.028 : 0.088)
        let shift = fine ? 0.03 : (length < 3.9 ? 0.055 : 0.14)
        let p = CGPoint(x: x + shift * sin(1.7*n), y: y + shift * cos(2.3*n))
        stitches.append(Cross(center: p, span: length * (1 + wiggle * sin(4.9*n)),
                              tilt: wiggle * sin(3.5*n), order: position, green: olive))
    }

    mutating func emblem(_ x: Double, _ y: Double, _ size: Double, tree: Bool, lower: Bool) {
        let grid = tree ? [
            "...X...", "...X...", "..XXX..", "...X...", "..XXX..", ".XXXXX.", "...X..."
        ] : [
            "...X...", ".X.X.X.", "..XXX..", "XXX.XXX", "..XXX..", ".X.X.X.", "...X..."
        ]
        let step = size / 7
        for (row, line) in grid.enumerated() {
            for (col, bit) in line.enumerated() where bit == "X" {
                let point = !tree && abs(col-3) == 2 && abs(row-3) == 2
                let spacing = point ? step * 1.14 : step
                let px = x + Double(col - 3) * spacing
                let py = y + Double(row - 3) * spacing
                let reach = abs(px - width/2)
                let distance = lower ? width + height - reach : reach
                put(px,py,step * (point ? 1.26 : 0.94),tree,distance + Double(row) * 0.07)
            }
        }
    }

    mutating func plan() {
        let w = width, h = height
        let short = min(w,h)
        let wide = !side && w > h * 1.27
        let compact = side ? h < w * 0.90 : !wide
        let small = max(0,min(1,(62-short)/17))
        let size = side ? min(15.4, w * 0.213, h * (compact ? 0.212 : 0.189))
                        : min(13.2,short * (wide ? 0.174 : 0.195))
        let adjust = compact ? (side ? 1.52 * small : 0.52 + 2.1 * small) : 0
        let inset = size * 0.5 + (wide ? 2.25 : -0.48) - adjust
        let dy = size * 0.5 - (side ? 0.88 + adjust*0.64 : 2.74 + 0.85*small)
        let span = w - 2 * inset
        let sections = compact ? 1 : max(1,Int((span / max(29,size * 2.76)).rounded()))
        let step = span / Double(sections)
        for lower in [false,true] {
            let y = lower ? h-dy : dy
            for i in 0...sections {
                let x = inset + step * Double(i)
                emblem(x, y, size * (0.979 + 0.021 * cos(Double(i) * 2.4)),
                       tree: (i % 2 == 1) != lower, lower: lower)
                if i == sections { continue }
                let room = step - size
                let pitch = min(8.6,max(7.65,short * 0.123))
                let count = max(0,Int((room / pitch).rounded(.down)))
                for k in 0..<count {
                    let px = x + size * 0.5 + room * (Double(k) + 0.5) / Double(count)
                    let reach = abs(px - w/2)
                    var len = min(5.5, pitch * 0.62,short*0.092)
                    var py = lower ? h - dy : dy
                    if compact {
                        let radius = min(0.365 * w,0.37 * h) + 8
                        if !side { len = min(3.52,3.12 + reach * 0.04) - 1.29*small }
                        let half = len < 2.8 ? len*0.53 + 0.87 : (len < 3.9 ? len*0.53 + 1.15 : len*0.6 + 1.35)
                        let dx = max(0,reach - half)
                        let safe = h/2 - half - sqrt(max(0,radius*radius - dx*dx))
                        if safe < (side ? 0.95 : half-5.86) { continue }
                        py = lower ? h - min(dy,safe) : min(dy,safe)
                    }
                    put(px,py,len,k % 4 == 3,lower ? w + h - reach : reach)
                }
            }
        }
        let available = h - 2 * dy - size
        let count = max(0,Int(available / (wide ? 9.1 : 8.6)))
        for k in 0..<count {
            let y = h/2 - available/2 + available * (Double(k)+0.5)/Double(count)
            let length = side ? min(5.54, max(2.5, w*0.078)) : (wide ? 3.12 : 3.0 - small * 0.47)
            var x = side ? max(0.45,min(2.24,w*0.125-6.35)) : -1.92
            if compact && !side { x -= small*0.82 }
            if compact && side && w < 50 { x = -0.66 }
            for px in [x,w-x] {
                if compact {
                    let radius = min(0.365 * w,0.37 * h) + 8
                    let half = (side && length >= 2.8) ? length * 0.6 + 1.29 : length * 0.53 + (length < 2.8 ? 0.73 : 1.15)
                    if hypot(abs(px-w/2)-half,max(0,abs(y-h/2)-half)) < radius { continue }
                }
                put(px,y,length,k % 3 == 1,w/2 + y)
            }
        }
        stitches.sort { $0.order < $1.order }
    }

    // Overlap neighbours, but always finish the under-thread before the return.
    func progress(_ index: Int, _ phase: Double) -> Double {
        let rank = Double(index) / Double(max(1, stitches.count-1))
        return min(2,max(0,(phase * (duration+0.2) - rank * duration)*10))
    }
}

struct ThreadLayer: View, Animatable {
    let pattern: Sampler
    let active: Bool
    var phase: Double
    var tension: Double
    var animatableData: AnimatablePair<Double,Double> {
        get { .init(phase,tension) }
        set { phase = newValue.first; tension = newValue.second }
    }
    var body: some View {
        Canvas { ctx,_ in
            ctx.translateBy(x: 7, y: 7)
            // Batch the two passes of the needle separately.
            for pass in 0...1 {
                var paths = [Path](repeating:Path(),count:4)
                var small = paths
                for (i,s) in pattern.stitches.enumerated() {
                    let progress = active ? pattern.progress(i,phase) : 0
                    let amount = min(1,max(0,progress - Double(pass)))
                    let tiny = s.span < 2.8
                    func line(_ from: Double,_ to: Double,_ dye: Int) {
                        let p = s.end(pass,from,tension:tension)
                        let q = s.end(pass,to,tension:tension)
                        if tiny {
                            small[dye].move(to:p)
                            small[dye].addLine(to:q)
                        } else {
                            paths[dye].move(to:p)
                            paths[dye].addLine(to:q)
                        }
                    }
                    if amount < 1 { line(amount,1,active ? 2 : (s.green ? 1 : 0)) }
                    if amount > 0 { line(0,amount,3) }
                }
                for dye in [2,1,0,3] {
                    for fine in [false,true] {
                        let p = fine ? small[dye] : paths[dye]
                        if p.isEmpty { continue }
                        let base = [0xa40e30,0x596018,0xdb817b,0xc70020][dye]
                        let depth = [0x550c16,0x282c08,0x9b443a,0x6e0011][dye]
                        let gleam = [0xff6065,0xd5d365,0xffc7bb,0xff4543][dye]
                        let fineWidth = min(0.96, min(pattern.width,pattern.height)*0.016)
                        let weight = [1.0,1.0,0.76,1.37][dye] * (fine ? fineWidth : 1.58) * (1 + tension * 0.15)
                        func stroke(_ color:Int,_ opacity: Double,_ width:Double,_ offset:Double) {
                            var layer = ctx
                            layer.translateBy(x:0,y:offset)
                            layer.stroke(p,with:.color(flax(color).opacity(opacity)),
                                         style:StrokeStyle(lineWidth:width,lineCap:.round))
                        }
                        stroke(depth,0.85,weight+0.31,fine ? 0.23 : 0.42)
                        stroke(base,1,weight,0)
                        if tension > 0 { stroke(depth,tension,weight,0) }
                        if !fine { stroke(gleam,0.68,weight*0.28,-weight*0.22) }
                    }
                }
            }
        }
        .frame(width:pattern.width+14,height:pattern.height+14)
    }
}
