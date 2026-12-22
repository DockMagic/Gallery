import SwiftUI
import DockMagicKit

func crossed(_ start: CGPoint, _ end: CGPoint, pitch: CGFloat) -> [Int] {
    guard pitch > 0 else { return [] }
    let dx = end.x-start.x, dy = end.y-start.y
    let length = dx*dx+dy*dy
    return (0..<81).filter { i in
        let x = (CGFloat(i%9)+0.5)*pitch-start.x
        let y = (CGFloat(i/9)+0.5)*pitch-start.y
        let t = length == 0 ? 0 : max(0,min(1,(x*dx+y*dy)/length))
        return hypot(x-t*dx,y-t*dy) <= pitch*0.46
    }
}

struct WrapPopup: View {
    let c: PopupContext
    @ObservedObject var model = WrapModel.shared
    @State private var previous: CGPoint?
    var body: some View {
        let s = c.isPreview ? Sheet.sample(c.previewState) : model.sheet
        let ready = c.isPreview ? c.previewState != .loading : model.ready
        let side = min(c.size.width-32,c.size.height-92)
        let pitch = side/9
        VStack(spacing:12) {
            HStack(spacing:14) {
                if ready {
                    metric("Today",s.today(Date()))
                    metric("All time",s.total)
                    Spacer(minLength:0)
                    if model.unsaved && !c.isPreview {
                        Button("Retry save") { model.save() }
                    }
                    Button { model.fresh() } label: {
                        Label("Fresh sheet",systemImage:"arrow.clockwise")
                            .font(.system(size:14,weight:.bold,design:.rounded))
                            .padding(.horizontal,16).frame(height:36)
                            .foregroundStyle(.white).background(ink.gradient,in:Capsule())
                    }.buttonStyle(.plain).keyboardShortcut("n",modifiers:.command)
                } else if model.failed && !c.isPreview {
                    Text("Couldn’t load your sheet")
                    Button("Try again") { Task { await model.load() } }
                } else {
                    Label("Loading your sheet",systemImage:"hourglass")
                }
            }.frame(width:side-12,height:48)
            ZStack(alignment:.topLeading) {
                ForEach(0..<81,id:\.self) { i in
                    Blister(index:i,gold:i == s.gold,popped:s.holes.contains(i))
                        .frame(width:pitch,height:pitch)
                        .offset(x:CGFloat(i%9)*pitch,y:CGFloat(i/9)*pitch)
                        .accessibilityElement()
                        .accessibilityLabel(s.holes.contains(i) ? "Popped" : i == s.gold ? "Golden bubble" : "Bubble")
                        .accessibilityAction { model.pop(i) }
                }
            }
            .frame(width:side,height:side,alignment:.topLeading)
            .clipped()
            .id(model.generation)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { event in
                guard ready else { return }
                for i in crossed(previous ?? event.startLocation,event.location,pitch:pitch) {
                    model.pop(i)
                }
                previous = event.location
            }.onEnded { _ in previous = nil })
            .onChange(of:model.generation) { _,_ in previous = nil }
        }
        .foregroundStyle(ink)
        .frame(width:c.size.width,height:c.size.height)
        .background(ice)
        .clipped()
    }
    func metric(_ title:String,_ number:Int) -> some View {
        VStack(alignment:.leading,spacing:0) {
            Text(title).font(.system(size:13,weight:.semibold,design:.rounded))
            Text(number.formatted()).font(.system(size:26,weight:.bold,design:.rounded)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.42)
        }.frame(minWidth:78,alignment:.leading)
    }
}
