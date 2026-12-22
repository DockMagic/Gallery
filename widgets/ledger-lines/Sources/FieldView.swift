import AppKit
import SwiftUI

// Keep both mouse buttons on the same coordinate system, including drags that leave the grid.
private struct FenceInput: NSViewRepresentable {
    let grid: Pasture
    let draw: ([Int],Bool) -> Void
    let hover: (Int?) -> Void
    let end: () -> Void
    class Surface: NSView {
        var input: FenceInput?
        var last: CGPoint?
        var removing = false
        var tracking: NSTrackingArea?
        override var isFlipped: Bool { true }
        override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let tracking { removeTrackingArea(tracking) }
            let area = NSTrackingArea(rect:.zero,options:[.mouseMoved,.mouseEnteredAndExited,.activeAlways,.inVisibleRect],owner:self,userInfo:nil)
            addTrackingArea(area)
            tracking = area
        }
        func point(_ event:NSEvent) -> CGPoint {
            let p = convert(event.locationInWindow,from:nil)
            let unit = max(1,bounds.width-18)/CGFloat(input?.grid.n ?? 6)
            return CGPoint(x:(p.x-9)/unit,y:(p.y-9)/unit)
        }
        override func mouseMoved(with e:NSEvent) {
            input?.hover(input?.grid.hit(point(e),tap:true))
        }
        override func mouseExited(with e:NSEvent) { input?.hover(nil) }
        func begin(_ e:NSEvent, erase:Bool) {
            let p = point(e)
            last = p
            removing = erase
            input?.hover(nil)
            if let edge = input?.grid.hit(p,tap:true) { input?.draw([edge],erase) }
        }
        func move(_ e:NSEvent) {
            let next = point(e)
            if let last, let input {
                input.draw(input.grid.stroke(from:last,to:next),removing)
            }
            last = next
        }
        func stop(_ e:NSEvent) {
            move(e)
            last = nil
            input?.end()
        }
        override func mouseDown(with e:NSEvent) { begin(e,erase:e.modifierFlags.contains(.control)) }
        override func rightMouseDown(with e:NSEvent) { begin(e,erase:true) }
        override func mouseDragged(with e:NSEvent) { move(e) }
        override func rightMouseDragged(with e:NSEvent) { move(e) }
        override func mouseUp(with e:NSEvent) { stop(e) }
        override func rightMouseUp(with e:NSEvent) { stop(e) }
    }
    func makeNSView(context:Context) -> Surface { let v = Surface(); v.input = self; return v }
    func updateNSView(_ view:Surface,context:Context) { view.input = self }
}

private struct Meadow: View {
    let board: Pasture
    var body: some View {
        ZStack {
            Canvas { g,s in
                let greens = [0x9fbe73,0x94b66a,0xabc77d,0x99bd78,0xa7c478,0x93b66f]
                var rng = FlockRandom(seed:UInt64(912+board.n))
                let unit = s.width/CGFloat(board.n)
                for i in 0..<board.n*board.n {
                    let x = CGFloat(i%board.n)*unit, y = CGFloat(i/board.n)*unit
                    let rect = CGRect(x:x,y:y,width:unit+0.4,height:unit+0.4)
                    g.fill(Path(rect),with:.color(Color(thread:greens[rng.next(greens.count)])))
                    if board.numbers[i] != nil || board.sheep.contains(i) { continue }
                    let c = CGPoint(x:x+unit*CGFloat(36+rng.next(28))/100,y:y+unit*CGFloat(40+rng.next(20))/100)
                    let r = min(11,unit*0.15)
                    g.sprig(CGPoint(x:c.x,y:c.y+r*0.55),r)
                    if rng.next(3) != 0 {
                        let bloom: Color = [Color.cream,.honey,Color(thread:0xfa9271)][rng.next(3)]
                        g.flower(CGPoint(x:c.x-r*0.5,y:c.y-r*0.53),r*0.76,bloom)
                        if rng.next(3) == 1 {
                            g.flower(CGPoint(x:c.x+r*0.87,y:c.y-r*0.14),r*0.5,.cream)
                        }
                    }
                }
            }
            Wool()
        }
    }
}

