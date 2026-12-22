import DockMagicKit
import SwiftUI

struct EggTimerPopup: View {
    let c: PopupContext
    @ObservedObject var clock = EggClock.shared
    @State private var angle: Double?
    var k: Kitchen { c.isPreview ? .preview(c.previewExample) : clock.state }
    func dial(_ left: Int) -> some View {
        ZStack {
            Circle().stroke(ink.opacity(0.1),lineWidth:4)
            Circle().trim(from:0,to:CGFloat(left)/3600)
                .stroke(coral,style:StrokeStyle(lineWidth:4,lineCap:.round)).rotationEffect(.degrees(-90))
            ForEach(0..<60,id:\.self) { i in
                Capsule().fill(ink.opacity(i%5 == 0 ? 0.7:0.26))
                    .frame(width:i%5 == 0 ? 2:1,height:i%5 == 0 ? 9:5)
                    .offset(y:-103).rotationEffect(.degrees(Double(i*6)))
            }
            Circle().fill(coral).frame(width:12,height:12).overlay(Circle().stroke(.white,lineWidth:2))
                .offset(y:-114).rotationEffect(.degrees(Double(left)/10))
            Group {
                if clock.ringing && !c.isPreview {
                    DMAnimation(c,fps:20) { t in Enamel(k:k,left:left,large:true).rotationEffect(.degrees(6*sin(t*18))) }
                } else { Enamel(k:k,left:left,large:true) }
            }.frame(width:152,height:182.4).shadow(color:ink.opacity(0.24),radius:6,y:6)
        }.frame(width:228,height:228)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance:1).onChanged { value in
            let x = value.location.x-114, y = value.location.y-114
            guard hypot(x,y)>25, k.editable else { angle = nil; return }
            let a = atan2(x,-y)
            let previous = angle ?? atan2(value.startLocation.x-114,114-value.startLocation.y)
            let original = k.selected.seconds
            let next = Recipe.wind(original,delta:a-previous)
            if next != original { clock.state.adjust(next) }
            angle = next == 5 || next == 3600 ? a : previous + Double(next-original) * .pi/1800
        }.onEnded { _ in angle = nil })
    }
    func step(_ sign:Int) -> some View {
        Button { clock.state.adjust(k.selected.seconds+sign*5) } label: {
            Image(systemName:sign>0 ? "plus":"minus").font(.system(size:16,weight:.bold))
                .frame(width:36,height:36).background(ink.opacity(0.075),in:Circle())
        }.accessibilityLabel(sign>0 ? "Add five seconds":"Subtract five seconds").disabled(!k.editable)
    }
    func preset(_ i:Int) -> some View {
        let r = Recipe.defaults[i]
        let active = k.selected == r
        return Button { clock.state.selected = r } label: {
            VStack(spacing:3) {
                ZStack {
                    if i<3 {
                        Ellipse().fill(.white).frame(width:21,height:26)
                            .overlay(Ellipse().stroke(ink.opacity(0.24)))
                        Circle().fill([Color.orange,Color(red:1,green:0.68,blue:0.08),Color.yellow][i])
                            .frame(width:14,height:14).offset(y:2)
                    } else {
                        Image(systemName:i==3 ? "cup.and.saucer.fill":"fork.knife")
                            .font(.system(size:21)).foregroundStyle(ink)
                    }
                }.frame(height:28)
                Text(r.name).font(.system(size:12,weight:.bold,design:.rounded))
                Text(Recipe.time(r.seconds)).font(.system(size:12,weight:.semibold,design:.rounded)).opacity(0.75)
            }.frame(maxWidth:.infinity).frame(height:78)
             .background(active ? mint.opacity(0.45):ink.opacity(0.055),in:RoundedRectangle(cornerRadius:14))
             .overlay(RoundedRectangle(cornerRadius:14).stroke(active ? ink:.clear,lineWidth:1.5))
        }.disabled(!k.editable)
    }
    var body: some View {
        VStack(spacing:12) {
            HStack {
                Text("Egg Timer").font(.system(size:21,weight:.heavy,design:.rounded))
                Spacer()
                Text(k.done ? "Time’s up!" : k.running ? "Cooking" : k.paused != nil ? "Paused":"Drag the dial to wind")
                    .font(.system(size:12,weight:.semibold,design:.rounded))
            }
            HStack {
                step(-1)
                Spacer()
                if k.running && !c.isPreview {
                    TimelineView(.periodic(from:.now,by:1)) { tick in dial(k.remaining(tick.date)) }
                } else { dial(k.remaining(.now)) }
                Spacer()
                step(1)
            }
            HStack {
                Button { clock.state.toggle(.now) } label: {
                    HStack {
                        Image(systemName:k.done ? "checkmark":k.running ? "pause.fill":"play.fill")
                        Text(k.done ? "Dismiss":(k.running ? "Pause ":k.paused != nil ? "Resume ":"Start ")+k.selected.name)
                    }.font(.system(size:16,weight:.bold,design:.rounded))
                     .frame(maxWidth:.infinity).frame(height:42).foregroundStyle(paper).background(ink,in:Capsule())
                }
                Button { clock.state.reset(); clock.state.selected = k.last } label: {
                    Image(systemName:"arrow.counterclockwise").font(.system(size:17,weight:.bold))
                        .frame(width:42,height:42).background(ink.opacity(0.08),in:Circle())
                }.accessibilityLabel("Reset to last timer")
            }
            HStack(spacing:6) { ForEach(0..<5,id:\.self) { preset($0) } }
            HStack {
                TextField("Name this timer",text:Binding(get:{ k.draft },set:{ clock.state.draft = String($0.prefix(28)) }))
                    .textFieldStyle(.plain).onSubmit { clock.state.saveRecipe() }
                Button(k.duplicate ? "Name taken":"Save "+Recipe.time(k.selected.seconds)) { clock.state.saveRecipe() }
                    .font(.system(size:13,weight:.bold,design:.rounded)).disabled(!k.editable || k.duplicate || k.clean.isEmpty)
            }.padding(.horizontal,12).frame(height:36).background(.white,in:RoundedRectangle(cornerRadius:10))
            if clock.alertsOff || clock.storageError {
                Text(clock.storageError ? "Couldn’t save timer settings":"Notifications off · Bell still enabled").font(.caption)
            }
            ScrollView {
                VStack(spacing:4) {
                    ForEach(k.custom,id:\.name) { r in
                        HStack {
                            Button { clock.state.selected = r } label: {
                                HStack { Text(r.name); Spacer(); Text(Recipe.time(r.seconds)).monospacedDigit() }.contentShape(Rectangle())
                            }.disabled(!k.editable)
                            Button { clock.state.custom.removeAll { $0 == r } } label: {
                                Image(systemName:"trash").frame(width:28,height:26)
                            }.accessibilityLabel("Delete "+r.name)
                        }.padding(.horizontal,8).background(ink.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                    }
                    if k.custom.isEmpty && !clock.alertsOff && !clock.storageError {
                        Text("Wind from 0:05 to 60:00, then name it to save a preset.").font(.system(size:12)).opacity(0.76).padding(.top,5)
                    }
                }
            }
        }.padding(18).frame(width:c.size.width,height:c.size.height)
         .foregroundStyle(ink).background(paper).environment(\.colorScheme,.light)
         .buttonStyle(.plain).lineLimit(1).disabled(!clock.loaded && !c.isPreview)
         .task { if !c.isPreview { await clock.load() } }
    }
}
