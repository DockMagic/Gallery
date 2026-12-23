import SwiftUI
import DockMagicKit

struct EpitaphMath: DockWidget {
    let id="epitaph-math", name="Epitaph Math", symbol="book.closed"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Census"] }
    var popupSizing:PopupSizing {
        let size=CGSize(width:600,height:652)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Notebook(c:c) }
}

private let paper=Color(red:0.965,green:0.925,blue:0.81)
private let ink=Color(red:0.16,green:0.21,blue:0.19)
private let moss=Color(red:0.29,green:0.38,blue:0.22)
private let lime=Color(red:0.81,green:0.88,blue:0.59)
private func sampleBook(_ example:String?)->Book {
    let r=Entry(census:example=="Census",day:"23",month:"11",year:"1898",years:"64",months:"2",days:"5",name:"Eliza Vale",source:example=="Census" ? "District 4, sheet 7" : "Hill churchyard, row 8")
    return Book(draft:r,latest:r,rows:[r,Entry(census:true,day:"6",month:"6",year:"1841",years:"39",name:"Arthur Vale",source:"Parish roll, page 12")])
}

private struct Slate:View {
    var tall=false
    var body:some View {
        Canvas { g,s in
            let w=s.width,h=s.height
            func shape(_ a:CGFloat)->Path {
                let rise=tall ? w*0.29 : min(h*0.28,w*0.14)
                return Path { p in
                    p.move(to:.init(x:a,y:h-a))
                    p.addLine(to:.init(x:a,y:rise+a))
                    p.addCurve(to:.init(x:w-a,y:rise+a),control1:.init(x:a,y:a-rise/3),control2:.init(x:w-a,y:a-rise/3))
                    p.addLine(to:.init(x:w-a,y:h-a))
                    p.closeSubpath()
                }
            }
            let outline=shape(1)
            g.fill(outline,with:.linearGradient(Gradient(colors:[Color(red:0.35,green:0.41,blue:0.41),Color(red:0.15,green:0.2,blue:0.22),ink]),startPoint:.zero,endPoint:.init(x:w*0.7,y:h)))
            g.stroke(outline,with:.color(paper.opacity(0.65)),lineWidth:1)
            g.clip(to:outline)
            var seed:UInt64=41
            func rand()->CGFloat {
                seed=seed &* 6364136223846793005 &+ 1
                return CGFloat(seed>>48)/65536
            }
            for _ in 0..<Int(w*h/10) {
                g.fill(Path(ellipseIn:CGRect(x:rand()*w,y:rand()*h,width:rand()*2+0.4,height:rand()+0.3)),with:.color(rand()>0.5 ? .white.opacity(0.12) : .black.opacity(0.18)))
            }
            if tall {
                for a:CGFloat in [6,9] { g.stroke(shape(a),with:.color(paper.opacity(0.42)),lineWidth:0.8) }
            }
            // Build connected cushions from dark undergrowth to a fine sunlit nap.
            let k=min(w,h)
            func cushion(_ x:CGFloat,_ y:CGFloat,_ rx:CGFloat,_ ry:CGFloat) {
                let cx=x*w,cy=y*h,a=rx*w,b=ry*k
                var patch=Path()
                for j in 0...72 {
                    let angle=CGFloat(j)*CGFloat.pi/36
                    let r=1+0.065*sin(angle*7)+0.06*cos(angle*5)+0.09*rand()
                    let point=CGPoint(x:cx+a*r*cos(angle),y:cy+b*r*sin(angle))
                    if j==0 { patch.move(to:point) } else { patch.addLine(to:point) }
                }
                patch.closeSubpath()
                let shades=Gradient(colors:[Color(red:0.68,green:0.72,blue:0.32),Color(red:0.4,green:0.5,blue:0.18),Color(red:0.19,green:0.29,blue:0.12),Color(red:0.09,green:0.15,blue:0.09)])
                g.fill(patch,with:.linearGradient(shades,startPoint:.init(x:cx-a*0.2,y:cy-b),endPoint:.init(x:cx+a*0.2,y:cy+b*0.68)))
                for i in 0..<3 {
                    var fibers=Path()
                    for _ in 0..<Int(a*b*0.48)+8 {
                        let u=rand()*2-1
                        let v=(rand()*1.6-1)*sqrt(1-u*u)
                        let point=CGPoint(x:cx+a*u,y:cy+b*v)
                        fibers.move(to:point)
                        fibers.addLine(to:.init(x:point.x+rand()-0.5,y:point.y-rand()*1.6))
                    }
                    g.stroke(fibers,with:.color([ink,lime,moss][i].opacity(0.32)),lineWidth:0.65)
                }
            }
            let low:CGFloat = h<40 ? 0.6 : 1
            cushion(0.5,1.02,0.56,0.065*low)
            cushion(0.08,0.995,0.17,0.125*low)
            cushion(0.02,0.94,0.078,0.14*low)
            cushion(0.19,0.995,0.09,0.077*low)
            cushion(0.93,1,0.145,0.097*low)
            cushion(0.995,0.97,0.076,0.14*low)
            let shoulder:CGFloat=tall ? 0.155 : 0.235
            cushion(0.014,shoulder,0.071,0.21*low)
            cushion(0.082,shoulder*0.61,0.075,0.105*low)
            cushion(0.15,shoulder*0.38,0.062,0.064*low)
            cushion(0.065,shoulder*0.98,0.043,0.086*low)
        }
    }
}
private struct Sprig:View {
    var body:some View {
        Canvas { g,s in
            g.translateBy(x:s.width/2,y:s.height*0.87)
            g.scaleBy(x:s.width/100,y:s.height/40)
            for _ in 0..<2 {
                var p=Path()
                p.move(to:.zero)
                p.addQuadCurve(to:.init(x:43,y:-25),control:.init(x:27,y:0))
                g.stroke(p,with:.color(lime),lineWidth:1.3)
                for i in 1...5 {
                    let x=CGFloat(i)*7
                    for side:CGFloat in [-1,1] {
                        var leaf=g
                        leaf.translateBy(x:x,y:-x*x/80)
                        leaf.rotate(by:.degrees(side<0 ? -76 : 14-Double(i)*4))
                        leaf.fill(Path(ellipseIn:CGRect(x:0,y:-2.4,width:13,height:4.8)),with:.color(lime))
                    }
                }
                g.scaleBy(x:-1,y:1)
            }
            g.fill(Path(ellipseIn:CGRect(x:-3,y:-16,width:6,height:6)),with:.color(paper))
        }
    }
}

