
import SwiftUI
import DockMagicKit

struct Stamp:ButtonStyle {
    var primary=false
    func makeBody(configuration c:Configuration)->some View {
        c.label.font(.system(size:13,weight:.bold,design:.rounded))
            .padding(.horizontal,10).frame(minHeight:primary ? 35:26)
            .foregroundStyle(primary ? paper:ink)
            .background(RoundedRectangle(cornerRadius:6).fill(primary ? ink:glint.opacity(0.75))
                .shadow(color:bronze.opacity(0.35),radius:0,y:c.isPressed ? 0:2))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(bronze.opacity(0.45)))
            .opacity(c.isPressed ? 0.68:1)
    }
}
struct Plot:View {
    let rows:[Trial]
    var body:some View {
        let fit=Fit(rows)
        VStack(spacing:5){
            HStack {
                Text("Period² (s²)").bold()
                Spacer()
                if let f=fit {
                    Text("Slope \(fmt(f.slope)) s²/m").monospacedDigit()
                    Text(f.gravity.map{"Fit gravity \(fmt($0)) m/s²"} ?? "Need a positive slope").bold().foregroundStyle(red)
                }else{Text("Use two different lengths for a fit.")}
            }
            Canvas {g,s in
                let w=s.width-78,h=s.height-26
                let horizontal = PlotAxis(rows.map(\.m).max() ?? 1)
                let vertical = PlotAxis(rows.map(\.squared).max() ?? 4)
                let xmax = horizontal.maximum, ymax = vertical.maximum
                func point(_ x:Double,_ y:Double)->CGPoint{.init(x:54+w*x/xmax,y:8+h*(1-y/ymax))}
                func line(_ a:CGPoint,_ b:CGPoint,_ color:Color,_ width:Double){
                    var p=Path();p.move(to:a);p.addLine(to:b)
                    g.stroke(p,with:.color(color),lineWidth:width)
                }
                func label(_ value:String,_ p:CGPoint,_ anchor:UnitPoint){
                    g.draw(Text(value).font(.system(size:11,weight:.medium)).foregroundColor(ink),at:p,anchor:anchor)
                }
                for i in 0...vertical.count {
                    let y = vertical.step * Double(i)
                    let a = point(0,y)
                    line(a,point(xmax,y),i==0 ? ink:ink.opacity(0.18),i==0 ? 1.5:0.8)
                    label(vertical.label(i),.init(x:49,y:a.y),.trailing)
                }
                for i in 0...horizontal.count {
                    let x = horizontal.step * Double(i)
                    let b = point(x,0)
                    line(b,point(x,ymax),i==0 ? ink:ink.opacity(0.18),i==0 ? 1.5:0.8)
                    label(horizontal.label(i),.init(x:b.x,y:b.y+10),.center)
                }
                if let f=fit,let first=rows.first {
                    let mid=rows.reduce(0){$0+$1.m}/Double(rows.count)
                    let mean=rows.reduce(0){$0+$1.squared}/Double(rows.count)
                    if f.slope==0 {line(point(0,first.squared),point(xmax,first.squared),red,2)}
                    else {
                        func edge(_ y:Double)->CGPoint{
                            let x=mid+(y-mean)/f.slope
                            if x<0{return point(0,f.intercept)}
                            if x>xmax{return point(xmax,f.intercept+xmax*f.slope)}
                            return point(x,y)
                        }
                        line(edge(0),edge(ymax),red,2)
                    }
                }
                for row in rows {
                    let p=point(row.m,row.squared)
                    let dot=Path(ellipseIn:CGRect(x:p.x-4.5,y:p.y-4.5,width:9,height:9))
                    g.fill(dot,with:.color(gold));g.stroke(dot,with:.color(ink),lineWidth:1.5)
                }
            }.frame(minHeight:206)
            Text("Length (m)").bold()
        }.font(.system(size:12))
    }
}
struct Notebook:View {
    let c:PopupContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var lab=Lab.shared
    @State var deleting:UUID?
    var b:Book {lab.display(c.isPreview,c.previewState,c.previewExample)}
    func field(_ name:String,_ key:WritableKeyPath<Book,String>,_ value:String)->some View{
        VStack(alignment:.leading,spacing:3){
            Text(name).font(.system(size:12,weight:.semibold))
            TextField("",text:Binding(get:{value},set:{
                lab.book[keyPath:key] = String($0.prefix(256))
                lab.notice = ""
                if key == \Book.length { lab.previewLength(reduceMotion: reduceMotion) }
            }))
                .accessibilityLabel(name).textFieldStyle(.plain).font(.system(size:18,weight:.medium,design:.serif))
                .padding(6).background(.white.opacity(0.65)).overlay(alignment:.bottom){Rectangle().fill(red).frame(height:1.5)}
        }
    }
    @ViewBuilder func controls(_ book:Book)->some View{
        if book.edit != nil {
            Text("Correct trial").bold()
            HStack {field("Length (cm)",\.correction,book.correction);field("Ten swings (s)",\.duration,book.duration)}
            HStack {
                Button("Save changes"){if !lab.book.revise(){lab.notice="Use 1–1000 cm and 0.1–600 s."}}.buttonStyle(Stamp(primary:true))
                Button("Cancel"){lab.book.edit=nil;lab.notice=""}
            }
        }else if book.start != nil {
            let length = fmt(book.cm ?? 0)
            if reduceMotion {
                Text("\(length) cm   ·   Timing").bold()
            } else {
                DMAnimation(c, fps: 1) { _ in
                    let seconds = max(0, book.elapsed(Date())).rounded(.down)
                    Text("\(length) cm   ·   \(seconds.formatted()) s elapsed").bold().monospacedDigit()
                }
            }
            Text("Count each return to the starting side.")
            HStack {
                Button("Stop after 10 swings"){lab.tap()}.buttonStyle(Stamp(primary:true))
                Button("Cancel"){lab.tap(cancel:true)}
            }
        }else{
            Text("Measure from pivot to centre of bob.")
            HStack(alignment:.bottom,spacing:12){
                field("Length (cm)",\.length,book.length)
                Button("Start timing"){lab.tap()}.buttonStyle(Stamp(primary:true)).disabled(book.cm==nil).opacity(book.cm==nil ? 0.52:1)
            }
            Text(book.cm==nil && !book.length.isEmpty ? "Enter 1–1000 cm without grouping.":"Tap again after ten full swings.").foregroundStyle(red)
        }
        if !lab.notice.isEmpty {Text(lab.notice).foregroundStyle(red)}
    }
    func cells(_ values:[String])->some View{
        HStack(spacing:2){
            ForEach(values.indices,id:\.self){i in
                Text(values[i]).frame(width:[60,70,62,61,73,67][i]).lineLimit(1).minimumScaleFactor(0.78)
            }
        }
    }
    func table(_ book:Book)->some View {
        VStack(spacing:5){
            HStack{
                Text("Trials · \(book.rows.count)").font(.system(size:18,weight:.bold,design:.serif))
                Spacer()
                Text("Difference from 9.81 m/s²").font(.caption)
                Button("Copy CSV"){Task {do{try await DM.copy(book.csv);lab.notice="CSV copied."}catch{lab.notice="Copy failed. Try again."}}}.disabled(book.rows.isEmpty)
            }
            cells(["cm","10 × T (s)","T (s)","T² (s²)","g (m/s²)","Diff. %"]).bold().frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,5).background(ink).foregroundStyle(paper)
            if book.rows.isEmpty {
                VStack(spacing:7){
                    Text("Your first trial starts above.").font(.system(size:17,weight:.semibold,design:.serif))
                    Text("Try several lengths and compare the points below.")
                }.frame(maxHeight:.infinity)
            }else{
                ScrollView {
                    LazyVStack(spacing:2){
                        ForEach(book.rows.reversed()){r in
                            HStack(spacing:10){
                                cells([r.cm,r.seconds,r.period,r.squared,r.g,r.error].map(fmt))
                                Spacer(minLength:0)
                                if deleting==r.id {
                                    Button("Delete"){lab.book.rows.removeAll{$0.id==r.id};deleting=nil;lab.notice=""}.foregroundStyle(red)
                                    Button("Keep"){deleting=nil}
                                }else{
                                    Button("Edit"){
                                        deleting=nil;lab.notice=""
                                        lab.book.beginEdit(r)
                                    }
                                    Button("Remove"){deleting=r.id}.foregroundStyle(red)
                                }
                            }.buttonStyle(.plain).font(.system(size:12,weight:.medium)).monospacedDigit().padding(.trailing,6)
                            .frame(height:27).background(r.id==book.rows.last?.id ? gold.opacity(0.24):paper.opacity(0.7))
                            .disabled(book.edit != nil || book.start != nil)
                        }
                    }
                }
            }
        }.frame(height:178)
    }
    var body:some View {
        let book=b
        let bad=c.isPreview ? c.previewState == .failed:lab.failed
        let wait=c.isPreview ? c.previewState == .loading:!lab.ready
        VStack(spacing:10){
            HStack {
                Text("Swing Lab").font(.system(size:28,weight:.bold,design:.serif))
                Spacer()
                if lab.unsaved {Button("Unsaved · Retry"){lab.save()}.foregroundStyle(red)}
                else {Text("T = time ÷ 10     ·     g = 4π²L / T²").font(.system(size:15,weight:.medium,design:.serif))}
            }
            Rectangle().fill(red).frame(height:1.5)
            if bad || wait {
                Spacer()
                Pendulum(cm:100).frame(height:245)
                Text(bad ? "Couldn’t read the notebook. Saved data is untouched.":"Opening your notebook…").bold()
                if bad {Button("Try again"){lab.load()}}
                Spacer()
            }else{
                HStack(spacing:20){
                    Group{
                        if !c.isPreview, !reduceMotion, let swing = lab.demonstration {
                            DMAnimation(c,fps:30){_ in Pendulum(cm:swing.cm,angle:swing.angle(Date()))}
                        }else if !c.isPreview,!reduceMotion,let run=lab.moving {
                            DMAnimation(c,fps:30){_ in Pendulum(cm:run.cm ?? 100,angle:run.angle(Date()))}
                        }else{Pendulum(cm:book.cm ?? book.rows.last?.cm ?? 100,angle:book.start==nil || reduceMotion ? 0:0.46)}
                    }.frame(width:182,height:134)
                    VStack(alignment:.leading,spacing:7){controls(book)}.frame(maxWidth:.infinity,alignment:.leading)
                }.frame(height:140)
                table(book)
                Plot(rows:book.rows)
            }
        }.font(.system(size:13)).foregroundStyle(ink).buttonStyle(Stamp()).tint(red)
        .padding(18).frame(width:560,height:660).background(Page(step:16)).environment(\.colorScheme,.light)
    }
}

