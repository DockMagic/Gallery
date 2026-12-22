import SwiftUI

struct Drop: Identifiable {
    let id: UUID
    var x,y: Double
    var vx = 0.0, vy = 0.0
    static let homes = [(212,65),(82,92),(342,88),(212,191),(101,213),(325,210)]
    static func step(_ drops: inout [Drop], frame: Int) {
        let fade = max(0,1-Double(frame)/90)
        for i in drops.indices {
            var b = drops[i]
            let home = homes[i]
            let t = Double(frame)*0.077 + Double(i)*2.3
            b.vx = b.vx*0.84 + (Double(home.0)+sin(t)*22*fade-b.x)*0.019
            b.vy = b.vy*0.84 + (Double(home.1)+cos(t)*16*fade-b.y)*0.019
            b.x += b.vx
            b.y += b.vy
            drops[i] = b
        }
        for _ in 0..<4 {
            for i in drops.indices {
                for j in drops.indices where j > i {
                    var a = drops[i], b = drops[j]
                    let dx = b.x-a.x, dy = b.y-a.y
                    let distance = hypot(dx,dy)
                    guard distance < 115 else { continue }
                    let nx = distance == 0 ? 1 : dx/distance
                    let ny = distance == 0 ? 0 : dy/distance
                    let push = (115-distance)*0.5
                    let impulse = max(0,((a.vx-b.vx)*nx+(a.vy-b.vy)*ny)*0.72)
                    a.x -= nx*push; a.y -= ny*push
                    b.x += nx*push; b.y += ny*push
                    a.vx -= nx*impulse; a.vy -= ny*impulse
                    b.vx += nx*impulse; b.vy += ny*impulse
                    drops[i] = a; drops[j] = b
                }
                drops[i].x = min(364,max(60,drops[i].x))
                drops[i].y = min(220,max(60,drops[i].y))
            }
        }
    }
}
struct Current: View {
    let entries: [Thought]
    let launched: UUID?
    let preview: Bool
    let pick: (Thought)->Void
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var moving = [Drop]()
    var body: some View {
        let still = entries.enumerated().map { i,entry in
            Drop(id:entry.id,x:Double(Drop.homes[i].0),y:Double(Drop.homes[i].1))
        }
        let ids = entries.map(\.id)
        let initial: [Drop] = {
            var drops = still
            guard !preview && !reduce && !drops.isEmpty else { return drops }
            if ids.first == launched {
                drops[0].y = 220
                drops[0].vy = -4
                if drops.count > 3 {
                    drops[3].x = 148
                    drops[3].y = 137
                    drops[0].x = 257
                }
                Drop.step(&drops,frame:0)
            } else {
                for i in drops.indices { drops[i].vx = i.isMultiple(of:2) ? 1.8 : -1.8 }
            }
            return drops
        }()
        let visible = moving.map(\.id) == ids && !reduce ? moving : initial
        ZStack {
            ForEach(visible) { b in
                if let i = entries.firstIndex(where: { $0.id == b.id }) {
                    Button { pick(entries[i]) } label: {
                        ZStack {
                            Pearl(tint:[blue,.mint,.cyan,.teal,blue,.mint][i])
                            Text(entries[i].text).font(.system(size:13,weight:.semibold,design:.rounded))
                                .multilineTextAlignment(.center).lineLimit(4).frame(width:80,height:66)
                        }.frame(width:112,height:112).contentShape(Circle())
                    }.buttonStyle(.plain).position(x:b.x,y:b.y)
                }
            }
        }.frame(width:424,height:280)
        .task(id:ids) {
            guard !preview && !reduce && !ids.isEmpty else { return }
            var drops = initial
            for frame in 1..<115 {
                guard !Task.isCancelled else { return }
                Drop.step(&drops,frame:frame)
                moving = drops
                do { try await Task.sleep(for:.milliseconds(45)) } catch { return }
            }
            moving = still
        }
    }
}