private let graphite=Color(red:0.29,green:0.285,blue:0.28)
private let ruling=Color(red:0.34,green:0.51,blue:0.63).opacity(0.37)
private let margin=Color(red:0.68,green:0.24,blue:0.18)

private struct Leaf:View {
    var slip=false
    var body:some View {
        Canvas { g,s in
            let w=s.width,h=s.height
            let edge:CGFloat=slip ? w*0.1 : 23
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[Color(red:0.81,green:0.74,blue:0.60),paper,Color(red:1,green:0.975,blue:0.89)]),startPoint:.zero,endPoint:.init(x:w*0.24,y:0)))
            g.fill(Path(CGRect(x:edge,y:0,width:1,height:h)),with:.color(margin.opacity(0.56)))
            if slip {
                for y in [0.43,0.9] {
                    g.fill(Path(CGRect(x:0,y:h*y,width:w,height:1)),with:.color(ruling))
                }
            } else {
                for y in stride(from:CGFloat(18),to:h-4,by:36) {
                    g.fill(Path(ellipseIn:CGRect(x:7,y:y-3,width:6,height:6)),with:.color(ink))
                    g.fill(Path(roundedRect:CGRect(x:-4,y:y-1.6,width:15,height:3.2),cornerRadius:1.6),with:.linearGradient(Gradient(colors:[paper,graphite]),startPoint:.init(x:0,y:y-2),endPoint:.init(x:0,y:y+2)))
                }
            }
        }.shadow(color:ink.opacity(0.22),radius:2,y:2)
    }
}
private struct WideFace:View {
    let entry:Entry
    let date:Day
    let size:CGSize
    var body:some View {
        let h=size.height, w=size.width
        let name=entry.name.trimmingCharacters(in:.whitespacesAndNewlines)
        let factor=h/54
        HStack(spacing:3) {
            VStack(spacing:0) {
                Text(entry.census ? "Birth years" : "Born").font(.system(size:10*factor,weight:.semibold,design:.serif)).foregroundStyle(moss)
                    .frame(height:h*0.345)
                Text(name.isEmpty ? entry.kind : name).font(.custom("Noteworthy-Bold",size:13*factor)).foregroundStyle(graphite)
                    .lineLimit(1).minimumScaleFactor(0.81).frame(height:h*0.39)
            }.padding(.leading,w*0.04).padding(.trailing,2)
                .frame(width:w*0.46,height:h*0.81).background(Leaf(slip:true)).rotationEffect(.degrees(-4))
            ZStack {
                Slate()
                VStack(spacing:-1) {
                    Text(entry.census ? String(date.year-1)+" or" : date.short).font(.system(size:14*factor,weight:.medium))
                    Text(String(date.year)).font(.system(size:22*factor,weight:.bold,design:.serif))
                }.padding(.horizontal,4)
            }
        }.padding(.leading,3)
    }
}

