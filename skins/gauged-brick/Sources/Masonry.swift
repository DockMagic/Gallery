import SwiftUI
import DockMagicKit

// A course is measured along the bed joint (u) and across it (v).
// Adjacent plaques share the course between them, including its moving parts.
struct Course {
    let vertical: Bool
    let start, end, low, high: CGFloat
    var direction: CGFloat = -1
    var room: CGFloat = 0
    var pitch: CGFloat = 8
    var seed: Int = 0
    var returnFrom: Int = 0
    var owners: [Int] = []

    var count: Int { max(1, 2 * Int(((end - start) / pitch / 2).rounded(.down)) + 1) }
    var step: CGFloat { (end - start) / CGFloat(count) }
    var ranks: Int { returnFrom == 0 ? count/2 : count-1 }
    var duration: Double { 0.30 + min(1.24, Double(ranks) * 0.108) }

    // Keep animated raster surfaces close to the course, with room for projection.
    var bounds: CGRect {
        let p = point(start, low)
        let q = point(end, high)
        return CGRect(x:p.x,y:p.y,width:q.x-p.x,height:q.y-p.y).insetBy(dx:-6,dy:-6).integral
    }

    func lift(_ i: Int, at phase: CGFloat) -> CGFloat {
        let rank = returnFrom == 0 ? abs(i-count/2) : (returnFrom < 0 ? i : count-1-i)
        let lag = (duration - 0.30) / Double(max(1, ranks))
        // Each pair starts on different beats, with a single centre brick.
        let delay = rank == 0 ? 0 : (Double(rank) - (returnFrom == 0 && i < count/2 ? 0.5 : 0)) * lag
        let f = min(1, max(0, (phase * duration - delay) / 0.30))
        return f * f * (3 - 2 * f)
    }

    func joint(_ n: Int, far: Bool) -> CGFloat {
        if n == 0 { return start }
        if n == count { return end }
        let drift = noise(seed + n * 7) * 0.105
        let slant = noise(seed + n * 37) * 0.042
        let splay = (CGFloat(n) / CGFloat(count) - 0.5) * 0.26
        return start + step * (CGFloat(n) + drift + (far ? slant + splay : -slant - splay))
    }

    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        vertical ? CGPoint(x: v, y: u) : CGPoint(x: u, y: v)
    }
}

func noise(_ key: Int) -> CGFloat {
    let x = sin(Double(key) * 12.9898 + 4.5) * 43758.5453
    return CGFloat(2 * (x - floor(x)) - 1)
}

struct Masonry {
    var runs: [Course] = []
    var stones: [CGRect] = []
    var seams: [CGRect] = []
    var divider: CGRect?
    var blocks: [CGRect] = []
    let scale: CGFloat
    let cap: CGFloat

