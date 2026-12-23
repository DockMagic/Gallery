import SwiftUI
import DockMagicKit

struct PostalButton:ButtonStyle {
    var color=blue
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.bold)).padding(.horizontal,7).frame(minHeight:26)
            .foregroundStyle(paper).background(RoundedRectangle(cornerRadius:5).fill(color.gradient).shadow(color:ink.opacity(0.42),radius:0,y:configuration.isPressed ? 0:2)).offset(y:configuration.isPressed ? 2:0)
    }
}

struct MapView:View {
    let to:String
    let date:Date
    func point(_ p:Orbit,_ i:Int)->CGPoint {
        let a=p.angle(date),r=20+Double(i)*11.5
        return CGPoint(x:128+r*cos(a),y:128-r*sin(a))
    }
    var body:some View {
        let earth=point(.earth,2)
        let idx=Orbit.planets.firstIndex{$0.name==to} ?? 2
        let end=to=="Moon" ? CGPoint(x:earth.x+22,y:earth.y-19):point(Orbit.planets[idx],idx)
        ZStack {
            RadialGradient(colors:[blue,ink,Color(red:0.02,green:0.06,blue:0.13)],center:.center,startRadius:0,endRadius:159)
            Canvas {ctx,_ in
                for i in 1...93 {
                    let d=i%7==0 ? 2.2:1.1
                    ctx.fill(Path(ellipseIn:CGRect(x:Double(i*113%251),y:Double(i*i*47%251),width:d,height:d)),with:.color(paper.opacity(0.65)))
                }
                for i in Orbit.planets.indices {
                    let r=20+Double(i)*11.5
                    ctx.stroke(Path(ellipseIn:CGRect(x:128-r,y:128-r,width:r*2,height:r*2)),with:.color(i==idx ? gold:paper.opacity(0.29)),lineWidth:i==idx ? 1.6:0.9)
                }
                var p=Path()
                p.move(to:earth)
                p.addLine(to:end)
                ctx.stroke(p,with:.color(.white),style:StrokeStyle(lineWidth:2,dash:[4,3]))
            }
            Circle().fill(gold.gradient).frame(width:21,height:21).shadow(color:.orange,radius:8)
            ForEach(Orbit.planets.indices,id:\.self){i in
                let p=Orbit.planets[i]
                if i != idx && i != 2 {Globe(name:p.name).frame(width:9,height:9).position(point(p,i))}
            }
            Globe(name:"Earth").frame(width:15,height:15).position(earth)
            Globe(name:to).frame(width:17,height:17).overlay(Circle().stroke(gold,lineWidth:1.6).padding(-3)).position(end)
        }.frame(width:256,height:256).clipShape(RoundedRectangle(cornerRadius:12))
    }
}

struct Postmark:View {
    let letter:Letter
    let delivered:Bool
    var body:some View {
        let stampDate = letter.sent.formatted(Date.FormatStyle(locale:Locale(identifier:"en_GB")).day().month(.abbreviated)).uppercased()
        let year = letter.sent.formatted(Date.FormatStyle(locale:Locale(identifier:"en_GB")).year())
        ZStack {
            Circle().strokeBorder(blue,lineWidth:2.2)
            Circle().strokeBorder(blue,lineWidth:1).padding(4)
            VStack(spacing:0){
                Text(letter.to.uppercased()).font(.system(size:11,weight:.black,design:.monospaced))
                Spacer().frame(height:28)
                Text(stampDate)
                Text(year)
            }.font(.system(size:10,weight:.bold,design:.monospaced)).offset(y:4)
            if delivered {
                Text("DELIVERED").tracking(0.7).font(.system(size:12,weight:.black,design:.monospaced)).lineLimit(1).fixedSize()
                    .padding(.horizontal,7).padding(.vertical,2).background(paper)
                    .overlay(Rectangle().strokeBorder(red,lineWidth:2)).foregroundStyle(red)
                    .rotationEffect(.degrees(-5)).offset(y:-2)
            } else {
                HStack(spacing:4) {
                    Rectangle().frame(width:17,height:1.5)
                    Image(systemName:"paperplane.fill").font(.system(size:13))
                    Rectangle().frame(width:17,height:1.5)
                }.offset(y:-2)
            }
        }.frame(width:88,height:88).foregroundStyle(blue).rotationEffect(.degrees(-3))
    }
}

