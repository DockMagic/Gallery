import SwiftUI

struct DrawingGrid: View {
    var body: some View {
        Canvas { g, size in
            for x in stride(from:CGFloat(0),through:size.width,by:14) {
                g.rule(x,0,x,size.height,Ink.blue.opacity(0.11),0.55)
            }
            for y in stride(from:CGFloat(0),through:size.height,by:14) {
                g.rule(0,y,size.width,y,Ink.blue.opacity(0.11),0.55)
            }
        }.background(Ink.light.opacity(0.38))
    }
}

struct WorkpieceMap: View {
    let sheet:Sheet
    let board:BoardRect
    let job:Job
    let highlight:Int?
    let immediate:Bool
    @State private var placed = false

    var body:some View {
        let timing = PlacementTiming(count:sheet.pieces.count)
        Group {
            if immediate {
                SheetFrame(sheet:sheet,board:board,job:job,highlight:highlight,
                           timing:timing,elapsed:timing.duration)
            } else {
                SheetFrame(sheet:sheet,board:board,job:job,highlight:highlight,
                           timing:timing,elapsed:placed ? timing.duration : 0)
                    .task {
                        // Commit the empty frame before animating. Replacing the
                        // drawing on an edit cancels this one-shot delay.
                        do { try await Task.sleep(for:.milliseconds(16)) }
                        catch { return }
                        guard !Task.isCancelled else { return }
                        withAnimation(.linear(duration:timing.duration)) { placed = true }
                    }
            }
        }.background(DrawingGrid())
    }
}

// One finite SwiftUI animation drives the whole drawing. No per-piece timers.
struct SheetFrame: View, Animatable {
    let sheet:Sheet
    let board:BoardRect
    let job:Job
    let highlight:Int?
    let timing:PlacementTiming
    var elapsed:Double
    var animatableData:Double {
        get { elapsed }
        set { elapsed = newValue }
    }