    init(size: CGSize, tiles: [CGRect], side: Bool, left: Bool, separator: CGRect? = nil) {
        let w = size.width, h = size.height
        let k = min(1.4, max(0.65, (side ? w : h) / 77))
        scale = k
        cap = side ? max(5.2,6*k) : max(6.1,8.45*k)
        if side {
            let x = left ? cap : 0
            let right = left ? w : w-cap
            blocks = [CGRect(x:left ? 0 : right, y:0, width:cap, height:h)]
            if let line = separator {
                let dy = max(3.1,3.85*k)
                var head = dy
                if let tile = tiles.last, tile.height < 0.81*w {
                    let free = line.midY - (tile.midY+0.37*tile.height+8.65)
                    head = min(dy,max(1.1,free-3.2))
                }
                divider = CGRect(x:x,y:line.midY-head,width:right-x,height:head+dy)
            }
            guard let first = tiles.first, let last = tiles.last else { return }
            let bottom = divider?.minY ?? min(h,last.maxY+10*k)
            let short = tiles.map { $0.height < w*0.81 }
            let rail = max(8.6,10.5*k)
            let pitch = max(8.5,9.3*k)
            var previous: CGFloat = 0
            for i in 0...tiles.count {
                let p = i > 0 ? tiles[i-1] : nil
                let q = i < tiles.count ? tiles[i] : nil
                let above = i > 0 && short[i-1]
                let below = i < tiles.count && short[i]
                let mid = ((p?.maxY ?? first.minY-10*k) + (q?.minY ?? last.maxY+10*k))/2
                let depth = (above || below ? 8 : 11)*k
                var lo = max(0,mid-depth/2)
                var hi = min(bottom,mid+depth/2)
                if q == nil { lo = max(0,bottom-depth); hi = bottom }
                // Move a whole row into the spare margin of the taller neighbour.
                if above, let p {
                    lo = p.midY + p.height*0.37 + 8.65
                    if q != nil { hi = min(bottom,lo+depth) }
                }
                if below, let q {
                    hi = q.midY - q.height*0.37 - 8.65
                    if !above { lo = max(0,hi-depth) }
                }
                let owners = [i-1,i].filter { tiles.indices.contains($0) }
                if above && below && hi-lo < 3.8, let p, let q {
                    // Leave the centre plain where even a short brick cannot fit.
                    lo = mid-depth/2
                    hi = mid+depth/2
                    let radius = max(p.height,q.height)*0.37+8.8
                    let dy = max(0,min(lo-p.midY,q.midY-hi))
                    let cut = min(w/2-rail,sqrt(max(0,radius*radius-dy*dy)))
                    for j in 0...1 {
                        let a = j == 0 ? x : w/2+cut
                        let b = j == 0 ? w/2-cut : right
                        runs.append(Course(vertical:false,start:a,end:b,low:lo,high:hi,
                                           pitch:min(pitch,(b-a)/2.1),seed:i*107+j,returnFrom:j == 0 ? 1 : -1,owners:owners))
                    }
                    stones.append(CGRect(x:w/2-cut,y:lo,width:2*cut,height:hi-lo))
                    let gap = min(mid-p.midY-0.37*p.height, q.midY-mid-0.37*q.height)
                    let half = min(0.9,gap-8)
                    if half > 0 {
                        seams.append(CGRect(x:w/2-cut,y:mid-half,width:2*cut,height:2*half))
                    }
                } else if hi > lo {
                    runs.append(Course(vertical:false,start:x,end:right,low:lo,high:hi,
                                       direction:above ? 1 : -1,pitch:pitch,seed:i*107,owners:owners))
                }
                if let p, lo > previous {
                    let jamb = short[i-1] ? min(rail,w/2-0.37*p.height-8.65) : rail
                    let inset = max(cap+2.5,jamb)
                    let edge = short[i-1] ? inset : max(inset,cap+5.5*k)
                    let x0 = left ? edge : inset
                    let x1 = w - (left ? inset : edge)
                    stones.append(CGRect(x:x0,y:previous,width:x1-x0,height:lo-previous))
                    for (j,span) in [(x,x0),(x1,right)].enumerated() {
                        runs.append(Course(vertical:true,start:previous,end:lo,low:span.0,high:span.1,
                                           direction:j == 0 ? -1 : 1,pitch:max(8,9.2*k),seed:i*91+j*27,owners:[i-1]))
                    }
                }
                previous = hi
            }
        } else {
            let top = 8.6*k, bottom = h-cap
            var sillStart: CGFloat = 0
            let compact = tiles.map { $0.width < 1.08*$0.height }
            let plates = tiles.enumerated().map { i,t -> CGRect in
                let radius = min(t.width,t.height)*0.375
                let extra = compact[i] ? max(0,8.75+radius-t.width/2) : 0
                let border = compact[i] ? max(3.2,h/2-radius-8.75) : min(17.25*k,max(10,h/2-19.8))
                return CGRect(x:t.minX-extra,y:border,width:t.width+2*extra,height:h-2*border)
            }
            stones = plates
            for (i,plate) in plates.enumerated() {
                let small = compact[i]
                let a = plate.minX, b = plate.maxX
                let start = i == 0 ? max(0,a-10*k) : plates[i-1].maxX
                let tall = small || (i > 0 && compact[i-1])
                let owners = i == 0 ? [i] : [i-1,i]
                if a > start {
                    runs.append(Course(vertical:true,start:tall ? 0 : top,end:bottom,
                                       low:start,high:a,pitch:max(7.8,9*k),seed:i*83,owners:owners))
                }
                let head: CGFloat = small ? 0 : top
                let sill = small ? h : bottom
                let pitch = small ? max(6.6,7.6*k) : max(7.4,8.5*k)
                runs.append(Course(vertical:false,start:a,end:b,low:head,high:plate.minY,
                                   room:max(0,head-0.8),pitch:pitch,seed:(i+1)*51,owners:[i]))
                runs.append(Course(vertical:false,start:a,end:b,low:plate.maxY,high:sill,
                                   direction:1,pitch:pitch,seed:(i+1)*62,owners:[i]))
                if small {
                    if a > sillStart { blocks.append(CGRect(x:sillStart,y:bottom,width:a-sillStart,height:cap)) }
                    sillStart = b
                }
                if i == tiles.count-1, w > b {
                    runs.append(Course(vertical:true,start:small ? 0 : top,end:bottom,low:b,high:min(w,b+10*k),
                                       pitch:max(7.8,9*k),seed:(i+1)*83,owners:[i]))
                }
            }
            if w > sillStart { blocks.append(CGRect(x:sillStart,y:bottom,width:w-sillStart,height:cap)) }
        }
    }
}
