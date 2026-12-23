import SwiftUI
import DockMagicKit

struct Press:ButtonStyle {
    var selected=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(script(13)).lineLimit(1).minimumScaleFactor(0.78)
            .padding(.horizontal,7).frame(minHeight:29)
            .foregroundStyle(selected ? cream : redInk)
            .background {
                RoundedRectangle(cornerRadius:4).fill(selected ? redInk : cream.opacity(0.68))
                    .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(ochre))
                    .shadow(color:ink.opacity(0.22),radius:1,y:1)
            }.brightness(configuration.isPressed ? -0.13 : 0)
    }
}
struct Strip:View {
    let day:Int
    let current:Reign?
    let choose:(Int)->Void
    let finish:()->Void
    @State private var origin:Double?
    static let scale=12.0
    static let bands = Rolls.kings.sorted { $0.start<$1.start }.map { king in
        (king:king,left:Civil.position(king.start)*scale,right:Civil.position(king.end)*scale)
    }

    // Lay out only whole inscriptions. Short reigns borrow space below the band.
    func manuscript(_ ctx:inout GraphicsContext, _ size:CGSize) {
        let center=size.width/2
        let shift=center-Civil.position(day)*Self.scale
        // Centre the band when adjacent reigns need no extra inscription rows.
        var inset=34.0
        for b in Self.bands where b.right-b.left < 32+Double(b.king.name.count)*10 {
            let distance=max(-shift-b.left,shift+b.right-size.width)
            inset=min(inset,max(0,distance*0.5))
        }
        ctx.translateBy(x:0,y:inset)
        for year in stride(from:1155,through:1820,by:5) {
            let x=shift+Double(year-1154)*Self.scale
            guard x>=0 && x<=size.width else { continue }
            ctx.fill(Path(CGRect(x:x,y:18,width:1,height:6)),with:.color(ochre))
            if x>=22 && x<=size.width-22 {
                ctx.draw(Text(String(year)).font(script(12)).foregroundColor(ink),at:CGPoint(x:x,y:9))
            }
        }
        var labels:[(king:Reign,left:CGFloat,right:CGFloat)]=[]
        for (i,b) in Self.bands.enumerated() {
            let l=max(0,shift+b.left)
            let r=min(size.width,shift+b.right)
            guard r>l else { continue }
            let active=b.king.id==current?.id
            let rect=CGRect(x:l,y:26,width:max(1,r-l),height:30)
            let path=Path(rect)
            let base=i%2==0 ? cream : Color(red:0.94,green:0.79,blue:0.54)
            let colors=[ochre,leaf,base,cream,base,ochre]
            ctx.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:0,y:26),endPoint:CGPoint(x:0,y:56)))
            ctx.stroke(path,with:.color(active ? redInk : ochre),lineWidth:active ? 2 : 1)
            if active || r-l>5 || (b.left+shift>=0 && b.right+shift<=size.width) {
                labels.append((b.king,l,r))
            }
        }
        var reserved:[CGRect]=[]
        if let index=labels.firstIndex(where:{$0.king.id==current?.id}) {
            let first=labels.remove(at:index)
            labels.insert(first,at:0)
        }
        for entry in labels {
            let name=entry.king.name
            let active=entry.king.id==current?.id
            let text=ctx.resolve(Text(String(name.dropFirst())).font(script(14)).foregroundColor(redInk))
            let width=text.measure(in:size).width+30
            let mid=(entry.left+entry.right)/2
            let fits=entry.right-entry.left>=width+4
            let ideal=min(size.width-width-3,max(3,mid-width/2))
            if !active && !fits && (entry.left==0 || entry.right==size.width) { continue }
            let rows:[CGFloat]=fits ? [41] : [72,99,126]
            for y in rows {
                var x=ideal
                var box=CGRect(x:x,y:y-12,width:width,height:24)
                if reserved.contains(where:{ $0.intersects(box) }) {
                    guard !fits && y==126 else { continue }
                    // Short overlapping reigns share a row where a full label fits nearby.
                    let edges=reserved.filter { $0.minY<y && $0.maxY>y }
                    let options=edges.flatMap { [$0.minX-width-2,$0.maxX+2] }
                    let available=options.filter { left in
                        left>=3 && left+width<=size.width-3 && abs(left-ideal)<width &&
                        !edges.contains { left<$0.maxX && left+width>$0.minX }
                    }
                    guard let best=available.min(by:{ abs($0-ideal)<abs($1-ideal) }) else { continue }
                    x=best
                    box.origin.x=x
                }
                reserved.append(box.insetBy(dx:-3,dy:-1))
                if !fits {
                    let tag=Path(roundedRect:box,cornerRadius:3)
                    ctx.fill(tag,with:.color(cream))
                    ctx.stroke(tag,with:.color(active ? redInk : ochre),lineWidth:1)
                    ctx.fill(Path(CGRect(x:mid-1,y:53,width:2,height:6)),with:.color(redInk))
                }
                let initial=Path(CGRect(x:x+4,y:y-10,width:19,height:20))
                ctx.fill(initial,with:.color(blueInk))
                ctx.stroke(initial,with:.color(leaf),lineWidth:1.4)
                ctx.draw(Text(String(name.prefix(1))).font(script(16)).foregroundColor(leaf),at:CGPoint(x:x+13.5,y:y))
                ctx.draw(text,at:CGPoint(x:x+24,y:y),anchor:.leading)
                break
            }
        }
        var pointer=Path()
        pointer.move(to:CGPoint(x:center-6,y:17))
        pointer.addLine(to:CGPoint(x:center+6,y:17))
        pointer.addLine(to:CGPoint(x:center,y:26))
        pointer.closeSubpath()
        ctx.fill(pointer,with:.color(redInk))
    }
    func drag(_ x:Double) {
        let p=max(0,min(666.99,x))
        let y=1154+Int(p)
        var remaining=Int((p-roundedDown(p))*Double(y == 1752 ? 355 : 337+Civil.days(y,2).count))
        for m in 1...12 {
            let days=Civil.days(y,m)
            if remaining<days.count {
                choose(max(11541219,min(18200129,y*10000+m*100+days[remaining])))
                return
            }
            remaining-=days.count
        }
    }
    func roundedDown(_ x:Double)->Double { x.rounded(.down) }
    var body:some View {
        let p=Civil.position(day)
        VStack(spacing:0){
            Canvas { ctx,size in manuscript(&ctx,size) }
                .frame(width:430,height:141).clipped().contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged{ v in
                    if origin == nil { origin=p }
                    drag((origin ?? p)+Double(v.translation.width)/Self.scale * -1)
                }.onEnded{ _ in finish(); origin=nil })
            HStack(spacing:10){
                Vine()
                VStack(spacing:3){
                    Text(current?.name ?? "Regnal Rolls").font(script(14)).foregroundStyle(redInk)
                    if let k=current {
                        Text(Civil.show(k.start)+" – "+Civil.show(k.end)).font(script(12))
                    }
                }
                Vine().scaleEffect(x:-1,y:1)
            }.frame(height:44)
            ZStack(alignment:.leading){
                Capsule().fill(ink.opacity(0.2)).frame(height:7)
                ForEach(0..<7){ n in
                    Circle().fill(ochre).frame(width:5,height:5).offset(x:CGFloat(n)*69+5)
                }
                Capsule().fill(redInk.gradient).frame(width:30,height:14)
                    .overlay(Capsule().strokeBorder(metal,lineWidth:2)).offset(x:CGFloat(400*p/667))
            }.frame(width:430,height:24).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged{ v in
                    origin=p
                    drag((Double(v.location.x)-15)*667/400)
                }.onEnded{ _ in finish(); origin=nil })
        }
    }
}
struct Desk:View {
    @Environment(\.accessibilityReduceMotion) var reduce
    let c:PopupContext
    @ObservedObject var book=Archive.shared
    @State private var picker=""
    @State private var century=1300
    @State private var scrub:Int?
    var status:String { c.isPreview ? preview(c.previewState) : book.state }
    var item:Lookup? { c.isPreview ? (status.isEmpty ? Lookup(day:sampleDay(c.previewExample)) : nil) : book.item }
    var day:Int { scrub ?? item?.day ?? 11541219 }
    var span:Span? { scrub == nil ? item?.span : Rolls.matches(day).first }
    var reign:Reign? { Rolls.kings.first { k in k.name == span?.name && k.start<=day && day<=k.end } }
    func select(_ s:Span) { book.set(Lookup(day:s.start,choice:s.id)); picker="" }
    func change(_ y:Int,_ m:Int,_ d:Int) {
        let list=Civil.days(y,m)
        guard let value=list.first(where:{$0>=d}) ?? list.last else { return }
        book.set(Lookup(day:y*10000+m*100+value))
        picker=""
    }
    var body:some View {
        ZStack {
            blueInk
            ZStack {
            Vellum(fraction:Civil.position(day)/667)
            VStack(spacing:9){
                HStack(spacing:10){
                    Initial(letter:"R",size:37)
                    Text("Regnal Rolls").font(script(27)).foregroundStyle(redInk)
                    Spacer()
                    if book.undo != nil {
                        Button("Undo clear"){ book.set(book.undo) }
                    } else if item != nil {
                        Button("Clear"){ book.set(nil) }
                    }
                }.frame(height:48)
                if ["Opening","Unavailable","Unreadable"].contains(status) {
                    Spacer()
                    Initial(letter:"R",size:85)
                    Text(status=="Opening" ? "Opening the roll" : "The last lookup could not be read.").font(script(18))
                    if status != "Opening" {
                        Button("Try again"){ Task { await book.load() } }
                        if status=="Unreadable" { Button("Start a new lookup"){ book.state="" } }
                    }
                    Spacer()
                } else {
                    ZStack {
                    VStack(spacing:9){
                    HStack{
                        Button { picker="Monarch" } label:{ Text((reign?.name ?? "Choose monarch")+"  ▾").frame(maxWidth:.infinity) }
                        Button { picker="Regnal year" } label:{ Text("Year "+(span?.number ?? "—")+"  ▾").frame(width:107) }.disabled(reign==nil).opacity(reign==nil ? 0.5 : 1)
                    }.buttonStyle(Press(selected:true))
                    HStack {
                        Text("By date").font(script(14))
                        Spacer()
                        ForEach(["Day","Month","Year"],id:\.self){ field in
                            Button {
                                century=day/1000000*100
                                picker=field
                            } label:{
                                Text((item==nil && scrub==nil ? field : field=="Day" ? String(day%100) : field=="Month" ? Civil.months[day/100%100-1] : String(day/10000))+"  ▾").frame(width:76)
                            }
                        }
                    }
                    Rectangle().fill(ochre).frame(height:1)
                    result.frame(height:132)
                    HStack {
                        Text("1154")
                        Spacer()
                        Text("Drag the roll or slide across centuries")
                        Spacer()
                        Text("1820")
                    }.font(script(12)).foregroundStyle(redInk)
                    Strip(day:day,current:reign,choose:{ scrub=$0 },finish:{
                        if let scrub { book.set(Lookup(day:scrub)); self.scrub=nil }
                    })
                    Text("Years start 1 January  •  Julian through 2 Sep 1752").font(script(12))
                    }.opacity(picker.isEmpty ? 1 : 0).allowsHitTesting(picker.isEmpty)
                    if !picker.isEmpty { selection }
                    }
                }
            }.frame(width:430,height:544).buttonStyle(Press()).foregroundStyle(ink)
            }.modifier(Unroll(trigger:book.opening,instant:reduce || c.isPreview)).padding(9)
        }
    }
    @ViewBuilder var result:some View {
        VStack(spacing:5) {
            if status=="Unsaved" { Button("Unsaved · Retry"){ book.save() } }
            if let s=span {
                Text(s.title).font(script(24)).foregroundStyle(redInk)
                Text(s.range).font(script(19))
                Text("Regnal start  ·  "+Civil.show(reign?.start ?? 0)).font(script(13))
                if !s.note.isEmpty { Text(s.note).font(.custom("Georgia-Italic",size:14)).multilineTextAlignment(.center) }
                ForEach(Rolls.matches(day).filter{$0.id != s.id}){ alt in
                    Button("Also "+alt.title){ book.set(Lookup(day:day,choice:alt.id)) }
                }
            } else if item != nil || scrub != nil {
                Text("No regnal year").font(script(22)).foregroundStyle(redInk)
                Text("This date falls outside the recorded reigns.").font(script(14))
            } else {
                Text("Find a regnal year").font(script(23)).foregroundStyle(redInk)
                Text("Choose a monarch and year, pick a date,\nor drag the parchment below.").font(.custom("Georgia",size:17)).multilineTextAlignment(.center)
            }
        }
    }
    var selection:some View {
        VStack {
            HStack {
                Text(picker=="Regnal year" ? (reign?.name ?? "")+" · Regnal year" : picker).font(script(18))
                Spacer()
                Button("Back"){ picker="" }
            }
            if picker=="Year" {
                HStack {
                    Button("Earlier"){ century-=100 }.disabled(century<=1100)
                    Text(String(century)+"s").font(script(17))
                    Button("Later"){ century+=100 }.disabled(century>=1800)
                }
            }
            ScrollView {
                if picker=="Monarch" {
                    LazyVStack {
                        ForEach(Rolls.kings){ k in
                            Button { if let first=k.spans.first { select(first) } } label:{
                                HStack {
                                    Text(k.name)
                                    Spacer()
                                    Text(Civil.show(k.start))
                                }.frame(height:31)
                            }.buttonStyle(Press(selected:k.id==reign?.id))
                        }
                    }
                } else if picker=="Regnal year" {
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:6)){
                        ForEach(reign?.spans ?? []){ s in
                            Button { select(s) } label:{ Text(s.number).frame(maxWidth:.infinity) }.buttonStyle(Press(selected:s.id==span?.id))
                        }
                    }
                } else {
                    let y=day/10000
                    let m=day/100%100
                    let values=picker=="Year" ? Array(max(1154,century)...min(1820,century+99)) : picker=="Month" ? Array(1...12) : Civil.days(y,m)
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:picker=="Month" ? 3 : picker=="Year" ? 6 : 7)){
                        ForEach(values,id:\.self){ v in
                            Button {
                                change(picker=="Year" ? v : y,picker=="Month" ? v : m,picker=="Day" ? v : day%100)
                            } label:{
                                Text(picker=="Month" ? Civil.months[v-1] : String(v)).frame(maxWidth:.infinity)
                            }.buttonStyle(Press(selected:v==(picker=="Year" ? y : picker=="Month" ? m : day%100)))
                        }
                    }
                }
            }.id(century)
        }
    }
}

struct Vine:View {
    var body:some View {
        ZStack {
            Capsule().fill(ochre).frame(width:76,height:2)
            ForEach(0..<4){ i in
                ForEach([-1,1],id:\.self){ sign in
                    Ellipse().fill(i%2==0 ? metal : LinearGradient(colors:[blueInk,.teal],startPoint:.leading,endPoint:.trailing))
                        .frame(width:15,height:6).rotationEffect(.degrees(Double(sign)*42))
                        .offset(x:CGFloat(i*16-26),y:CGFloat(sign*6))
                }
            }
            ForEach(0..<6){ i in
                Ellipse().fill(redInk.gradient).frame(width:7,height:11).offset(y:-6).rotationEffect(.degrees(Double(i*60))).offset(x:37)
            }
            Circle().fill(metal).frame(width:9,height:9).offset(x:37)
        }.frame(width:96,height:32)
    }
}
