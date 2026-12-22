import SwiftUI
import DockMagicKit

struct StaffLayout {
    var size: CGSize
    var space: CGFloat { min(size.height/7.9, size.width/18) }
    var mid: CGFloat { size.height/2 }
    var center: CGFloat { size.width*0.5 + space }
    func x(_ offset: Double) -> CGFloat {
        4*space + (1+offset)*(size.width - 6*space)/3
    }
}

struct ReleasedNote: View, Animatable {
    var layout: StaffLayout
    var hit: Coach.Release
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { g,_ in
            let a = layout.space
            let x = hit.fraction.map { layout.x(-$0) } ?? layout.center
            let dx = hit.fraction == nil ? -5.8*a : -min(2.7*a,x-4*a)
            g.opacity = 1 - progress*progress
            Engrave.note(g,pitch:hit.pitch,x:x+dx*progress,mid:layout.mid,
                         space:a,color:moss,tile:false,ripple:progress)
        }
    }
}

struct Resonance: View {
    let hit: Coach.Release
    let layout: StaffLayout
    let preview: Bool
    @State private var progress: CGFloat = 0
    var body: some View {
        ReleasedNote(layout:layout,hit:hit,progress:preview ? 0.46 : progress)
            .onAppear {
                if !preview { withAnimation(.easeOut(duration:0.81)) { progress = 1 } }
            }
    }
}

struct Score: View {
    let c: PopupContext
    @ObservedObject var coach: Coach
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let l = coach.lesson
        GeometryReader { frame in
            let layout = StaffLayout(size:frame.size)
            ZStack {
                Canvas { g,s in
                    Engrave.staff(g,size:s,clef:l.note.clef,space:layout.space,tile:false,timed:l.timed)
                }
                if l.timed, let round = l.round, !round.done {
                    if coach.running && !c.isPreview && !reduced {
                        DMAnimation(c,fps:24) { _ in
                            let projected = round.elapsed + max(0,Date().timeIntervalSince(coach.started))
                            scrolling(round,layout,offset:projected/Round.beat-Double(round.slot))
                                .onChange(of:Int(projected)) { _,_ in coach.tick() }
                        }
                    } else if coach.running && !c.isPreview {
                        TimelineView(.periodic(from:.now,by:1)) { t in
                            scrolling(round,layout,offset:0.5)
                                .onChange(of:t.date) { _,date in coach.tick(date) }
                        }
                    } else {
                        scrolling(round,layout,offset:round.fraction)
                    }
                } else {
                    Canvas { g,_ in
                        Engrave.note(g,pitch:l.note,x:l.timed ? layout.x(0) : layout.center,
                                     mid:layout.mid,space:layout.space,color:wine,tile:false)
                    }
                    .id(l.note.id)
                    .transition(.asymmetric(insertion:.offset(x:48).combined(with:.opacity),removal:.identity))
                }
                if let hit = coach.release {
                    Resonance(hit:hit,layout:layout,preview:c.isPreview).id(hit.id)
                }
            }
            .animation(reduced || coach.release == nil ? nil : .easeOut(duration:0.52),value:l.note.id)
        }.clipped()
    }
    func scrolling(_ round: Round,_ layout: StaffLayout,offset: Double) -> some View {
        Canvas { g,_ in
            let f = max(0,min(1,offset))
            for i in 0...2 where round.slot+i < round.queue.count {
                if i == 0 && round.choice == round.queue[round.slot].index { continue }
                g.opacity = i == 0 ? 1 : i == 2 ? 0.62 * min(f * 4,1) : 0.62
                let x = layout.x(Double(i)-f)
                if x < layout.size.width-1.7*layout.space {
                    Engrave.note(g,pitch:round.queue[round.slot+i],x:x,mid:layout.mid,space:layout.space,
                                 color:i == 0 ? wine : ink,tile:false)
                }
            }
        }
    }
}
