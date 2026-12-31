import SwiftUI

// One feed pitch, with blank columns. The seed belongs to the card, never to a frame.
func variation(_ n: Int) -> CGFloat {
    var x = UInt32(truncatingIfNeeded: n) &+ 0x6a09e667
    x = (x ^ (x >> 16)) &* 0x7feb352d
    x = (x ^ (x >> 15)) &* 0x846ca68b
    return CGFloat(x ^ (x >> 16)) / 4294967296
}

extension CGRect {
    var middle: CGPoint { CGPoint(x: midX, y: midY) }
    init(center p: CGPoint, w: CGFloat, h: CGFloat) {
        self.init(x: p.x - w/2, y: p.y - h/2, width: w, height: h)
    }
}

enum FeedEdge { case top, right, bottom, left }

struct Die {
    let box: CGRect
    let edge: FeedEdge
    let key: Int
    let tilt: CGFloat
    let open: Bool
    let strike: Int?
}

extension FeedEdge {
    var horizontal: Bool { self == .top || self == .bottom }

    func depth(of box: CGRect, in tile: CGRect) -> CGFloat {
        switch self {
        case .top: return box.maxY - tile.minY
        case .bottom: return tile.maxY - box.minY
        case .left: return box.maxX - tile.minX
        case .right: return tile.maxX - box.minX
        }
    }
}

struct Card {
    let tile: CGRect
    let plate: CGRect
    let scale: CGFloat
    let clip: CGFloat
    let side: Bool
    let guardRadius: CGFloat
    let seed: Int
    var dies: [Die] = []
    var cuts = 0

    var duration: Double { min(2.2, 1.4 + Double(max(0, cuts - 4)) * 0.045) }
    var sweep: Double { cuts == 2 ? 0.62 : duration - 0.52 }

    init(tile r: CGRect, side: Bool, index: Int, bar: CGSize) {
        tile = r
        self.side = side
        seed = index * 1871 + (side ? 71 : 9)
        scale = min(1.4,max(0.8,(side ? bar.width : bar.height)/77))
        let compact = side ? r.height < r.width * 0.87 || (r.width < 56 && r.height <= r.width*1.1)
                           : r.width < r.height * 1.28
        let short = min(r.width,r.height)
        let ring = short * (side ? 0.376 : 0.365)
        // Keep the full eight-point buffer on gauge tiles. On miniature
        // squares, use the space left by all four shallow rows.
        let extra = min(8,max(side ? 3.5 : 6,(max(r.width,r.height)-45)*0.4+3.5))
        guardRadius = compact ? ring + extra : 0
        let area = CGRect(origin: .zero,size: bar).insetBy(dx: 1.15,dy: 1.25)
        let dx: CGFloat = side ? 1.25 : (compact ? 3.25 : 1.25)
        let dy: CGFloat = side ? 1.1 : (compact ? 4.35 : 1.55)
        plate = r.insetBy(dx: -dx,dy: -dy).intersection(area)
        clip = min(12,max(10,short * 0.18))
        guard !plate.isEmpty else { return }
        for (index,edge) in [FeedEdge.top,.right,.bottom,.left].enumerated() {
            if !edge.horizontal && !side && !compact { continue }
            addRow(edge, key: seed+index*383, compact: compact)
        }
    }

