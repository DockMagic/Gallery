import DockMagicKit
import SwiftUI

struct FoldPunch: DockWidget {
    let id="fold-punch", name="Fold Punch", symbol="snowflake"
    var handlesGlyphTier:Bool{true}
    var tileChrome:TileChrome{.fullBleed}
    var tileWidth:TileWidth{.wide}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Unfolded","Three folds","Step"]}
    var popupSizing:PopupSizing {
        let s=CGSize(width:634,height:554)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View {Face(c:c)}
    func popup(_ c:PopupContext)->some View {Desk(c:c)}
}

extension Record {
    static func sample(_ done:Bool, late:Bool=false)->Record {
        var r=Record(total:late ? 28 : 24,wins:18,roundWins:3,seed:2,days:Set((1...9).map{String($0)}),started:true)
        r.marks=r.puzzle.answer
        r.marks.remove(r.marks.min() ?? 0);r.toggle(0)
        if done {r.total += 1;r.checked=true}
        return r
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var model=Studio.shared
    var body:some View {
        let r=c.isPreview ? (c.previewState == .empty ? Record() : Record.sample(c.previewExample=="Unfolded" || c.previewExample=="Step",late:c.previewExample != nil)) : model.book
        let failed=c.isPreview ? c.previewState == .failed : model.error
        let waiting=c.isPreview ? c.previewState == .loading : !model.ready
        let value=failed ? "Retry" : waiting ? "Wait" : r.accuracy
        let side=c.edge != .bottom
        let full=c.tier == .full
        let glyph=c.tier == .glyph
        let stack=side && !glyph && (full || (c.size.width<60 && value=="100%"))
        let w=c.size.width,h=c.size.height
        let size=glyph ? min(w,h)*0.96 : stack ? h*0.49 : side ? min(h*0.83,w-(value=="100%" ? 40 : 32)) : min(w*(value=="100%" ? 0.33 : 0.39),h*0.86)
        let layout=stack ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:2))
        ZStack {
            plum
            Fibers()
            layout {
                Group {
                    if model.busy && !c.isPreview {
                        Sheet(puzzle:r.puzzle,color:ink(papers[r.index]),depth:model.depth,cut:model.cut)
                    } else {Flake(days:r.days.count)}
                }.frame(width:size,height:size)
                if !glyph {
                    VStack(spacing:0){
                        if full {Text(r.total==0 || failed || waiting ? "Fold Punch" : "Accuracy").font(.system(size:10,weight:.semibold,design:.rounded))}
                        Text(value).font(.system(size:failed || waiting ? 11 : full ? (side ? 17 : (value=="100%" ? 18 : min(32,h*0.38))) : 13,weight:.bold,design:.rounded))
                    }.foregroundStyle(cream).fixedSize()
                }
            }
        }.frame(width:w,height:h)
        .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.11 : 0)
        .clipShape(RoundedRectangle(cornerRadius:10))
        .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(c.isPopupOpen ? mint : .clear,lineWidth:2))
        .tileValue(r.total==0 ? "Fold Punch, "+value : "Accuracy "+value)
        .task{if !c.isPreview {await model.load()}}
    }
}