    var body: some View {
        Canvas { g, size in
            let view = SheetProjection(board,in:CGSize(width:size.width-36,height:size.height-36))
            let w = view.size.width, h = view.size.height
            g.translateBy(x:(size.width-w)/2+8,y:(size.height-h)/2+8)
            let box = CGRect(origin:.zero,size:view.size)
            view.drawStock(in:&g,sheet:sheet,moving:elapsed < timing.duration)
            for (i,piece) in sheet.pieces.enumerated() {
                let progress = timing.progress(i,at:elapsed)
                if progress == 0 { break }
                let p = job.parts[piece.row], target = view.map(piece.rect)
                let cut = p.isCut(piece.copy,comma:job.comma)
                var face = g
                if progress < 1 {
                    // Keep moving timber inside its own space, clear of labels
                    // and check marks on pieces that have already arrived.
                    face.clip(to:Path(target))
                    let shift = CGFloat(1-progress)
                    face.translateBy(x:-min(72,target.width*0.85)*shift,
                                     y:min(32,target.height*0.48)*shift)
                    face.opacity = min(1,progress*1.8)
                }
                face.clip(to:Path(target))
                view.drawFace(in:&face,rect:target,row:piece.row,index:i,cut:cut)
                if highlight == piece.id {
                    face.stroke(Path(target),with:.color(Ink.red),lineWidth:5)
                }
                let r = view.labelBox(target)
                if progress < 0.97 || min(r.width,r.height) < 15 { continue }
                face.opacity = min(1,(progress-0.97)/0.03)
                face.translateBy(x:r.midX,y:r.midY)
                let vertical = r.height > r.width && r.width < 75
                if vertical { face.rotate(by:.degrees(-90)) }
                let across = vertical ? r.height : r.width
                let deep = vertical ? r.width : r.height
                let name = String(p.label(piece.row).prefix(80))
                let tag = String(i+1)
                let dims = job.show(piece.rect.w) + " × " + job.show(piece.rect.h)
                let label = tag + "  " + name
                let line = Text(label).font(.system(size:14,weight:.heavy)).foregroundColor(Ink.pen)
                let small = Text(dims).font(Ink.mono(11,.bold)).foregroundColor(Ink.pen)
                let fits = face.resolve(line).measure(in:CGSize(width:10000,height:40)).width <= across-8
                let both = deep >= 40 && face.resolve(small).measure(in:CGSize(width:10000,height:40)).width <= across-6
                if deep >= 15 && across > CGFloat(tag.count)*8+3 {
                    let number = Text(tag).font(Ink.mono(12,.heavy)).foregroundColor(Ink.pen)
                    face.draw(fits ? line : number,at:CGPoint(x:0,y:both ? -7 : 0))
                    if both { face.draw(small,at:CGPoint(x:0,y:9)) }
                }
                if cut && deep > 65 && across > 37 {
                    let cx = across/2-12, cy = -deep/2+12
                    face.fill(Path(ellipseIn:CGRect(x:cx-8,y:cy-8,width:16,height:16)),with:.color(Ink.blue))
                    face.rule(cx-4,cy,cx-1,cy+3,Ink.light,2)
                    face.rule(cx-1,cy+3,cx+4,cy-3,Ink.light,2)
                }
            }
            g.stroke(Path(box),with:.color(Ink.pen),lineWidth:1.5)
            func dimension(_ context: GraphicsContext, length:CGFloat, text:String) {
                var d = context
                let label = Text(text).font(Ink.mono(12,.bold)).foregroundColor(Ink.pen)
                let gap = d.resolve(label).measure(in:CGSize(width:200,height:20)).width/2+6
                if length > gap*2+14 {
                    d.rule(0,-13,length/2-gap,-13)
                    d.rule(length/2+gap,-13,length,-13)
                    for end in [CGFloat(0),length] {
                        d.rule(end,-4,end,-19,Ink.pen,0.7)
                        let dx:CGFloat = end == 0 ? 5 : -5
                        d.rule(end,-13,end+dx,-15)
                        d.rule(end,-13,end+dx,-11)
                    }
                }
                d.draw(label,at:CGPoint(x:length/2,y:-13))
            }
            dimension(g,length:w,text:job.show(board.w))
            var left = g
            left.translateBy(x:0,y:h)
            left.rotate(by:.degrees(-90))
            dimension(left,length:h,text:job.show(board.h))
            view.drawBreak(in:&g)
            if view.broken && !view.vertical {
                let note = Text("Length shortened at break").font(Ink.mono(11)).foregroundColor(Ink.pen)
                g.draw(note,at:CGPoint(x:w/2,y:h+24))
            }
        }
    }
}

struct EmptyDrawing: View {
    let heading:String
    let note:String
    var large = false
    var body:some View {
        VStack(spacing:5) {
            Canvas { g,size in
                g.translateBy(x:size.width/2,y:size.height/2)
                if large { g.scaleBy(x:1.78,y:1.78) }
                g.rotate(by:.degrees(-5))
                g.blankBoard(CGRect(x:-99,y:-48,width:188,height:91))
                g.rule(-19,-48,-19,43,Ink.red,1.5)
                g.rule(-19,1,89,1,Ink.red,1.5)
                g.hatch(CGRect(x:46,y:1,width:43,height:42))
                g.rule(46,1,46,43,Ink.red,1.5)
                var ruler = g
                ruler.translateBy(x:-116,y:26)
                ruler.rotate(by:.degrees(12))
                let stick = Path(CGRect(x:0,y:0,width:149,height:19))
                ruler.fill(stick,with:.color(Ink.light))
                ruler.stroke(stick,with:.color(Ink.pen),lineWidth:1.5)
                for i in 0..<36 {
                    let x = CGFloat(i)*4+4
                    ruler.rule(x,0,x,i%5 == 0 ? 12 : 6,Ink.pen,0.9)
                }
                g.pencil(x:22,y:50,length:113,angle:-30)
            }.frame(width:large ? 500 : 280,height:large ? 295 : 158)
            Text(heading).font(Ink.title(19))
            Text(note).font(.system(size:13,weight:.medium))
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(DrawingGrid())
    }
}
