import SwiftUI
import DockMagicKit

struct Trace:View {
    let s:Series
    let pins:[Pin]
    var body:some View {
        VStack(spacing:4){
            Canvas{ctx,size in
                let lo=(s.values.min() ?? 9800)/10*10-10
                let hi=(s.values.max() ?? 10400)/10*10+20
                let w=size.width-38,h=size.height-20
                func point(_ i:Int)->CGPoint {
                    CGPoint(x:34+w*Double(i)/96,y:10+h*Double(hi-s.values[i])/Double(hi-lo))
                }
                for n in 0...4 {
                    let x=34+w*Double(n)/4
                    ctx.stroke(Path{p in p.move(to:.init(x:x,y:10));p.addLine(to:.init(x:x,y:h+10))},with:.color(n==2 ? gold:.white.opacity(0.15)),lineWidth:1)
                }
                for v in [lo,(lo+hi)/20*10,hi] {
                    let y=10+h*Double(hi-v)/Double(hi-lo)
                    ctx.draw(Text(String(v/10)).font(.system(size:11)).foregroundColor(mist),at:.init(x:28,y:y),anchor:.trailing)
                    ctx.stroke(Path{p in p.move(to:.init(x:34,y:y));p.addLine(to:.init(x:w+34,y:y))},with:.color(mist.opacity(0.23)))
                }
                for start in [0,48]{
                    var line=Path()
                    line.move(to:point(start))
                    for i in start+1...start+48 {line.addLine(to:point(i))}
                    let color=start==0 ? sea:gold
                    ctx.stroke(line,with:.color(color),style:StrokeStyle(lineWidth:2.2,lineJoin:.round,dash:start==0 ? []:[5,3]))
                    line.addLine(to:.init(x:point(start+48).x,y:h+10))
                    line.addLine(to:.init(x:point(start).x,y:h+10))
                    ctx.fill(line,with:.linearGradient(Gradient(colors:[color.opacity(0.34),.clear]),startPoint:.zero,endPoint:.init(x:0,y:h+10)))
                }
                for pin in pins {
                    let pos=48+pin.time.timeIntervalSince(s.hour)/3600
                    if (0...48).contains(pos){
                        let pt=point(Int(pos.rounded()))
                        ctx.fill(Path(ellipseIn:CGRect(x:34+w*pos/96-4,y:pt.y-4,width:8,height:8)),with:.color(gold))
                    }
                }
                let p=point(48)
                ctx.fill(Path(ellipseIn:CGRect(x:p.x-5,y:p.y-5,width:10,height:10)),with:.color(.white))
            }
            HStack{Text("−48 h");Spacer();Text("−24 h");Spacer();Text("Reading").foregroundStyle(.white);Spacer();Text("+24 h");Spacer();Text("+48 h")}.padding(.leading,18)
        }.foregroundStyle(mist).font(.system(size:11,weight:.medium))
    }
}
struct Brass:ButtonStyle {
    var primary=false
    func makeBody(configuration c:Configuration)->some View {
        c.label.font(.system(size:13,weight:.semibold)).padding(.horizontal,11).frame(minHeight:30)
            .foregroundStyle(primary ? ink:gold)
            .background(primary ? gold:ink.opacity(0.54),in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(gold.opacity(0.5)))
            .opacity(c.isPressed ? 0.5:1)
    }
}
struct Journal:View {
    let c:PopupContext
    @ObservedObject var m=Station.shared
    func field(_ prompt:String,_ key:WritableKeyPath<Book,String>)->some View {
        TextField(prompt,text:Binding(get:{m.book[keyPath:key]},set:{v in
            m.book[keyPath:key]=String(decoding:v.utf8.prefix(8192),as:UTF8.self)
            if key == \Book.query {m.matches=[];m.message=""}
            m.save()
        })).textFieldStyle(.plain).padding(.horizontal,10).frame(height:34)
            .background(ink.opacity(0.78),in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(mist.opacity(0.42)))
    }
    var body:some View {
        let b=c.isPreview ? Book.example(c.previewState):m.book
        let setup=c.isPreview ? c.previewState == .empty:m.choosing
        let busy=c.isPreview ? c.previewState == .loading:m.busy
        let msg=c.isPreview ? (c.previewState == .failed ? "Pressure unavailable":""):m.message
        VStack(alignment:.leading,spacing:10){
            HStack{
                Text("Pressure Swing").font(.system(size:22,weight:.semibold,design:.serif)).foregroundStyle(gold)
                Spacer()
                if b.town != nil {
                    Button(setup ? "Back":"Change town"){m.message="";m.choosing.toggle()}.disabled(busy)
                    if !setup {Button("Refresh"){Task{await m.request()}}.disabled(busy)}
                }
            }
            if !m.warning.isEmpty && !c.isPreview {
                HStack{Text(m.warning);Button("Retry save"){m.save()}}
            }
            if setup {
                HStack(spacing:24){
                    Tube(.popup(c),series:nil).frame(width:76)
                    VStack(alignment:.leading,spacing:14){
                        Text("Choose your town").font(.title2.bold())
                        Text("Look up sea level pressure and keep a local journal of your observations.").foregroundStyle(mist).fixedSize(horizontal:false,vertical:true)
                        HStack{
                            field("Town name",\Book.query).onSubmit{Task{await m.request(search:true)}}
                            Button("Find"){Task{await m.request(search:true)}}.buttonStyle(Brass(primary:true))
                        }.disabled(busy)
                        if busy || !msg.isEmpty {Text(busy ? "Finding towns…":msg).foregroundStyle(gold)}
                        if !m.matches.isEmpty { ScrollView{
                            VStack(alignment:.leading){
                                ForEach(m.matches.indices,id:\.self){i in
                                    let t=m.matches[i]
                                    Button(t.label){m.select(t)}.disabled(busy)
                                }
                            }.frame(maxWidth:.infinity,alignment:.leading)
                        }.frame(height:196) }
                    }
                }.padding(.horizontal,12).frame(maxHeight:.infinity)
            }else if let t=b.town {
                Text(t.label).lineLimit(1).help(t.label).foregroundStyle(mist)
                Group {
                    HStack(spacing:12){
                        Tube(.popup(c),series:b.series).frame(width:69)
                        if let s=b.series {
                            let old = !c.isPreview && (s.stale(Date()) || !msg.isEmpty)
                            VStack(alignment:.leading,spacing:4){
                                HStack(alignment:.firstTextBaseline){
                                    Text(s.reading).font(.system(size:31,weight:.bold,design:.rounded))
                                    Text("hPa").foregroundStyle(mist)
                                    Spacer()
                                    Text(trend(s.delta)+"  "+s.change+" / 3 h").foregroundStyle(sea).bold()
                                }
                                Text((busy ? "Updating · ":old ? "Saved · ":"Sea level · ")+stamp(s.hour)+" local").foregroundStyle(mist).font(.system(size:12))
                                HStack{Text("Past 48 hours").foregroundStyle(sea);Spacer();Text("Forecast · 48 hours").foregroundStyle(gold)}.font(.system(size:12,weight:.medium)).padding(.top,4)
                                Trace(s:s,pins:b.pins.filter{$0.town==t})
                            }
                        }else{
                            VStack(alignment:.leading,spacing:8){
                                Text(busy ? "Fetching pressure…":msg).foregroundStyle(gold).bold()
                                Text(busy ? "Loading four days of hourly readings.":"Use Refresh to try again. You can still pin notes.").foregroundStyle(mist)
                            }
                            Spacer()
                        }
                    }.padding(12).frame(maxHeight:.infinity).background(ink.opacity(0.54),in:RoundedRectangle(cornerRadius:15))
                }
                if b.series != nil && !msg.isEmpty {Text(msg).foregroundStyle(gold)}
                HStack {
                    field("A note for this moment",\Book.draft).onSubmit{pin()}
                    Button("Pin now",action:pin).buttonStyle(Brass(primary:true)).disabled(!b.canPin).opacity(b.canPin ? 1:0.64)
                }
                Text(!b.canPin && !b.clean.isEmpty ? "Shorten your note to 180 characters or fewer.":"Journal · All towns").foregroundStyle(gold).bold()
                if b.pins.isEmpty {
                    Text("Your first pin will appear here with its local time.").foregroundStyle(mist)
                }else{
                    ScrollView{
                        LazyVStack(alignment:.leading,spacing:7){
                            ForEach(b.pins.indices,id:\.self){i in
                                let p=b.pins[i]
                                VStack(alignment:.leading,spacing:3){
                                    Text(p.text).bold().fixedSize(horizontal:false,vertical:true)
                                    Text(stamp(p.time)+" · "+p.town.label).foregroundStyle(mist)
                                    Text(p.context ?? "No current reading").foregroundStyle(sea)
                                }.font(.system(size:12)).frame(maxWidth:.infinity,alignment:.leading).padding(8).background(slate.opacity(0.5),in:RoundedRectangle(cornerRadius:9))
                            }
                        }
                    }.frame(height:b.pins.count==1 ? 72:108)
                }
            }else{
                HStack{Tube(.popup(c),series:nil).frame(width:70,height:350);Text(msg.isEmpty ? "Opening journal…":msg)
                    if !msg.isEmpty {Button("Retry"){Task{await m.start()}}}}
            }
        }.padding(16).frame(width:490,height:546).font(.system(size:14)).foregroundStyle(.white).buttonStyle(Brass()).tint(sea).background(panel).preferredColorScheme(.dark)
        .task{if !c.isPreview{await m.start()}}
    }
    func pin(){m.book.pin(Date());m.save()}
}