private extension GraphicsContext {
    func patch(_ c:CGPoint, _ size:CGFloat, _ number:Int, _ happy:Bool) {
        var g = self
        g.translateBy(x:c.x,y:c.y)
        let r = size/2
        let color: Color = happy ? Color(thread:0x1a6151) : .honey
        let edge: Color = happy ? .pine : Color(thread:0x945627)
        g.oval(0,2,size+2,size+2,.pine.opacity(0.23))
        g.oval(0,0,size+2.6,size+2.6,edge)
        g.oval(0,0,size,size,color)
        let ring = Path(ellipseIn:CGRect(x:-r+3,y:-r+3,width:size-6,height:size-6))
        g.thread(ring,happy ? .dew : Color(thread:0xaa612a),1.15,[2.3,2.8])
        g.draw(Text(String(number)).font(.sewn(size*0.59,.heavy)).foregroundColor(happy ? .cream : .cocoa),at:CGPoint(x:0,y:-0.5))
        if happy {
            g.translateBy(x:r*0.77,y:r*0.7)
            g.oval(0,0,15,15,.cream)
            var p = Path()
            p.move(to:CGPoint(x:-3.5,y:0))
            p.addLine(to:CGPoint(x:-1,y:2.5))
            p.addLine(to:CGPoint(x:3.6,y:-2.8))
            g.thread(p,.pine,2.1)
        }
    }

    func fence(_ start:CGPoint,_ end:CGPoint,_ fraction:CGFloat, border:Bool = false) {
        var g = self
        g.translateBy(x:start.x,y:start.y)
        if end.x == start.x { g.rotate(by:.degrees(90)) }
        let length = max(end.x-start.x,end.y-start.y)
        let finish = CGPoint(x:length*fraction,y:0)
        g.line(.zero,finish,Color(thread:0x633c2a),border ? 9 : 7.8)
        g.line(.zero,finish,Color(thread:0xb26538),border ? 6.4 : 5.3)
        let count = max(1,Int((length/8).rounded()))
        let step = length/CGFloat(count)
        for i in 0..<count {
            let x = CGFloat(i)*step
            let t = max(0,min(1,(finish.x-x)/step))
            if t > 0 {
                g.line(CGPoint(x:x+1,y:1.35),CGPoint(x:x+1+(step-2.5)*t,y:1.35-2.7*t),.cream,2.3)
            }
        }
        if fraction < 1 {
            g.oval(finish.x,0,8,8,.honey)
            g.oval(finish.x-1,-1,3,3,.white)
        }
    }
}

enum FlockMotion {
    static let stitchDuration = 0.24
    static let hopDuration = 0.55

    static func stitch(age:TimeInterval) -> CGFloat {
        min(1,max(0.03,age/stitchDuration))
    }
    static func hop(age:TimeInterval) -> CGFloat {
        guard age > 0, age < hopDuration else { return 0 }
        return sin(age/hopDuration * .pi)
    }
}

struct FieldView: View {
    @ObservedObject var game: FlockGame
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovered: Int?
    @State private var stitches = [Int:TimeInterval]()
    @State private var hops = [Int:TimeInterval]()
    @State private var tick: TimeInterval = 0
    @State private var pulse = 0
    private var now: TimeInterval { Date.timeIntervalSinceReferenceDate }

    func animate(_ old: Set<Int>,_ next: Set<Int>) {
        guard !reduceMotion else { return }
        let t = now
        for edge in next.subtracting(old) { stitches[edge] = t }
        let previous = game.board.inspect(old).happy
        for i in game.report.happy.subtracting(previous).intersection(game.board.sheep) { hops[i] = t }
        if !stitches.isEmpty || !hops.isEmpty {
            tick = t
            pulse += 1
        }
    }