private struct Face:View {
    let c:TileContext
    @ObservedObject var model=Ledger.shared
    var body:some View {
        let preview=c.isPreview
        let r=preview ? (c.previewState == .empty ? nil : sampleBook(c.previewExample).latest) : model.book.latest
        let failed=preview ? c.previewState == .failed : !model.fault.isEmpty
        let loading=preview ? c.previewState == .loading : !model.ready
        let d=(preview ? nil : model.frame) ?? r?.birth
        let census=r?.census == true
        let w=c.size.width,h=c.size.height
        let side=c.edge != .bottom
        let full=c.tier == .full
        let wide=full && !side && !loading && !failed && d != nil
        let status=failed ? "Retry" : loading ? "Loading" : "Add date"
        let year=d.map{census ? "\($0.year-1)–\($0.year)" : "\($0.year)"} ?? ""
        ZStack {
            if !wide { Slate() }
            if failed || loading || d == nil {
                VStack(spacing:1) {
                    if h>42 { Sprig().frame(width:min(44,w*0.62),height:min(18,h*0.27)) }
                    if full && !failed && !loading { Text("Birth date").font(.system(size:11)).foregroundStyle(lime) }
                    if w<48 {
                        Image(systemName:failed ? "exclamationmark.circle" : loading ? "hourglass" : "calendar.badge.plus").font(.system(size:14))
                    } else {
                        Text(status).font(.system(size:full ? 14 : 11,weight:.medium,design:.serif))
                    }
                }.padding(.top,h*0.08)
            } else if side && h<30 {
                VStack(spacing:-1) {
                    Text(census ? String((d?.year ?? 1)-1) : d?.short ?? "")
                        .font(.system(size:10,weight:.medium))
                    Text(String(d?.year ?? 0)).font(.system(size:11,weight:.bold))
                }.fontWidth(.condensed).frame(width:w-4,height:22)
            } else if side {
                VStack(spacing:0) {
                    if full { Text("Born").font(.system(size:11,weight:.semibold)).foregroundStyle(lime) }
                    if census && w<78 {
                        Text(String((d?.year ?? 1)-1)).font(.system(size:11,design:.serif))
                        Text(String(d?.year ?? 0)).font(.system(size:11,design:.serif))
                    } else {
                        if !census { Text(d?.short ?? "").font(.system(size:full ? 14 : 10,weight:.medium)) }
                        Text(year).font(.system(size:census ? 13 : full ? 21 : 13,weight:.bold,design:.serif))
                    }
                }.padding(.top,h*0.07)
            } else if wide,let r,let d {
                WideFace(entry:r,date:d,size:c.size)
            } else {
                VStack(spacing:0) {
                    if !census { Text(d?.short ?? "").font(.system(size:11,weight:.medium)) }
                    Text(year).font(.system(size:14,weight:.bold,design:.serif))
                }.padding(.horizontal,5)
            }
        }
        .foregroundStyle(paper).lineLimit(1).minimumScaleFactor(0.85)
        .opacity(c.isPressed ? 0.65 : 1).overlay(alignment:.bottom){ if c.isHovered { Capsule().fill(paper).frame(width:w*0.35,height:2) } }
        .overlay(alignment:.bottom){ if c.isPopupOpen { Capsule().fill(lime).frame(width:w*0.55,height:3) } }
        .tileValue(failed || loading || d == nil ? status : "Born " + (r?.result ?? ""))
        .task { if !preview { await model.load() } }
    }
}

