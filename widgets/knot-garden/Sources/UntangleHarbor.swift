import DockMagicKit
import SwiftUI

let navy = Color(red:0.035,green:0.16,blue:0.20)
let sea = Color(red:0.035,green:0.45,blue:0.48)
let foam = Color(red:1,green:0.96,blue:0.84)
let sand = Color(red:1,green:0.79,blue:0.47)
let coral = Color(red:1,green:0.29,blue:0.25)
struct UntangleHarbor: DockWidget {
    let id = "untangle-harbor"
    let name = "Untangle Harbor"
    let symbol = "sailboat"
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Solved","Fifteen boats"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:516,height:540)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { KnotTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Port(c:c) }
}
struct Knot: Shape {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    func path(in r:CGRect) -> Path {
        func p(_ x:CGFloat,_ y:CGFloat,_ end:CGFloat,_ h:CGFloat) -> CGPoint {
            CGPoint(x:r.width*(x+(end-x)*amount),y:r.height*(y+(h-y)*amount))
        }
        var path = Path()
        path.move(to:p(0.1,0.77,0.1,0.53))
        path.addCurve(to:p(0.72,0.38,0.38,0.65),control1:p(0.4,0.77,0.19,0.59),control2:p(0.72,0.62,0.29,0.64))
        path.addCurve(to:p(0.28,0.38,0.64,0.55),control1:p(0.72,0.04,0.48,0.66),control2:p(0.28,0.04,0.57,0.61))
        path.addCurve(to:p(0.9,0.77,0.9,0.29),control1:p(0.28,0.62,0.75,0.46),control2:p(0.6,0.77,0.85,0.34))
        return path
    }
}
struct KnotTile: View {
    let c:TileContext
    @ObservedObject var model = Harbor.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let won = c.isPreview ? c.previewExample == "Solved" : model.book.cleared
        let d = min(c.size.width,c.size.height)
        let rope = Knot(amount:won ? 1 : 0)
        ZStack {
            RoundedRectangle(cornerRadius:d*0.24).fill(c.isHovered ? sea : Color(red:0.04,green:0.34,blue:0.38))
            RoundedRectangle(cornerRadius:d*0.24).strokeBorder(c.isPopupOpen ? sand : foam.opacity(0.28),lineWidth:c.isPopupOpen ? 2 : 1)
            ZStack {
                rope.stroke(navy,style:StrokeStyle(lineWidth:d*0.17,lineCap:.round))
                rope.stroke(won ? sand : coral,style:StrokeStyle(lineWidth:d*0.115,lineCap:.round))
                rope.stroke(foam.opacity(0.85),style:StrokeStyle(lineWidth:d*0.038,dash:[d*0.055,d*0.056]))
                rope.trim(from:0.70,to:0.91).stroke(navy,style:StrokeStyle(lineWidth:d*0.17))
                rope.trim(from:0.68,to:0.93).stroke(won ? sand : coral,style:StrokeStyle(lineWidth:d*0.115))
            }.frame(width:d*0.85,height:d*0.86)
            .animation(reduce ? nil : .easeInOut(duration:0.88),value:won)
        }.padding(1).scaleEffect(c.isPressed ? 0.88 : 1)
        .tileValue(won ? "Daily puzzle solved" : "Daily puzzle tangled")
    }
}
struct Port: View {
    let c:PopupContext
    @ObservedObject var model = Harbor.shared
    var log: Logbook {
        if !c.isPreview { return model.book }
        var b = Logbook()
        if c.previewState == .loading || c.previewState == .failed { return b }
        if c.previewExample == "Solved" {
            b.level = 0; b.day = 20261223
            b.game.points = RoundState.ring(b.number); b.game.moves = 7; b.game.best = 7
        } else if c.previewExample == "Fifteen boats" { b.level = 11 }
        else if c.previewState != .empty { b.level = 3; b.game.moves = 2; b.game.best = 6 }
        return b
    }
    func select(_ level:Int) { model.book.level = level; model.save() }
    func stat(_ name:String,_ value:String) -> some View {
        VStack(spacing:1) {
            Text(value).font(.system(size:21,weight:.bold,design:.rounded)).monospacedDigit().foregroundStyle(sand)
            Text(name).font(.system(size:11,weight:.semibold))
        }.frame(minWidth:42)
    }
    var body: some View {
        let b = log, r = b.game, result = r.conflicts(), solved = result.1 == 0
        let failed = c.isPreview ? c.previewState == .failed : model.error
        let ready = c.isPreview ? c.previewState != .loading && !failed : model.ready
        VStack(spacing:12) {
            HStack(spacing:14) {
                VStack(alignment:.leading,spacing:3) {
                    Text("Untangle Harbor").font(.system(size:23,weight:.bold,design:.serif))
                    Text(!ready ? "Your puzzle log" : solved ? "All clear! Every rope is free." : "Drag boats until every rope turns tan.").font(.system(size:13))
                }
                Spacer()
                if ready {
                stat("Crossings","\(result.1)")
                stat("Moves","\(r.moves)")
                stat("Best",r.best.map(String.init) ?? "—")
                }
            }.frame(height:58)
            if ready {
                Basin(round:r,bad:result.0) { i,p in
                    guard model.book.day == b.day, model.book.level == b.level else { return }
                    model.book.game.move(i,to:p); model.save()
                }.id("\(b.day)-\(b.level)").frame(width:484,height:372)
            } else {
                VStack(spacing:12) {
                    Image(systemName:"sailboat.fill").font(.system(size:44)).foregroundStyle(sand)
                    Text(failed ? "Couldn’t open your saved puzzles" : "Opening the harbor")
                    if failed { Button("Try again") { Task { await model.load() } } }
                }.frame(width:484,height:372).background(sea,in:RoundedRectangle(cornerRadius:16))
            }
            HStack(spacing:10) {
                Button { select(0) } label: {
                    Label("Today",systemImage:b.cleared ? "checkmark.circle.fill" : "sun.max.fill")
                        .padding(.horizontal,12).frame(height:34).background(b.level == 0 ? sea : sea.opacity(0.28),in:Capsule())
                }
                Spacer()
                Button { select(max(0,b.level-1)) } label:{ Image(systemName:"chevron.left").frame(width:30,height:34) }.disabled(b.level==0).accessibilityLabel("Previous level")
                Text(b.level == 0 ? "Daily puzzle" : "Level \(b.level) of 11").frame(width:108)
                Button { select(min(11,b.level+1)) } label:{ Image(systemName:"chevron.right").frame(width:30,height:34).foregroundStyle(sand) }.disabled(b.level==11).accessibilityLabel("Next level")
                Spacer()
                if failed {
                    Button("Retry save") { model.save() }
                } else {
                    Button { model.book.reset(); model.save() } label:{
                        Label(solved ? "Replay" : "Reset",systemImage:"arrow.counterclockwise").frame(width:90,height:34)
                    }
                }
            }.buttonStyle(.plain).font(.system(size:14,weight:.semibold)).disabled(!ready).opacity(ready ? 1 : 0).frame(height:54)
        }.foregroundStyle(foam).padding(16).background(navy).onAppear { if !c.isPreview { model.checkDay() } }
    }
}
