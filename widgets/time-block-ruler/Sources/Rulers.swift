import SwiftUI

private struct Pull {
    let original: Block?
    let edit: Edit
    let x: CGFloat
    var current: Block
}

struct Scales: View {
    var blocks: [Block]
    var minute: Int?
    @Binding var selected: UUID?
    var commit: (Block, Bool) -> Void
    var feedback: (Block?) -> Void
    @State private var pull: Pull?

    var body: some View {
        GeometryReader { g in
            let gap: CGFloat = 12
            let h = (g.size.height - gap) / 2
            let unit = g.size.width / 32
            let pending = pull?.current
            let display = blocks.filter { $0.id != pending?.id } + (pending.map { [$0] } ?? [])
            VStack(spacing: gap) {
                ForEach([0,32], id: \.self) { start in
                    lane(start, display, h, unit)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { value in
                let p = value.startLocation
                let initial = p.y < h + gap/2 ? 0 : 32
                let initialY = p.y - (initial == 0 ? 0 : h + gap)
                let hit = CGFloat(initial) + min(31.999, max(0,p.x/unit))
                let row = value.location.y < h + gap/2 ? 0 : 32
                let coord = CGFloat(row) + min(32, max(0,value.location.x/unit))
                if pull == nil {
                    if let b = blocks.first(where: { $0.start <= Int(hit) && $0.end > Int(hit) }) {
                        let nearStart = (hit - CGFloat(b.start))*unit < 8
                        let nearEnd = (CGFloat(b.end) - hit)*unit < 8
                        let narrow = b.length == 1
                        let left = narrow ? initialY < 32 + (h-32)*0.28 : nearStart
                        let right = narrow ? initialY > h - (h-32)*0.28 : nearEnd
                        let edit: Edit = left ? .start : (right ? .end : .move)
                        pull = Pull(original:b,edit:edit,x:hit,current:b)
                    } else {
                        guard let b = Layout.draw(from:hit,to:hit,in:blocks) else { return }
                        pull = Pull(original:nil,edit:.end,x:hit,current:b)
                    }
                }
                guard var drag = pull else { return }
                if let b = drag.original {
                    drag.current = Layout.change(b,drag.edit,by:Int((coord-drag.x).rounded()),in:blocks)
                } else if let updated = Layout.draw(from:drag.x,to:coord,in:blocks) {
                    drag.current.start = updated.start
                    drag.current.end = updated.end
                }
                pull = drag
                selected = drag.current.id
                feedback(drag.current)
            }.onEnded { _ in
                if let drag = pull { commit(drag.current, drag.original == nil) }
                pull = nil
                feedback(nil)
            })
        }
        .padding(.horizontal, 9)
    }

    private func lane(_ start: Int, _ display: [Block], _ height: CGFloat, _ unit: CGFloat) -> some View {
        let track = height - 33
        return ZStack(alignment: .topLeading) {
            Canvas { ctx, s in
                ctx.translateBy(x:9,y:0)
                let w = s.width-18
                let y: CGFloat = 32
                ctx.fill(Path(CGRect(x:0,y:y,width:w,height:track)), with:.color(paper.opacity(0.44)))
                var ticks = Path(), lines = Path(), minor = Path()
                for i in 0...32 {
                    let x = CGFloat(i)*unit
                    ticks.line(x,y,x,y-(i%4 == 0 ? 13 : (i%2 == 0 ? 8 : 5)))
                    if i%4 == 0 {
                        let hour = String(format:"%02d",6+(start+i)/4)
                        ctx.draw(Text(hour).font(lettering(12,.bold)).foregroundColor(graphite),at:CGPoint(x:x,y:9))
                        lines.line(x,y,x,y+track)
                    } else { minor.line(x,y,x,y+track) }
                }
                ticks.line(-4,y,w+4,y)
                ticks.line(-4,y+track,w+4,y+track)
                ticks.line(0,y,0,y+track+3)
                ticks.line(w,y,w,y+track+3)
                ctx.stroke(ticks,with:.color(graphite),lineWidth:1)
                ctx.stroke(lines,with:.color(lead.opacity(0.48)),lineWidth:0.8)
                ctx.stroke(minor,with:.color(lead.opacity(0.30)),style:StrokeStyle(lineWidth:0.6,dash:[2,3]))
            }.padding(.horizontal,-9)
            ForEach(display) { b in
                let l = max(start,b.start)
                let r = min(start+32,b.end)
                if r > l {
                    let w = unit*CGFloat(r-l)-3
                    block(b,w,track-6,b.id == selected,l == b.start,r == b.end)
                        .offset(x:CGFloat(l-start)*unit+1.5,y:35)
                }
            }
            if let m = minute, m >= start*15, m < (start+32)*15 {
                let x = (CGFloat(m)/15-CGFloat(start))*unit
                VStack(spacing: -1) {
                    Needle().fill(vermilion).frame(width:10,height:8)
                    VStack(spacing:0) {
                        Rectangle().fill(vermilion).frame(height:6)
                        Rectangle().fill(vermilion.opacity(0.4))
                        Rectangle().fill(vermilion).frame(height:track*0.33)
                    }.frame(width:1.6,height:track+6)
                }.offset(x:x-5,y:23)
            }
        }.frame(height:height)
    }

    private func block(_ b: Block,_ w: CGFloat,_ h: CGFloat,_ active: Bool,_ first: Bool,_ last: Bool) -> some View {
        ZStack(alignment: .bottom) {
            b.kind.wash
            Hatch(kind:b.kind).frame(height:w < 32 || (active && w < 43) ? h : h*0.31)
            if w >= 32 && (!active || w >= 43) {
                VStack(spacing:2) {
                    let space = w - (active ? 17 : 7)
                    let font = NSFont.systemFont(ofSize:11,weight:.semibold)
                    Text(fittedName(b.title,font:font,width:space))
                        .font(.system(size: 13,weight:.semibold)).minimumScaleFactor(0.8)
                    if w > 76 && h > 56 {
                        Text(Scale.duration(15*b.length)).font(lettering(11)).foregroundStyle(b.kind.ink)
                    }
                }.lineLimit(1).padding(.horizontal,active ? 8 : 3).frame(width:w,height:h*0.69).offset(y:-h*0.31)
            }
        }
        .frame(width:w,height:h).clipped()
        .overlay(Rectangle().strokeBorder(active ? graphite : b.kind.ink,lineWidth:active ? 2 : 1))
        .overlay {
            if active {
                if b.length == 1 {
                    VStack { grip(9,4); Spacer(); grip(9,4) }.padding(.vertical,3)
                } else {
                    HStack(spacing:0) {
                        if first { grip(4,17) }
                        Spacer(minLength:0)
                        if last { grip(4,17) }
                    }.padding(.horizontal,2)
                }
            }
        }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("\(b.title), \(b.range), \(b.kind.rawValue)")
        .accessibilityAction { selected = b.id }
    }

    private func grip(_ w: CGFloat,_ h: CGFloat) -> some View {
        Rectangle().fill(graphite).frame(width:w,height:h).border(paper,width:0.65)
    }
}