private struct Notebook:View {
    let c:PopupContext
    @ObservedObject var model=Ledger.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var book:Book { c.isPreview ? (c.previewState == .empty ? Book() : sampleBook(c.previewExample)) : model.book }
    var draft:Entry { book.draft }
    func field(_ title:String,_ path:WritableKeyPath<Entry,String>,_ hint:String="")->some View {
        VStack(alignment:.leading,spacing:3) {
            Text(title).font(.system(size:12,weight:.medium))
            TextField(hint,text:Binding(get:{draft[keyPath:path]},set:{ value in
                model.notice=""
                model.book.draft[keyPath:path]=value
            })).textFieldStyle(.plain).font(.custom("Noteworthy-Bold",size:15))
                .padding(.horizontal,6).frame(height:26).foregroundStyle(graphite)
                .overlay(alignment:.bottom){ Rectangle().fill(ruling).frame(height:1) }
                .accessibilityLabel(title)
        }.frame(maxWidth:.infinity)
    }
    func action(_ title:String,_ primary:Bool=false,_ run:@escaping ()->Void)->some View {
        Button(action:run) {
            Text(title).font(.system(size:13,weight:.semibold)).frame(maxWidth:.infinity,minHeight:30)
                .foregroundStyle(primary ? paper : ink).background(primary ? moss : ink.opacity(0.1),in:RoundedRectangle(cornerRadius:6))
        }.buttonStyle(.plain)
    }
    var stone:some View {
        let r=book.latest
        let d=(c.isPreview ? nil : model.frame) ?? r?.birth
        return ZStack {
            Slate(tall:true)
            VStack(spacing:5) {
                Sprig().frame(width:89,height:36)
                Text(r?.census == true ? "POSSIBLE BIRTH" : "LIKELY BIRTH").tracking(2).font(.system(size:11,weight:.bold)).foregroundStyle(lime)
                if let d {
                    if r?.census == true {
                        Text(verbatim:"\(d.year-1)\nor\n\(d.year)").multilineTextAlignment(.center).font(.custom("Georgia",size:27))
                    } else {
                        Text(d.short).font(.custom("Georgia",size:24))
                        Text(String(d.year)).font(.custom("Georgia-Bold",size:40))
                        Text(d.weekday).font(.custom("Georgia-Italic",size:17))
                    }
                } else {
                    Text("Enter a date\nand age").multilineTextAlignment(.center).font(.custom("Georgia",size:21)).frame(height:98)
                }
                Text("◆").foregroundStyle(lime)
                Text((r ?? draft).census ? "The birthday may fall before or after the census." : "Stonemasons counted differently. Allow a few days either way.")
                    .font(.system(size:12)).multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true).frame(width:153)
            }.foregroundStyle(paper).padding(.bottom,4)
        }.frame(width:199,height:298)
    }
    var form:some View {
        VStack(spacing:9) {
            HStack(spacing:3) {
                ForEach([false,true],id:\.self) { census in
                    action(census ? "Census" : "Headstone",draft.census==census) {
                        model.book.draft.census=census
                        model.notice=""
                    }
                }
            }
            HStack {
                field(draft.census ? "Census day" : "Death day",\.day,"DD")
                field("Month",\.month,"MM")
                field("Year",\.year,"YYYY")
            }
            HStack {
                field("Age in years",\.years,"Years")
                if !draft.census { field("Months",\.months,"0"); field("Days",\.days,"0") }
            }
            field("Ancestor",\.name,"Name for the list")
            field("Source",\.source,"Where you found the record")
            HStack {
                action("Calculate",true){ model.calculate(reduce) }.keyboardShortcut(.return,modifiers:[])
                action("Add to list"){ model.add(reduce) }
                    .disabled(!draft.valid || !draft.named || book.rows.contains(draft))
                    .opacity(draft.valid && draft.named && !book.rows.contains(draft) ? 1 : 0.5)
            }
        }
    }
    func line(_ left:String,_ middle:String,_ right:String)->some View {
        HStack(spacing:8) {
            Text(left).frame(width:142,alignment:.leading)
            Text(middle).frame(width:130,alignment:.leading)
            Image(systemName:"arrow.right").font(.system(size:12))
            Text(right).bold()
            Spacer(minLength:0)
        }.lineLimit(1).frame(height:25).overlay(alignment:.bottom){ Rectangle().fill(ruling).frame(height:0.8) }
    }
    var working:some View {
        VStack(spacing:0) {
            if let r=book.latest,let start=r.event,let steps=r.steps,r.valid {
                let age=String(Entry.number(r.years) ?? 0)
                if r.census {
                    line("Census year",String(start.year)+" − "+age,String(steps.years.year))
                    line("Birthday passed","This year",String(steps.years.year))
                    line("Birthday ahead","One year earlier",String(steps.years.year-1))
                } else {
                    line(start.label,"− "+age+(age=="1" ? " year" : " years"),steps.years.label)
                    let m=Entry.number(r.months) ?? 0
                    let d=Entry.number(r.days) ?? 0
                    line(steps.years.label,"− "+String(m)+(m==1 ? " month" : " months"),steps.months.label)
                    line(steps.months.label,"− "+String(d)+(d==1 ? " day" : " days"),steps.days.label)
                }
            } else {
                line("Record date",draft.census ? "− age in years" : "− years",draft.census ? "Later birth year" : "First date")
                line(draft.census ? "Birthday passed" : "First date",draft.census ? "Use" : "− months",draft.census ? "Later birth year" : "Second date")
                line(draft.census ? "Birthday ahead" : "Second date",draft.census ? "Go back" : "− days",draft.census ? "One more year" : "Likely birth date")
            }
        }.font(.custom("Noteworthy-Bold",size:15)).foregroundStyle(graphite)
        .padding(.leading,36).padding(.trailing,10).padding(.vertical,6).background(Leaf())
    }
    func opening(_ fail:Bool)->some View {
        HStack(spacing:18) {
            ZStack {
                Slate(tall:true)
                VStack(spacing:20) {
                    Sprig().frame(width:96,height:40)
                    Image(systemName:fail ? "book.closed" : "book").font(.system(size:50,weight:.light))
                    Text("Family records").font(.custom("Georgia-Italic",size:19))
                }.foregroundStyle(paper)
            }.frame(width:199,height:298)
            VStack(alignment:.leading,spacing:18) {
                Text(fail ? "Notebook unavailable" : "Opening the notebook").font(.custom("Georgia-Bold",size:19))
                Text(fail ? "Your original records are untouched. Try opening the notebook again." : "Reading your saved entries and latest calculation on this Mac.").font(.custom("Noteworthy-Bold",size:17)).foregroundStyle(graphite).fixedSize(horizontal:false,vertical:true)
                if fail { action("Retry",true){ Task { await model.load() } } }
                else { Image(systemName:"hourglass").foregroundStyle(moss).font(.title2) }
            }.padding(.leading,40).padding(.trailing,16).frame(maxWidth:.infinity,minHeight:268,alignment:.leading).background(Leaf())
        }
    }
    var list:some View {
        VStack(spacing:4) {
            HStack {
                Text("Ancestors · \(book.rows.count)").font(.custom("Georgia-Bold",size:16))
                Spacer()
                Button { Task { await model.export() } } label:{
                    Label("Export CSV",systemImage:"square.and.arrow.up").frame(height:24)
                }.buttonStyle(.plain).disabled(book.rows.isEmpty).opacity(book.rows.isEmpty ? 0.5 : 1)
            }
            Divider()
            if book.rows.isEmpty {
                Text("Add a name and source to keep your first calculation here.").font(.custom("Georgia-Italic",size:14)).frame(height:58)
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(book.rows.indices,id:\.self) { i in
                            let row=book.rows[i]
                            HStack {
                                VStack(alignment:.leading,spacing:2) {
                                    Text(row.name).font(.custom("Noteworthy-Bold",size:14))
                                    Text(row.source).font(.custom("Noteworthy-Light",size:13))
                                }.lineLimit(1).help(row.name+" — "+row.source)
                                Spacer()
                                VStack(alignment:.trailing,spacing:2) {
                                    Text(row.result).font(.custom("Noteworthy-Bold",size:14))
                                    Text(row.kind+" · "+(row.event?.label ?? "")).font(.system(size:11))
                                }.fixedSize()
                            }.foregroundStyle(graphite).frame(height:46).overlay(alignment:.bottom){ Rectangle().fill(ruling).frame(height:1) }
                        }
                    }
                }
            }
        }
    }
    var body:some View {
        let fail=c.isPreview ? c.previewState == .failed : !model.fault.isEmpty
        let ready=c.isPreview ? c.previewState != .loading && !fail : model.ready
        VStack(spacing:7) {
            HStack {
                Text("Epitaph Math").font(.custom("Georgia-Bold",size:24))
                Spacer()
                Image(systemName:"pencil")
                Text("Birth estimates").font(.custom("Noteworthy-Bold",size:15))
            }
            if ready {
                HStack(spacing:16){
                    stone
                    form.padding(.leading,34).padding(.trailing,12).padding(.vertical,10).background(Leaf())
                }
                HStack {
                    Text(fail ? model.fault : !model.notice.isEmpty ? model.notice : book.rows.contains(draft) ? "Already in the notebook." : draft.census ? "Use the age at the last birthday." : "Subtract years, then months, then days. Blank months and days count as zero.")
                        .font(.system(size:12)).foregroundStyle(fail || !model.notice.isEmpty ? Color(red:0.53,green:0.22,blue:0.12) : ink)
                    Spacer()
                    if fail { Button("Retry"){model.persist()} }
                }.frame(height:25)
                working
                list.padding(.leading,36).padding(.trailing,12).padding(.vertical,6).frame(maxHeight:.infinity,alignment:.top).background(Leaf())
            } else {
                Spacer()
                opening(fail)
                Spacer()
            }
        }.padding(18).frame(width:600,height:652)
        .background(LinearGradient(colors:[paper,paper.opacity(0.95),paper],startPoint:.leading,endPoint:.trailing))
        .foregroundStyle(ink).environment(\.colorScheme,.light)
        .task { if !c.isPreview { await model.load() } }
    }
}