    private mutating func addRow(_ edge: FeedEdge, key: Int, compact: Bool) {
        let horizontal = edge.horizontal
        let length = horizontal ? plate.width : plate.height
        let nearCut = edge == .left || edge == .top
        let first: CGFloat = nearCut ? clip + (compact ? 2.9 : 3) : (horizontal ? 5.5 : (compact ? 9 : 11.5))
        let last = length - (horizontal ? 5.5 : (compact ? 9 : 11.5))
        guard last >= first else { return }
        let pitch: CGFloat = compact ? 8.4 : (horizontal ? 9.5 : 10.8)
        let count = max(2,Int(((last-first)/pitch).rounded())+1)
        var row: [CGRect] = []
        for i in 0..<count {
            let k = key + i*53
            let jitter = (i == 0 || i == count-1) ? 0 : (variation(k)-0.5)*1.3
            let along = first + CGFloat(i)*(last-first)/CGFloat(count-1) + jitter
            // A fixed-size die keeps even the biggest Dock inside the same ink margin.
            let width = compact ? 3.15+0.19*variation(k+7) : 3.7+0.3*variation(k+7)
            let height = (compact ? 5.1 : 5.34) + 0.40*variation(k+9)
            let shallow = compact && horizontal
            let w = shallow ? height : width
            let h = shallow ? width : height
            let rim: CGFloat = compact ? 1.12 : 1.55
            let border: CGFloat = compact && !side ? 1.05 : 1.3
            let x = horizontal ? plate.minX+along :
                (edge == .left ? plate.minX+rim+w/2 : plate.maxX-rim-w/2)
            let y = horizontal ? (edge == .top ? plate.minY+border+h/2 : plate.maxY-border-h/2)
                               : plate.minY+along
            let rect = CGRect(center: CGPoint(x:x,y:y),w:w,h:h)
            guard plate.contains(rect),edge.depth(of:rect,in:tile) <= (horizontal ? 5.95 : 5.45),
                  rect.minX-plate.minX + rect.minY-plate.minY > clip + 1 else { continue }
            if compact {
                let dx = max(0,abs(x-tile.midX)-w/2)
                let dy = max(0,abs(y-tile.midY)-h/2)
                guard hypot(dx,dy) >= guardRadius + 0.4 else { continue }
                if max(tile.width,tile.height) >= 57 {
                    let outerX = max(0,dx - (horizontal ? 1.45 : 0.66))
                    let outerY = max(0,dy - (horizontal ? 0.78 : 1.3))
                    guard hypot(outerX,outerY) >= guardRadius else { continue }
                }
            }
            row.append(rect)
        }
        if edge == .left || edge == .bottom { row.reverse() }
        let start = dies.count
        for (i,rect) in row.enumerated() {
            let k = key+i*71
            let blankRun = dies.suffix(2).allSatisfy { !$0.open }
            let due = dies.count >= 4 && dies.suffix(4).allSatisfy { $0.strike == nil }
            let reserve = compact ? (row.count > 1 && i % 3 == 1)
                                  : (dies.isEmpty || due || (!blankRun && variation(k+13)<0.34))
            let needsHole = i == row.count-1 && !dies[start...].contains(where: { $0.open })
            let open = needsHole || (!reserve && (compact || blankRun || variation(k+4)>0.32))
            let punch = reserve && !open
            dies.append(Die(box:rect,edge:edge,key:k,tilt:(variation(k-3)-0.5)*3.0,
                            open:open,strike:punch ? cuts : nil))
            if punch { cuts += 1 }
        }
    }

    func age(_ die: Die, progress: Double) -> Double {
        guard let strike = die.strike else { return -1 }
        return progress * duration - sweep * Double(strike) / Double(max(1,cuts-1))
    }
}

extension Die {
    // Local coordinates. Bias the light toward the exposed stock.
    var halo: CGRect {
        let w = box.width, h = box.height
        if min(w,h) < 3.5 {
            switch edge {
            case .top: return CGRect(x:-w/2-1.35,y:-h/2-2.1,width:w+2.7,height:h+2.75)
            case .bottom: return CGRect(x:-w/2-1.35,y:-h/2-0.65,width:w+2.7,height:h+2.75)
            case .left: return CGRect(x:-w/2-2,y:-h/2-1.2,width:w+2.55,height:h+2.4)
            case .right: return CGRect(x:-w/2-0.55,y:-h/2-1.2,width:w+2.55,height:h+2.4)
            }
        }
        switch edge {
        case .top: return CGRect(x:-w/2-2,y:-h/2-2.1,width:w+4,height:h+2.8)
        case .bottom: return CGRect(x:-w/2-2,y:-h/2-0.7,width:w+4,height:h+2.8)
        case .left: return CGRect(x:-w/2-2.1,y:-h/2-1.5,width:w+3.4,height:h+3)
        case .right: return CGRect(x:-w/2-1.3,y:-h/2-1.5,width:w+3.4,height:h+3)
        }
    }
}
