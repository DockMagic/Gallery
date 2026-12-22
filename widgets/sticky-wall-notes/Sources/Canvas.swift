import SwiftUI

struct Pull {
    let id: UUID
    var delta: CGSize
    var swing: Double
    init(_ id: UUID, delta: CGSize, velocity: CGFloat) {
        self.id = id
        self.delta = delta
        swing = min(5,max(-5,velocity / 135))
    }
}

struct Placement: Identifiable {
    let note: Memo
    let center: CGPoint
    let angle: Double
    let scale: Double
    var id: UUID { note.id }
    init(_ note: Memo, _ space: BoardSpace, _ pull: Pull?, _ reduce: Bool) {
        self.note = note
        var moved = note
        let active = pull?.id == note.id && !reduce
        if let pull, pull.id == note.id { space.move(&moved,by:pull.delta) }
        center = space.center(moved)
        angle = note.tilt + (active ? pull?.swing ?? 0 : 0)
        scale = active ? 1.045 : 1
    }

    // Anchor on the nearest margin. The string itself is under all the opaque papers.
    func tack(toward other: CGPoint, space: BoardSpace) -> CGPoint {
        let theta = CGFloat(angle) * .pi / 180
        let dx = other.x - center.x, dy = other.y - center.y
        let x = dx*cos(theta)+dy*sin(theta)
        let y = dy*cos(theta)-dx*sin(theta)
        let side = abs(x)*space.height >= abs(y)*space.width
        let px = side ? (space.width/2-5)*(x<0 ? -1:1) : -space.width*0.30
        let py = side ? -space.height*0.23 : (space.height/2-6)*(y<0 ? -1:1)
        return CGPoint(x:center.x+CGFloat(scale)*(px*cos(theta)-py*sin(theta)),y:center.y+CGFloat(scale)*(px*sin(theta)+py*cos(theta)))
    }
}

struct Strings: View {
    let links: [ThreadLink]
    let placements: [Placement]
    let space: BoardSpace
    var body: some View {
        Canvas { context,_ in
            let byID = Dictionary(uniqueKeysWithValues: placements.map { ($0.id,$0) })
            for link in links {
                guard let a = byID[link.a], let b = byID[link.b] else { continue }
                let start = a.tack(toward:b.center,space:space)
                let end = b.tack(toward:a.center,space:space)
                var path = Path()
                path.move(to:start)
                path.addQuadCurve(to:end,control:CGPoint(x:(start.x+end.x)/2,y:(start.y+end.y)/2+12))
                var shadow = context
                shadow.translateBy(x:1,y:3)
                shadow.stroke(path,with:.color(.black.opacity(0.32)),lineWidth:3)
                context.stroke(path,with:.color(Color(rgb:0x900611)),lineWidth:3.7)
                context.stroke(path,with:.color(Color(rgb:0xf52428)),lineWidth:2.6)
                context.stroke(path,with:.color(.white.opacity(0.48)),style:StrokeStyle(lineWidth:1,dash:[1,3]))
            }
        }.allowsHitTesting(false)
    }
}

struct PaperView: View {
    let pose: Placement
    let space: BoardSpace
    let others: [CGPoint]
    let active: Bool
    let editing: Bool
    let linking: Bool
    let lifted: Bool
    @Binding var text: String
    @FocusState var typing: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let note = pose.note
        let width = space.width, height = space.height
        let font = min(19,height*0.125)
        let lines = text.split(separator:"\n",maxSplits:1,omittingEmptySubsequences:false)
        ZStack(alignment:.topLeading) {
            Sheet(paper:note.color)
                .shadow(color:.black.opacity(lifted ? 0.42 : 0.36),radius: lifted ? 10:4,x:2,y:lifted ? 10:5)
                .shadow(color:.black.opacity(lifted ? 0.08:0.26),radius:1.2,y:1)
            if active {
                RoundedRectangle(cornerRadius:3).stroke(linking ? Color.red : Color.cream,lineWidth:2).padding(-3)
            }
            if editing {
                TextEditor(text:$text)
                    .scrollContentBackground(.hidden)
                    .font(.custom("Noteworthy-Bold",size:font-1))
                    .foregroundStyle(Color.ink)
                    .environment(\.colorScheme,.light)
                    .focused($typing)
                    .onAppear { typing = true }
                    .padding(.horizontal,11).padding(.top,24).padding(.bottom,18)
            } else {
                VStack(alignment:.leading,spacing:4) {
                    Text(text.isEmpty ? "Click to write" : String(lines.first ?? ""))
                        .font(.custom("Noteworthy-Bold",size:font))
                        .opacity(text.isEmpty ? 0.55:1)
                        .lineLimit(lines.count>1 ? 2:4)
                        .layoutPriority(1)
                    if lines.count>1 {
                        Text(String(lines[1])).font(.custom("Noteworthy-Light",size:font-1)).lineLimit(4)
                    }
                }
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                .foregroundStyle(Color.ink)
                .padding(.horizontal,16).padding(.top,height*0.16+3).padding(.bottom,17)
                .allowsHitTesting(false)
            }
            if note.pin != nil {
                PushPin(size:19).position(x:width/2,y:9)
            } else {
                Tape().fill(Color(rgb:0xfff5d4).opacity(0.7))
                    .frame(width:width*0.41,height:21)
                    .rotationEffect(.degrees(note.tilt > 0 ? -7:6))
                    .position(x:width/2,y:2)
            }
        }
        .frame(width:width,height:height)
        .contentShape(Rectangle())
        .scaleEffect(pose.scale)
        .rotationEffect(.degrees(pose.angle))
        .overlay {
            ForEach(others.indices,id:\.self) { i in
                let point = pose.tack(toward:others[i],space:space)
                PushPin(size:10).position(x:point.x-pose.center.x+width/2,y:point.y-pose.center.y+height/2)
            }.allowsHitTesting(false)
        }
        .animation(reduce ? nil : .spring(response:0.24,dampingFraction:0.71),value:pose.angle)
        .animation(reduce ? nil : .spring(response:0.24,dampingFraction:0.74),value:lifted)
        .position(pose.center)
    }
}