    var body: some View {
        let b = game.board
        let report = game.report
        let fences = game.book.current.fences
        let warn = game.book.mistakes
        let frameTime = tick
        let stitchedAt = stitches, hoppedAt = hops, hotEdge = hovered
        ZStack {
            RoundedRectangle(cornerRadius:15).fill(Color(thread:0x0a2d28))
            Meadow(board:b).clipShape(RoundedRectangle(cornerRadius:5)).padding(9)
            Canvas { ctx,s in
                var g = ctx
                g.translateBy(x:9,y:9)
                let width = s.width-18, unit = width/CGFloat(b.n)
                let seam = Color(thread:0x486439)
                for i in 0..<(b.n*b.n) {
                    let x = CGFloat(i%b.n)*unit,y = CGFloat(i/b.n)*unit
                    let center = CGPoint(x:x+unit/2,y:y+unit/2)
                    let happy = report.happy.contains(i)
                    let wrong = warn && report.wrong.contains(i)
                    if wrong || happy {
                        g.fill(Path(CGRect(x:x,y:y,width:unit,height:unit)),with:.color(wrong ? Color(thread:0xff9a9d).opacity(0.72) : Color(thread:0x55bf94).opacity(0.41)))
                    }
                    if let num = b.numbers[i] {
                        g.patch(center,min(51,unit*0.66),num,happy)
                    } else if b.sheep.contains(i) {
                        let age = frameTime-(hoppedAt[i] ?? -1)
                        let jump = happy ? FlockMotion.hop(age:age) : 0
                        let side = min(76,unit*0.79)
                        g.oval(center.x,center.y+side*0.35,side*(0.6-jump*0.17),side*0.13,.pine.opacity(0.19))
                        g.lamb(at:CGPoint(x:center.x,y:center.y-jump*unit*0.124),size:side,flip:i%3 == 1,joy:happy)
                    }
                    if wrong && report.flags.contains(i) {
                        let px = x+unit*0.18, py = y+unit*0.18
                        g.oval(px,py,12,12,Color(thread:0x963e34))
                        g.line(CGPoint(x:px,y:py-3),CGPoint(x:px,y:py),.white,1.7)
                        g.oval(px,py+2.7,1.9,1.9,.white)
                    }
                }
                for k in 1..<b.n {
                    let t = CGFloat(k)*unit
                    for vertical in [true,false] {
                        let a = CGPoint(x:vertical ? t : 0,y:vertical ? 0 : t)
                        let z = CGPoint(x:vertical ? t : width,y:vertical ? width : t)
                        g.line(a,z,seam.opacity(0.72),1.55,[3.5,4])
                    }
                }
                for edge in fences.sorted() {
                    let (a,z) = b.segment(edge)
                    let progress = FlockMotion.stitch(age:frameTime-(stitchedAt[edge] ?? -1))
                    g.fence(CGPoint(x:a.x*unit,y:a.y*unit),CGPoint(x:z.x*unit,y:z.y*unit),progress)
                }
                for d in [CGFloat(0),width] {
                    g.fence(CGPoint(x:d,y:0),CGPoint(x:d,y:width),1,border:true)
                    g.fence(CGPoint(x:0,y:d),CGPoint(x:width,y:d),1,border:true)
                }
                for row in 0...b.n {
                    for col in 0...b.n {
                        let x = CGFloat(col)*unit, y = CGFloat(row)*unit
                        let outer = row == 0 || col == 0 || row == b.n || col == b.n
                        let size: CGFloat = outer ? 9 : 5.5
                        g.oval(x,y,size,size,outer ? .cocoa : seam)
                        g.oval(x,y,size-2.6,size-2.6,outer ? .honey : Color(thread:0xdbe29d))
                    }
                }
                if let edge = hotEdge {
                    let (a,z) = b.segment(edge)
                    g.line(CGPoint(x:a.x*unit,y:a.y*unit),CGPoint(x:z.x*unit,y:z.y*unit),.white.opacity(0.7),4,[5,4])
                }
            }
            FenceInput(grid:b,draw:{ edges,erase in game.sew(edges,erase:erase) },
                       hover:{ hovered = $0 },end:{ game.finish() })
        }
        .aspectRatio(1,contentMode:.fit)
        .onChange(of:fences,animate)
        .onDisappear { game.finish() }
        .task(id:pulse) {
            // Only wake to draw a new stitch or a newly happy sheep. Stop at rest.
            while !Task.isCancelled && (!stitches.isEmpty || !hops.isEmpty) {
                do { try await Task.sleep(for:.milliseconds(40)) } catch { return }
                tick = now
                stitches = stitches.filter { tick-$0.value < FlockMotion.stitchDuration }
                hops = hops.filter { tick-$0.value < FlockMotion.hopDuration }
            }
        }
    }
}