struct PaperButton:ButtonStyle {
    var primary=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:14,weight:.bold,design:.rounded))
            .padding(.horizontal,16).frame(height:36).foregroundStyle(plum)
            .background {
                RoundedRectangle(cornerRadius:6).fill(primary ? mint : cream)
                    .shadow(color:.black.opacity(0.32),radius:1,y:configuration.isPressed ? 0 : 3)
            }
            .offset(y:configuration.isPressed ? 2 : 0)
    }
}
struct Desk:View {
    let c:PopupContext
    @ObservedObject var m=Studio.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var r:Record {c.isPreview ? (c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? Record() : .sample(c.previewExample=="Unfolded" || c.previewExample=="Step",late:c.previewExample != nil)) : m.book}
    var p:Puzzle {r.puzzle}
    var failed:Bool {c.isPreview ? c.previewState == .failed : m.error}
    var waiting:Bool {c.isPreview ? c.previewState == .loading : !m.ready}
    var busy:Bool {!c.isPreview && m.busy}
    var button:String { !r.started ? "Start round" : !r.checked ? "Unfold" : r.index==9 ? "New round" : "Next sheet" }
    var body:some View {
        VStack(spacing:14){
            HStack(spacing:10){
                Flake(days:r.days.count).frame(width:40,height:40)
                VStack(alignment:.leading,spacing:1){
                    Text("Fold Punch").font(.system(size:23,weight:.bold,design:.serif))
                    Text("\(r.days.count) \(r.days.count==1 ? "day" : "days") played").foregroundStyle(mint)
                }
                Spacer()
                VStack(alignment:.trailing){
                    Text(r.total==0 ? "No scores yet" : "\(r.accuracy) accuracy").font(.headline)
                    Text(r.total==0 ? "10 sheets per round" : "\(r.wins) of \(r.total) sheets correct").lineLimit(2)
                }
            }
            if !r.started {
                Spacer()
                ZStack {
                    ForEach(0..<3){i in
                        Rectangle().fill(ink(papers[i])).frame(width:168,height:168).shadow(radius:5,y:4).rotationEffect(.degrees(Double(i-1)*16))
                    }
                    Flake(days:r.days.count).frame(width:154,height:154).rotationEffect(.degrees(-12))
                }
                Spacer()
                Text(failed ? "Couldn’t open your progress" : waiting ? "Opening your paper stack" : "Where will the holes appear?").font(.title2.bold())
                Text(failed ? "Saved sheets have been left untouched." : waiting ? "Reading your scores on this Mac." : "Watch the folds, then mark every hole. Match all holes to score a sheet.")
                if !waiting || failed {
                    Button(failed ? "Retry" : button){
                        if failed {Task{await m.load()}} else {advance()}
                    }.buttonStyle(PaperButton(primary:true))
                }
            } else {
                HStack(spacing:42){
                    VStack(spacing:24){
                        Text(r.checked ? (busy ? "Opening…" : "Actual holes") : busy ? "Watch the folds" : shownDepth<CGFloat(p.folds.count) ? "Fold by fold" : "Punched sheet")
                        ZStack {
                            Rectangle().strokeBorder(cream.opacity(0.38),style:StrokeStyle(lineWidth:1,dash:[5,5]))
                            Sheet(puzzle:p,color:ink(papers[r.index]),depth:shownDepth,cut:c.isPreview ? 1 : m.cut,explaining:r.checked)
                            if r.checked && !busy && shownDepth==0 {CreaseMap(puzzle:p)}
                        }.frame(width:268,height:268)
                    }
                    VStack(spacing:24){
                        Text(r.checked ? "Your answer" : "Mark the holes")
                        grid
                    }
                }.font(.system(size:15,weight:.bold,design:.rounded))
                history.padding(.top,9)
                HStack{
                    Text("Sheet \(r.index+1) of 10").bold()
                    Spacer()
                    if failed {Button("Unsaved • Retry"){m.save()}.buttonStyle(.plain).foregroundStyle(rose)}
                    else if r.checked && !busy {
                        Text(r.marks==p.answer ? "Perfect match!" : "✓ Correct    ○ Missed    × Extra").foregroundStyle(mint)
                    } else {Text("\(p.folds.count) folds   •   \(r.marks.count) marked")}
                }
                HStack {
                    Text(r.checked && r.index==9 ? "Round complete · \(r.roundWins)/10" : "\(r.roundWins) correct this round").bold()
                    Spacer()
                    Button((reduce || c.previewExample=="Step") && (r.checked ? shownDepth>0 : shownDepth<CGFloat(p.folds.count)) ? "Next step" : "Replay"){m.replay(reduce)}.buttonStyle(PaperButton()).disabled(busy).opacity(busy ? 0.45 : 1)
                    Button(button){advance()}.buttonStyle(PaperButton(primary:true)).disabled(blocked).opacity(blocked ? 0.5 : 1)
                }
            }
        }.font(.system(size:13,weight:.medium,design:.rounded)).foregroundStyle(cream)
        .padding(20).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background {LinearGradient(colors:[ink(0x573751),plum,ink(0x301e36)],startPoint:.topLeading,endPoint:.bottomTrailing);Fibers()}
        .task{if !c.isPreview {await m.load()}}
    }
    var shownDepth:CGFloat {
        if !c.isPreview {return m.depth}
        if c.previewExample=="Step" {return 2}
        return r.checked ? 0 : CGFloat(p.folds.count)
    }
    var history:some View {
        let opening=r.checked
        let lines=opening ? Array(p.folds.reversed()) : p.folds
        let progress=opening ? lines.count-Int(shownDepth) : Int(shownDepth)
        return HStack(spacing:10) {
            Text(opening ? "Unfold order" : "Fold order").bold()
            ForEach(lines.indices,id:\.self){i in
                HStack(spacing:6) {
                    Text(String(i+1)).bold().foregroundStyle(Color.white).frame(width:20,height:20)
                        .background(opening ? trace[i+1] : plum,in:Circle())
                    Text(lines[i].arrow(opening:opening)).font(.system(size:20,weight:.bold))
                }.padding(.horizontal,7).frame(height:28).foregroundStyle(plum)
                    .background(i<progress ? cream : cream.opacity(0.54),in:RoundedRectangle(cornerRadius:6))
            }
            Spacer()
            if opening {
                Circle().fill(plum).frame(width:14,height:14).overlay(Circle().stroke(cream))
                Text("Original punch")
            } else {Text("Follow the arrows in order")}
        }
    }
    var blocked:Bool {busy || (r.started && !r.checked && r.marks.isEmpty)}
    func advance(){
        if r.started && !r.checked {
            if m.book.submit(.now){m.save();m.play(true,reduce)}
        } else {m.book.start(Int.random(in:0...999999));m.save();m.play(false,reduce)}
    }
    var grid:some View {
        let n=p.n, unit=268/CGFloat(n),answer=p.answer,record=r
        return VStack(spacing:0){
            ForEach(0..<n,id:\.self){y in
                HStack(spacing:0){
                    ForEach(0..<n,id:\.self){x in
                        let i=y*n+x, selected=record.marks.contains(i)
                        Button {if !busy && !record.checked {m.book.toggle(i);m.save()}} label:{
                            ZStack{
                                Rectangle().strokeBorder(plum.opacity(0.26),lineWidth:0.5)
                                if record.checked && !busy {
                                    if selected || answer.contains(i){
                                        Image(systemName:selected ? (answer.contains(i) ? "checkmark.circle.fill" : "xmark.circle.fill") : "circle")
                                            .font(.system(size:unit*0.57,weight:.bold))
                                            .foregroundStyle(selected ? (answer.contains(i) ? ink(0x14755e) : ink(0xba3644)) : plum)
                                    }
                                } else if selected {Circle().fill(plum).padding(unit*0.21)}
                            }.frame(width:unit,height:unit).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel("Row \(y+1), column \(x+1), \(selected ? "marked" : "blank")")
                    }
                }
            }
        }.allowsHitTesting(!record.checked && !busy).background(cream).shadow(radius:4,y:4)
    }
}