struct Office:View {
    let c:PopupContext
    @ObservedObject var post=Post.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State var expanded=Set<UUID>()
    @State var deleting:UUID?
    var b:Ledger {c.isPreview ? (c.previewState == .empty ? Ledger():(c.previewExample == "Outer planets" ? Ledger.outer:c.previewExample == "Reply" ? Ledger.returningSample:Ledger.sample)):post.book}
    var body:some View {
        let state=status(c.isPreview,c.previewState,post.state)
        VStack(spacing:0){
            Stripes().frame(height:9)
            HStack(spacing:13){
                Envelope().frame(width:46,height:30).rotationEffect(.degrees(-9))
                Text("Light Mail").font(.system(size:27,weight:.black,design:.serif))
                Spacer()
                VStack(spacing:1){
                    Text("EARTH • AIRMAIL").tracking(1.5)
                    Text("LIGHT SPEED").tracking(2)
                }.font(.system(size:11,weight:.black,design:.monospaced)).padding(4).overlay(Capsule().strokeBorder(red,lineWidth:2)).padding(3).overlay(Capsule().strokeBorder(red)).foregroundStyle(red).rotationEffect(.degrees(-5))
            }.frame(height:56)
            if !state.isEmpty {
                Spacer()
                Envelope().frame(width:210,height:136).rotationEffect(.degrees(-8)).padding(25)
                Text(state=="Loading" ? "Opening the mailbag":"Mail unavailable").font(.title.bold())
                if state != "Loading" {
                    Text("Couldn’t read the log. Your saved mail is untouched.").padding()
                    Button("Try again"){Task{await post.load()}}.buttonStyle(PostalButton())
                }
                Spacer()
            } else {
                AtDeadline(next: { now in
                    c.isPreview ? nil : now.addingTimeInterval(60)
                }) { date in
                    HStack(spacing:14){
                        MapView(to:b.to,date:date).scaleEffect(0.78).frame(width:200,height:200)
                        destination(date)
                    }
                }
                Text(b.to=="Moon" ? "Top view • Moon shown beside Earth for clarity • Fixed average distance":"Top view • Orbits spaced for clarity • Circular paths give estimates").font(.system(size:12,weight:.medium)).frame(height:23)
                compose
                HStack {
                    Text("Sent mail").font(.system(size:19,weight:.bold,design:.serif))
                    Spacer()
                    Text("Reply assumes an instant answer").font(.system(size:12))
                }.frame(height:29)
                if b.mail.isEmpty {
                    HStack(spacing:16){
                        Envelope().frame(width:62,height:42).rotationEffect(.degrees(-6))
                        VStack(alignment:.leading,spacing:5){
                            Text("Your mailbag is empty").bold()
                            Text("Choose a world and send your first letter.").font(.system(size:13))
                        }
                    }.frame(maxWidth:.infinity,maxHeight:.infinity).overlay(RoundedRectangle(cornerRadius:10).strokeBorder(blue.opacity(0.55),style:StrokeStyle(lineWidth:1.5,dash:[5,4])))
                } else {
                    ScrollView {
                        LazyVStack(spacing:7) {ForEach(b.mail){l in row(l)}}
                    }.frame(maxHeight:.infinity)
                }
            }
            Stripes().frame(height:9).padding(.top,8)
        }.padding(.horizontal,16).background(paper).foregroundStyle(ink).environment(\.colorScheme,.light)
        .task {if !c.isPreview {await post.load()}}
    }
    func destination(_ date:Date)->some View {
        let km=Orbit.distance(b.to,date) ?? 0
        let delay=km/Orbit.light
        return VStack(spacing:4){
            Text("Earth to "+b.to).font(.system(size:19,weight:.black,design:.serif))
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:3),spacing:6){
                ForEach(Orbit.destinations,id:\.self){name in
                    Button {var v=b;v.to=name;post.save(v)} label:{
                        Text(name).frame(maxWidth:.infinity)
                    }.buttonStyle(PostalButton(color:name==b.to ? red:blue)).disabled(b.editing != nil)
                }
            }
            Text(km.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(0)))+" km").font(.system(size:16,weight:.bold,design:.monospaced))
            HStack {Text("One way");Spacer();Text(duration(delay)).bold()}
            HStack {Text("With reply");Spacer();Text(duration(delay*2)).bold()}
        }.font(.system(size:15)).monospacedDigit()
    }
    var compose:some View {
        VStack(spacing:3){
            HStack {
                TextField("Write a message from Earth",text:Binding(get:{b.draft},set:{text in var v=b;v.draft=text;post.save(v)})).textFieldStyle(.plain).padding(9).background(.white.opacity(0.65),in:RoundedRectangle(cornerRadius:5)).overlay(RoundedRectangle(cornerRadius:5).strokeBorder(blue))
                if b.editing != nil {Button("Cancel"){var v=b;v.editing=nil;v.draft="";post.save(v)}.buttonStyle(PostalButton())}
                Button {var v=b;v.submit(Date());post.save(v)} label:{
                    Text(b.editing==nil ? "Send letter":"Save edit").frame(height:35)
                }.buttonStyle(PostalButton(color:red)).disabled(!b.valid).opacity(b.valid ? 1:0.62)
            }
            HStack {
                if !post.warning.isEmpty {
                    Text(post.warning).foregroundStyle(red)
                    if post.warning=="Changes not saved" {Button("Retry"){post.save(b)}.buttonStyle(PostalButton())}
                } else {
                    Text(b.editing==nil ? "Simulation only • Nothing leaves this Mac":"Editing text only • Original flight time stays")
                    Spacer()
                    Text("\(b.draft.count) / 240").foregroundStyle(!b.valid && !b.draft.isEmpty ? red:ink)
                }
            }.font(.system(size:12)).frame(height:26)
        }
    }
    func row(_ l:Letter)->some View {
        AtDeadline(next: { now in
            c.isPreview ? nil : clockDeadline(l.nextChange(after: now), now: now, reduced: reduce)
        }) { now in
            HStack(spacing:10) {
                Postmark(letter:l,delivered:now >= l.arrival).frame(width:100)
                VStack(alignment:.leading,spacing:4) {
                    HStack {
                        Text(l.to).font(.system(size:17,weight:.heavy,design:.serif))
                        Text(l.sent.formatted(Date.FormatStyle(time:.standard,locale:Locale(identifier:"en_US")))).font(.system(size:11))
                        Spacer()
                        if deleting==l.id {
                            Button("Keep"){deleting=nil}.buttonStyle(PostalButton())
                            Button("Delete now"){var v=b;v.remove(l.id);post.save(v);deleting=nil}.buttonStyle(PostalButton(color:red))
                        } else {
                            if b.draft.isEmpty && b.editing==nil {
                                Button("Edit"){var v=b;v.draft=l.message;v.to=l.to;v.editing=l.id;post.save(v)}.buttonStyle(PostalButton())
                            }
                            Button("Delete"){deleting=l.id}.buttonStyle(PostalButton(color:red))
                        }
                    }
                    ViewThatFits(in:.horizontal) {
                        if !l.message.contains(where: { $0.isNewline }) { Text(l.message).font(.system(size:14,design:.serif)).fixedSize() }
                        Button {
                            if expanded.contains(l.id) {expanded.remove(l.id)} else {expanded.insert(l.id)}
                        } label:{
                            HStack {
                                Text(l.message).font(.system(size:14,design:.serif)).lineLimit(expanded.contains(l.id) ? nil:1).fixedSize(horizontal:false,vertical:true)
                                Text(expanded.contains(l.id) ? "Less":"Read").font(.system(size:12,weight:.bold)).foregroundStyle(blue)
                            }.frame(minHeight:20)
                        }.buttonStyle(.plain)
                    }
                    if !c.isPreview && !reduce && now < l.answer {
                        DMAnimation(c, fps:l.to == "Moon" ? 30 : 1) { _ in flight(l,Date()) }
                    } else {flight(l,now)}
                }
            }.padding(.horizontal,10).padding(.vertical,10)
            .background(LinearGradient(colors:[.white.opacity(0.68),paper,Color(red:0.96,green:0.87,blue:0.69)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(alignment:.top){Stripes().frame(height:5)}
            .overlay(alignment:.bottom){Stripes().frame(height:5)}
            .overlay(Rectangle().strokeBorder(ink.opacity(0.26)))
        }
    }
    func flight(_ l:Letter,_ now:Date)->some View {
        let left=l.left(now),reply=l.left(now,reply:true)
        return VStack(spacing:3){
            if reply>0 {
                Route(target:l.to,fraction:l.position(now)).frame(height:20).padding(3).background(ink,in:RoundedRectangle(cornerRadius:5))
            }
            HStack {
                Text(left>0 ? "Arrives in "+duration(left):"Delivered in "+duration(l.delay))
                Spacer()
                Text(reply>0 ? "Reply in "+duration(reply):"Round trip "+duration(l.delay*2))
            }.font(.system(size:13,weight:.bold)).foregroundStyle(blue)
        }
    }
}
