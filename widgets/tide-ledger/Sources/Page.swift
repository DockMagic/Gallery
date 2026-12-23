import SwiftUI
import DockMagicKit

struct Chart:View {
    let s:Snapshot
    var body:some View {
        Canvas {ctx,size in
            let book=s.b,start=book.today(s.now),ticks=book.turns
            let left=55.0, right=size.width-1, top=20.0, bottom=size.height-24
            let width=right-left
            let scale=ChartScale(book)
            func x(_ date:Date)->Double {left+width*date.timeIntervalSince(start)/604800}
            func y(_ m:Double)->Double {bottom-(bottom-top)*scale.fraction(m)}
            func rule(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ weight:Double=0.7,_ dash:[CGFloat]=[]) {
                var p=Path()
                p.move(to:a);p.addLine(to:b)
                ctx.stroke(p,with:.color(color),style:StrokeStyle(lineWidth:weight,dash:dash))
            }
            for i in 0..<7 {
                let day=start.addingTimeInterval(Double(i)*86400)
                let w=width/7,a=x(day)
                for (hour,hours) in [(0,6),(20,4)] {
                    let r=CGRect(x:a+w*Double(hour)/24,y:top-6,width:w*Double(hours)/24,height:bottom-top+12)
                    ctx.fill(Path(r),with:.color(ink.opacity(0.095)))
                }
                rule(.init(x:a,y:top-6),.init(x:a,y:bottom+6),ink.opacity(0.34))
                ctx.draw(Text(dayFace.string(from:day)).font(serif(11)).foregroundColor(ink),at:CGPoint(x:a+w/2,y:size.height-8))
            }
            for i in 0...4 {
                let v=scale.low+Double(i)*scale.step, h=y(v*book.factor)
                rule(.init(x:left,y:h),.init(x:right,y:h),ink.opacity(0.26))
                ctx.draw(Text(number(v)+" "+book.unit).font(.system(size:10,weight:.medium)).foregroundColor(ink),at:.init(x:left-5,y:h),anchor:.trailing)
            }
            if let limit=book.threshold {
                rule(.init(x:left,y:y(limit)),.init(x:right,y:y(limit)),redInk.opacity(0.85),1.3,[5,3])
            }
            let now=x(book.wallTime(s.now))
            rule(.init(x:now,y:13),.init(x:now,y:bottom+6),redInk,1.3)
            ctx.draw(Text("Now").font(serif(11)).foregroundColor(redInk),at:.init(x:max(left+12,now),y:6))
            ctx.clip(to:Path(CGRect(x:left,y:top-7,width:width,height:bottom-top+14)))
            var p=Path()
            if let a=ticks.first {p.move(to:.init(x:x(a.local),y:y(a.m)))}
            for (a,b) in zip(ticks,ticks.dropFirst()){
                let u=x(a.local),v=x(b.local),dx=(v-u)*0.4
                p.addCurve(to:.init(x:v,y:y(b.m)),control1:.init(x:u+dx,y:y(a.m)),control2:.init(x:v-dx,y:y(b.m)))
            }
            ctx.stroke(p,with:.color(sea),lineWidth:2)
            for t in ticks {
                let win=t.window(book.threshold ?? -100)
                let radius=win ? 5.8 : 3.1
                let dot=Path(ellipseIn:CGRect(x:x(t.local)-radius,y:y(t.m)-radius,width:2*radius,height:2*radius))
                ctx.fill(dot,with:.color(win ? gold:paper))
                ctx.stroke(dot,with:.color(win ? redInk:sea),lineWidth:1.5)
            }
        }
    }
}
struct Page:View {
    let c:PopupContext
    @ObservedObject var model=Ledger.shared
    @State private var wake = Date()
    var body:some View {
        let now = max(wake, Date())
        let deadline = c.isPreview ? nil : model.book.chartChange(now)
        content(Snapshot(model.book,now,model.busy,model.message,c.isPreview,c.previewState,c.previewExample))
            .task(id: deadline) {
                guard let deadline else {return}
                do { try await Task.sleep(for: .seconds(max(0,deadline.timeIntervalSinceNow))) } catch {return}
                wake = Date()
            }
    }
    func field(_ key:WritableKeyPath<Book,String>,_ value:String,_ prompt:String)->some View {
        TextField(prompt,text:Binding(get:{value},set:{input in
            model.book[keyPath:key]=String(input.prefix(128))
            model.save()
        })).textFieldStyle(.plain).padding(4).background(.white.opacity(0.7)).border(ink.opacity(0.4))
    }
    func content(_ s:Snapshot)->some View {
        let b=s.b
        let name=ports.first{$0.0==b.id}?.1 ?? "Station"
        let start=b.today(s.now)
        let active=b.next(s.now) != nil
        return VStack(spacing:6) {
            HStack {
                Harbour(level:0.28).frame(width:52,height:43).clipShape(RoundedRectangle(cornerRadius:5))
                Text("Tide Ledger").font(serif(29))
                Spacer()
                VStack(alignment:.trailing,spacing:3){
                    Text(b.id.isEmpty ? "COASTAL TIDE TABLES":"\(name)  ·  \(b.id)").font(serif(16))
                    Text((active ? fmt("MMMM yyyy").string(from:start)+"   /   ":"")+"Station time  ·  MLLW").font(.system(size:12,weight:.medium))
                }
            }
            Rectangle().frame(height:2)
            HStack(spacing:8){
                Menu("NOAA stations"){
                    ForEach(ports,id:\.0){ item in
                        Button("\(item.1) · \(item.0)"){model.choose(item.0)}
                    }
                }.frame(width:138)
                field(\.draft,b.draft,"Station no.").frame(width:100).onSubmit{model.choose(model.book.draft)}
                Button(s.busy ? "Loading":b.id==b.draft && !b.id.isEmpty ? "Refresh":"Show"){
                    if s.error.hasPrefix("Could not read"){Task{await model.start()}}
                    else {model.choose(model.book.draft)}
                }.buttonStyle(.plain).frame(width:70,height:24).background(ink,in:RoundedRectangle(cornerRadius:5)).foregroundStyle(paper)
                Spacer()
                Text("Low below").font(serif(13))
                field(\.limit,b.limit,"Height").frame(width:68)
                Picker("Units",selection:Binding(get:{b.feet},set:{v in
                    if v != model.book.feet {model.book.switchUnits();model.save()}
                })){
                    Text("ft").tag(true)
                    Text("m").tag(false)
                }.labelsHidden().pickerStyle(.segmented).frame(width:76)
            }.disabled(s.busy || (!c.isPreview && !model.loaded && s.error.isEmpty))
            HStack {
                if !s.error.isEmpty {Text(s.error).foregroundStyle(redInk)}
                else if s.busy {Text("Fetching station predictions…")}
                else if let t=b.next(s.now) {Text("\(t.trend)   /   Next \(t.kind.lowercased())   \(t.time)   ·   \(b.height(t)) \(b.unit)")}
                else {Text(b.id.isEmpty ? "Choose a station or enter its seven-digit number.":"Refresh for this week’s tides.")}
                Spacer()
                if let d=b.fetched {Text("Saved "+fmt("MMM d HH:mm").string(from:d)+" GMT").font(.system(size:11))}
            }.font(.system(size:13,weight:.semibold)).frame(height:19)
            if active {
                Chart(s:s).frame(height:140)
                Rectangle().frame(height:1)
                ScrollView(.horizontal,showsIndicators:true){
                    VStack(spacing:0){
                        ForEach(0..<7,id:\.self){i in
                            let d=start.addingTimeInterval(Double(i)*86400)
                            row(b,d,i)
                            Rectangle().fill(ink.opacity(0.25)).frame(height:1)
                        }
                    }
                }.frame(height:254)
            } else {
                Spacer()
                Harbour(level:0.25).frame(width:126,height:94).clipShape(RoundedRectangle(cornerRadius:8))
                Text(s.busy ? "Preparing the tide table":s.error.isEmpty && b.id.isEmpty ? "Choose your harbour":"Tide table unavailable").font(serif(22))
                Text(s.busy ? "Looking up seven days of highs and lows.":s.error.isEmpty && b.id.isEmpty ? "Start with NOAA stations above, or type a number and press Show.":"Check your connection and station number, then try again.")
                Spacer()
            }
            Spacer(minLength:0)
            HStack {
                if let limit=b.threshold {
                    Text("Possible beach window").padding(.horizontal,5).background(gold)
                    Text("Low below \(number(limit/b.factor)) \(b.unit) from 06:00 to 20:00").lineLimit(1)
                } else {Text("Enter a height within ±50 m or its equivalent to highlight lows.").foregroundStyle(redInk)}
                Spacer()
            }.font(serif(13))
            Text("Actual water levels may differ from predictions. Check local shellfish closures before harvesting.").font(.system(size:12,weight:.medium)).frame(maxWidth:.infinity,alignment:.leading)
        }.padding(18).frame(width:620,height:606).font(.system(size:13)).monospacedDigit().foregroundStyle(ink).background(paper).environment(\.colorScheme,.light)
    }
    func row(_ b:Book,_ d:Date,_ i:Int)->some View {
        let tides=b.turns.filter{ (0..<86400).contains($0.local.timeIntervalSince(d)) }
        return HStack(spacing:0) {
            Text(i==0 ? "Today":dayFace.string(from:d)).font(serif(14)).foregroundStyle(i==0 ? redInk:ink).frame(width:72,alignment:.leading)
            ForEach(tides,id:\.utc){ t in
                let win=t.window(b.threshold ?? -100)
                VStack(spacing:0) {
                    HStack(spacing:4){
                        Text(t.kind).foregroundStyle(win ? ink:t.high ? ink:sea)
                        Text(t.time)
                    }.font(.system(size:13,weight:.bold))
                    Text("\(b.height(t)) \(b.unit)").font(.system(size:12,weight:.medium))
                }.frame(width:110,height:32).background(win ? gold:Color.clear,in:RoundedRectangle(cornerRadius:4)).frame(width:128)
            }
            if tides.isEmpty {Text("No predictions")}
        }.frame(minWidth:584,alignment:.leading).frame(height:34)
    }
}
