import SwiftUI
import DockMagicKit

struct Desk: View {
    let c:PopupContext
    @ObservedObject var model = Cabinet.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var target = -1
    @State private var flying:Slip?
    @State private var arrived = false
    @State private var fed = false
    @State private var origin = CGPoint.zero
    let slot = CGPoint(x:425,y:478)
    var files:Files { model.display(c.isPreview,c.previewState).0 }
    var phase:Phase { model.display(c.isPreview,c.previewState).1 }
    var body:some View {
        VStack(spacing:12) {
            HStack(spacing:10) {
                Text("Priority Bins").font(.custom("Georgia-BoldItalic",size:25))
                Spacer()
                TextField("",text:Binding(get:{files.draft},set:{model.files.draft = String($0.prefix(150))}),
                          prompt:nil)
                    .environment(\.colorScheme,.light).foregroundColor(ink).tint(ink)
                    .overlay(alignment:.leading) { if files.draft.isEmpty { Text("Type a task").foregroundStyle(ink.opacity(0.76)).allowsHitTesting(false) } }
                    .textFieldStyle(.plain).onSubmit { model.files.add() }
                    .padding(.horizontal,10).frame(width:220,height:34).background(paper,in:RoundedRectangle(cornerRadius:3))
                Button("Add") { model.files.add() }.foregroundStyle(paper)
                    .frame(width:62,height:34).background(paint(0x464d24),in:RoundedRectangle(cornerRadius:6))
                    .disabled(files.clean.isEmpty || files.slips.count >= 300)
            }.frame(height:38).disabled(phase != .ready)
            HStack(spacing:10) {
                Text("INBOX").tracking(1).foregroundStyle(paper)
                if phase != .ready {
                    Text(phase == .loading ? "Loading slips…" : "Couldn’t load slips").foregroundStyle(paper)
                    if phase == .failed {Button("Retry"){Task {await model.load()}}.foregroundStyle(paper).underline()}
                } else if files.items(4).isEmpty {
                    Text("Add a task, then drag it into a tray.").foregroundStyle(paper)
                } else {
                    ScrollView(.horizontal) {
                        HStack { ForEach(files.items(4)) { s in slip(s).frame(width:213) } }.padding(.vertical,5)
                    }
                }
                Spacer(minLength:0)
            }.padding(.horizontal,12).frame(height:52).background(ink.opacity(0.84),in:RoundedRectangle(cornerRadius:7))
            .overlay(outline(4)).modifier(Receive(index:4,target:$target,model:model))
            ForEach(0..<2) { r in
                HStack(spacing:14) {
                    tray(r*2)
                    tray(r*2+1)
                }
            }
            HStack {
                VStack(alignment:.leading,spacing:5) {
                    if model.unsaved {
                        Button("Save failed · Retry"){model.save()}.underline()
                    } else if files.slips.count >= 300 {
                        Text("Inbox full · Finish a task")
                    } else {
                        Text("Tick a slip to shred it.")
                    }
                    if files.last != nil && files.slips.count < 300 {
                        Button("Undo last shred"){ model.files.undo() }.underline().disabled(flying != nil)
                    } else {
                        Text("Right-click to move.").font(typed(12))
                    }
                }
                Spacer()
                machine
            }.frame(height:64)
        }.font(typed(14)).buttonStyle(.plain).foregroundStyle(ink)
        .padding(18).frame(width:560,height:550)
        .background {
            Canvas { ctx,size in
                for i in 13..<93 {
                    let y = CGFloat(i)*5
                    var p = Path()
                    p.move(to:CGPoint(x:0,y:y))
                    p.addCurve(to:CGPoint(x:560,y:y+2),control1:CGPoint(x:200,y:y+sin(y)*12),control2:CGPoint(x:340,y:y-7))
                    ctx.stroke(p,with:.color(ink.opacity(0.055)),lineWidth:CGFloat(i%3)+0.5)
                }
            }.background(LinearGradient(colors:[paint(0xebc38e),paint(0xc58b55)],startPoint:.topLeading,endPoint:.bottomTrailing))
        }
        .overlay(alignment:.topLeading) {
            if let flying {
                Text(flying.title).lineLimit(1).font(typed(13)).foregroundStyle(ink)
                    .frame(width:174,height:29).background(paper)
                    .mask(alignment:.top){ Rectangle().frame(height:fed ? 0 : 29) }
                    .rotationEffect(.degrees(arrived ? 0 : -6))
                    .position(arrived ? CGPoint(x:slot.x,y:slot.y-14+(fed ? 29 : 0)) : origin)
                    .allowsHitTesting(false)
            }
        }.coordinateSpace(name:"desk")
        .task(id:flying?.id) {
            guard flying != nil else {return}
            try? await Task.sleep(for:.milliseconds(25))
            withAnimation(.easeInOut(duration:0.36)){arrived = true}
            try? await Task.sleep(for:.milliseconds(380))
            withAnimation(.linear(duration:0.32)){fed = true}
            try? await Task.sleep(for:.milliseconds(530))
            flying = nil
            arrived = false
            fed = false
        }
    }
    func outline(_ i:Int) -> some View {
        RoundedRectangle(cornerRadius:8).strokeBorder(paper,lineWidth:target == i ? 3 : 0).allowsHitTesting(false)
    }
    func tray(_ i:Int) -> some View {
        let color = paint(shades[i])
        let list = files.items(i)
        return VStack(spacing:0) {
            Text(["Urgent + important","Important, not urgent","Urgent, less important","Neither"][i])
                .font(typed(13)).frame(height:26)
            Group {
                if list.isEmpty {
                    Text(phase == .ready ? "Drop slip here" : phase == .loading ? "Loading" : "Unavailable").font(typed(13)).foregroundStyle(paper.opacity(0.86))
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    ScrollView {
                        VStack(spacing:5) { ForEach(list) { s in slip(s) } }.padding(6)
                    }
                }
            }.background(ink.opacity(0.64),in:RoundedRectangle(cornerRadius:4)).padding(.horizontal,7)
            HStack {
                rivet
                Spacer()
                Text(names[i]).font(typed(17)).frame(width:112,height:24).background(paper)
                    .border(ink.opacity(0.6),width:1).shadow(color:ink.opacity(0.22),radius:1,y:2)
                Text(phase == .ready ? String(list.count) : "–").font(typed(15)).frame(width:32)
                Spacer()
                rivet
            }.padding(.horizontal,11).frame(height:39)
            .background(LinearGradient(colors:[.white.opacity(0.32),.clear,.black.opacity(0.14)],startPoint:.top,endPoint:.bottom))
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(color,in:RoundedRectangle(cornerRadius:8))
        .clipShape(RoundedRectangle(cornerRadius:8))
        .overlay(outline(i))
        .shadow(color:ink.opacity(0.46),radius:2,y:4)
        .modifier(Receive(index:i,target:$target,model:model))
    }
    var rivet:some View {
        Circle().fill(ink.opacity(0.45)).frame(width:7,height:7)
            .overlay(Rectangle().fill(paper.opacity(0.65)).frame(width:5,height:1).rotationEffect(.degrees(-32)))
    }
    func slip(_ s:Slip) -> some View {
        HStack(spacing:3) {
            GeometryReader { g in
                Button {
                    let frame = g.frame(in:.named("desk"))
                    origin = CGPoint(x:min(465,max(95,frame.midX+80)),y:frame.midY)
                    if !reduce {flying = s}
                    model.files.finish(s)
                } label:{
                    Image(systemName:"square").frame(width:25,height:26).contentShape(Rectangle())
                }.disabled(flying != nil).accessibilityLabel("Finish "+s.title)
            }.frame(width:25,height:26)
            Text(s.title).lineLimit(1).frame(maxWidth:.infinity,alignment:.leading)
            Image(systemName:"line.3.horizontal").font(.system(size:11)).padding(.trailing,7)
        }.frame(height:28).background(paper,in:RoundedRectangle(cornerRadius:2))
        .help(s.title).draggable(s.id.uuidString)
        .contextMenu {
            Text(s.title)
            ForEach(0..<5) { i in
                if i != s.bin {Button("Move to "+names[i]){ _ = model.files.move(s.id.uuidString,to:i) }}
            }
        }
    }
    var machine:some View {
        VStack(spacing:0) {
            VStack(spacing:4) {
                Capsule().fill(ink).frame(width:194,height:6)
                HStack {
                    rivet
                    Spacer()
                    Text("SHREDDER").tracking(3).font(typed(12)).foregroundStyle(paper)
                    Spacer()
                    Circle().fill(flying == nil ? paint(0xeaa636) : paper).frame(width:8,height:8)
                }.padding(.horizontal,13)
            }.frame(width:234,height:40)
            .background(LinearGradient(colors:[paint(0x777c40),paint(0x434623)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:7))
            .shadow(color:ink.opacity(0.5),radius:2,y:3)
            HStack(alignment:.top,spacing:3) {
                ForEach(0..<16) { i in
                    Rectangle().fill(paper).frame(width:8,height:(files.last != nil && (flying == nil || fed)) ? CGFloat(11+i*7%12) : 0)
                        .rotationEffect(.degrees(Double(i%5-2)*2),anchor:.top)
                }
            }.frame(height:23,alignment:.top)
        }
    }
}

struct Receive:ViewModifier {
    let index:Int
    @Binding var target:Int
    let model:Cabinet
    func body(content:Content) -> some View {
        content.dropDestination(for:String.self) { keys,_ in
            guard let key = keys.first else {return false}
            return model.files.move(key,to:index)
        } isTargeted:{ active in
            if active {target = index} else if target == index {target = -1}
        }
    }
}
