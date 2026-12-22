import SwiftUI
import DockMagicKit

func luminance(_ hex: Int) -> Double {
    func channel(_ shift: Int) -> Double {
        let x = Double((hex >> shift) & 255) / 255
        return x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055, 2.4)
    }
    return 0.2126*channel(16) + 0.7152*channel(8) + 0.0722*channel(0)
}
for bg in [Ink.cream, Ink.hover, Ink.down] {
    for fg in [Ink.primary, Ink.secondary] {
        let ratio = (luminance(bg)+0.05)/(luminance(fg)+0.05)
        print("Text contrast", ratio)
        expect(ratio > 4.5, "Small labels on all three chip shades")
    }
}
expect(Pulse.idle(0,count: 0) == nil,"No tiles")
expect(Pulse.idle(-1,count: 1) == nil, "No negative cycles")
for k in 0...30 {
    let t = 4.8 * Double(k)
    expect(Pulse.idle(t,count: 6)?.index == k % 6, "Round robin including exact boundary")
    expect(Pulse.idle(t+2,count: 6) == nil, "Rest between signals")
    expect(Pulse.idle(t+4.79,count: 6) == nil,"No early start")
}
for ambient in [false,true] {
    for distance: CGFloat in [12, 100, 145, 500, 2400] {
        let duration = Pulse.duration(distance,ambient:ambient)
        expect(duration <= (ambient ? 1.8 : 0.8), "Motion duration cap")
        expect(Pulse.phase(0,distance:distance,ambient:ambient) == nil,"Stationary clock draws no pulse")
        expect(Pulse.phase(duration,distance:distance,ambient:ambient) == nil,"Stop at destination")
        var previous: CGFloat = 0
        for frame in 1..<20 {
            let phase = Pulse.phase(duration*Double(frame)/20,distance:distance,ambient:ambient) ?? 0
            expect(phase > previous && phase < 1, "Forward motion without overshoot")
            previous = phase
        }
    }
}
func close(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a-b) < 0.0001 }
for edge in [SkinContext(size: .zero, edge: .bottom, tiles: [], hoveredIndex: nil, pressedIndex: nil).edge, .left, .right] {
    let side = edge != .bottom
    for count in [0,1,2,6,18] {
        for height: CGFloat in [26,48,56,90] {
            var x: CGFloat = side ? 18 : 8
            var frames: [CGRect] = []
            let margin: CGFloat = side ? 2 : 4
            for i in 0..<count {
                let width: CGFloat = [24,40,56,100,212][i%5]
                let rect = CGRect(x:x,y:margin,width:width,height:height-2*margin)
                frames.append(side ? CGRect(x:margin,y:x,width:rect.height,height:width) : rect)
                x += width + (side ? 4 : 6)
            }
            let size = side ? CGSize(width:height,height:x+32) : CGSize(width:x+32,height:height)
            let board = Circuit(SkinContext(size:size,edge:edge,tiles:frames,hoveredIndex:count-1,pressedIndex:nil))
            expect(board.target == (count == 0 ? nil : count-1), "Target index")
            expect(board.mirror == (edge == .left) && board.vertical == side, "Desktop side")
            for i in frames.indices {
                let r = board.chip(i)
                let frame = frames[i]
                expect(close(r.midX,side ? frame.midY : frame.midX), "Centered on widget")
                expect(close(r.midY,height/2), "Centered across board")
                expect(board.tiles[i].contains(r), "Package within tile")
                for ambient in [false,true] {
                    let path = board.route(i,ambient:ambient)
                    let start = path.point(at: -1)
                    let end = path.point(at: path.length+1)
                    expect(ambient || start.x == board.origin, "Hover from end")
                    expect(start.y == board.rail && path.length > 0, "On copper")
                    let turn = path.point(at:path.fork-path.start+path.bend*sqrt(2))
                    expect(close(turn.x-path.fork,turn.y-path.rail), "45 degree bend")
                    let pin = ambient ? board.banks(r).last! : board.banks(r)[0]
                    expect(close(end.x,pin) && close(end.y,r.minY), "Arrives at pin")
                    expect(start.x > 0 && start.x < end.x && end.x < board.length, "On board")
                }
            }
        }
    }
}
