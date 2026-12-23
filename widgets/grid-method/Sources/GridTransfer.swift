import DockMagicKit
import SwiftUI

let ink=Color(red:0.09,green:0.21,blue:0.23)
let red=Color(red:0.72,green:0.15,blue:0.11)
let paper=Color(red:1,green:0.97,blue:0.88)
let kraft=Color(red:0.88,green:0.82,blue:0.71)
struct GridTransfer: DockWidget {
    let id="grid-transfer",name="Grid Transfer",symbol="square.grid.3x3"
    var handlesGlyphTier:Bool{true}
    var tileChrome:TileChrome{.fullBleed}
    var tileWidth:TileWidth{.extraWide}
    var popupSizing:PopupSizing{let s=CGSize(width:720,height:530);return PopupSizing(preferred:s,min:s,max:s)}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["Upside down"]}
    func tile(_ c:TileContext)->some View{MainActor.assumeIsolated {Face(c:c,m:c.isPreview ? sample(c.previewState,c.previewExample):Studio.live)}}
    func popup(_ c:PopupContext)->some View{MainActor.assumeIsolated {Desk(m:c.isPreview ? sample(c.previewState,c.previewExample):Studio.live)}}
    @MainActor func sample(_ state:PreviewState?,_ example:String?)->Studio{
        let m=Studio(preview:true)
        m.busy=state == .loading
        if state == .failed {m.error="Couldn’t open the saved print.";m.blocked=true}
        else if state != .empty && !m.busy {
            m.sheet.file="sample";m.sheet.done=[0,1,2,6,7,12,13,18]
            if example != nil {m.sheet.focus=9;m.sheet.inverted=true}
        }
        return m
    }
}
struct Tape:View{
    var body:some View{
        Rectangle().fill(LinearGradient(colors:[.white.opacity(0.75),Color.yellow.opacity(0.24),.white.opacity(0.6)],startPoint:.top,endPoint:.bottom))
        .background(Color(red:0.92,green:0.76,blue:0.44).opacity(0.65))
        .overlay(Canvas{ctx,s in
            for x in stride(from:0,to:s.width,by:3){ctx.fill(Path(CGRect(x:x,y:0,width:1,height:s.height)),with:.color(.white.opacity(0.18)))}
        }).shadow(color:.black.opacity(0.22),radius:0.7,y:1)
    }
}
struct PrintArt:View{
    let photo:NSImage?
    let example:Bool
    var body:some View{
        GeometryReader{geo in
            let w=geo.size.width,h=geo.size.height
            if let im=photo{
                Image(nsImage:im).resizable().aspectRatio(contentMode:.fill).frame(width:w,height:h)
            }else if example{
                Canvas{ctx,_ in
                    ctx.scaleBy(x:w/600,y:h/450)
                    ctx.fill(Path(CGRect(x:0,y:0,width:600,height:450)),with:.linearGradient(Gradient(colors:[Color(red:0.29,green:0.62,blue:0.67),paper,.orange]),startPoint:.zero,endPoint:CGPoint(x:0,y:350)))
                    ctx.fill(Path(ellipseIn:CGRect(x:362,y:53,width:138,height:138)),with:.color(Color(red:1,green:0.58,blue:0.24)))
                    func ridge(_ points:[CGPoint],_ color:Color){
                        var p=Path();p.addLines(points+[CGPoint(x:600,y:450),CGPoint(x:0,y:450)]);p.closeSubpath();ctx.fill(p,with:.color(color))
                    }
                    for k in 0..<4{
                        var pts=[CGPoint]()
                        for i in 0...150{
                            let x=Double(i*4),t=x/63+Double(k)*2
                            let base:Double=199+Double(k)*58+sin(t)*45
                            let y:Double=base+sin(t*2.4)*16+sin(x*1.6)*4
                            pts.append(CGPoint(x:x,y:y))
                        }
                        ridge(pts,[Color.gray,Color.teal,ink.opacity(0.65),ink][k])
                    }
                    for i in 0..<30{
                        let x=Double((i*71)%600),y=410+sin(x/80)*40,b=Double(28+i*3)
                        for j in 0..<4{
                            var p=Path();let tip=y-b+Double(j)*b/6,r=b*(0.09+Double(j)*0.03)
                            p.addLines([CGPoint(x:x,y:tip),CGPoint(x:x-r,y:tip+b/2),CGPoint(x:x+r,y:tip+b/2)])
                            ctx.fill(p,with:.color(ink))
                        }
                    }
                }
            }else{LinearGradient(colors:[kraft,paper,kraft],startPoint:.topLeading,endPoint:.bottomTrailing)}
        }.clipped()
    }
}
struct AxisLabels:View{
    let g:Grid
    let step,h:Double
    func rowX(_ j:Int)->Double { if j%2==1 && (step<14 || h-Double(j)*step<12) {return Double(g.cols)*step+15};return -15 }
    var body:some View{
        ZStack(alignment:.topLeading){
            Color.clear
            ForEach(0..<g.cols,id:\.self){j in
                Text(String(g.label(j).prefix(1))).fixedSize().position(x:(Double(j)+0.5)*step,y:-17)
            }
            ForEach(0..<g.rows,id:\.self){j in
                let y=Double(j)*step
                Text(String(j+1)).fixedSize().position(x:rowX(j),y:(y+min(h,y+step))/2)
            }
        }.font(.system(size:10,weight:.bold,design:.monospaced)).foregroundStyle(red).allowsHitTesting(false)
    }
}
struct PrintView:View{
    @ObservedObject var m:Studio
    var tile=false
    @Environment(\.accessibilityReduceMotion) var reduce
    func lifted(_ g:Grid,_ i:Int,_ sz:CGSize,_ scale:Double)->some View{
                        let r=g.rect(i)
                        let fit = min(Double(sz.width)/Double(r.width),Double(sz.height)/Double(r.height))
                        let z:Double = tile ? fit*0.72 : min(fit*0.64,Double(sz.width)*0.46/Double(r.width))
                        let travel:Double = tile ? 0 : max(0,(Double(sz.width)-Double(r.width)*z)*0.5-10)
                        let shift:Double = Double(r.midX)>=g.w*0.5 ? -travel:travel
                        let dx = (Double(r.midX)-g.w*0.5)*scale-shift
                        let dy = (Double(r.midY)-g.h*0.5)*scale
                        return PrintArt(photo:m.photo,example:m.sheet.file=="sample").frame(width:g.w*z,height:g.h*z)
                            .offset(x:(g.w/2-r.midX)*z,y:(g.h/2-r.midY)*z)
                            .frame(width:r.width*z,height:r.height*z).clipped()
                            .overlay(Rectangle().strokeBorder(red,lineWidth:tile ? 1:2))
                            .background(paper.padding(tile ? -1:-5).shadow(color:.black.opacity(0.45),radius:tile ? 2:10,y:tile ? 2:8))
                            .rotationEffect(.degrees(m.sheet.inverted==true ? 180:0))
                            .contentShape(Rectangle())
                            .offset(x:shift)
                            .transition(.scale(scale:min(0.65,scale/z)).combined(with:.offset(x:dx,y:dy)))
                            .id(i).onTapGesture{m.change{$0.focus=nil}}
    }
    var body:some View{
        GeometryReader{geo in
            if let g=m.sheet.grid{
                let sz=geo.size
                let scale=min(sz.width/g.w,sz.height/g.h)
                let w=g.w*scale,h=g.h*scale
                let f=m.sheet.focus
                let art=PrintArt(photo:m.photo,example:m.sheet.file=="sample")
                ZStack{
                    ZStack{
                        art
                        Tracing(g:g,tile:tile)
                        Canvas{ctx,_ in
                            guard !tile || f == nil else {return}
                            for i in m.sheet.done{
                                let r=g.rect(i).applying(.init(scaleX:scale,y:scale))
                                ctx.fill(Path(r),with:.color(paper.opacity(0.55)))
                                let d=min(r.width,r.height)*0.32
                                var mark=Path();mark.addLines([CGPoint(x:r.midX-d,y:r.midY),CGPoint(x:r.midX-d/4,y:r.midY+d*0.65),CGPoint(x:r.midX+d,y:r.midY-d*0.7)])
                                ctx.stroke(mark,with:.color(red),style:StrokeStyle(lineWidth:min(4,d*0.42),lineCap:.round,lineJoin:.round))
                            }
                        }
                    }.frame(width:w,height:h)
                    .overlay{
                        if !tile{
                            AxisLabels(g:g,step:g.side*scale,h:h)
                        }
                    }
                    .background(paper.padding(tile ? -1:-5).shadow(color:.black.opacity(0.32),radius:tile ? 1:5,y:tile ? 1:4))
                    .overlay{CornerTape(tile:tile)}
                    .opacity(f==nil ? 1:0.42)
                    .overlay{
                        if let i=f{
                            let r=g.rect(i).applying(.init(scaleX:scale,y:scale))
                            Rectangle().strokeBorder(red,lineWidth:tile ? 1:3)
                                .background(red.opacity(0.12))
                                .frame(width:r.width,height:r.height)
                                .position(x:r.midX,y:r.midY)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture{pt in
                        guard m.sheet.file != nil && !tile else{return}
                        let i=min(g.rows-1,Int(pt.y/(g.side*scale)))*g.cols+min(g.cols-1,Int(pt.x/(g.side*scale)))
                        m.change{$0.focus=i}
                    }
                    if let i=f{
                        lifted(g,i,sz,scale)
                    }
                }.frame(width:sz.width,height:sz.height)
                .animation(reduce ? nil:.easeInOut(duration:0.32),value:f)
                
            }
        }
    }
}
struct Face:View{
    let c:TileContext
    @ObservedObject var m:Studio
    var body:some View{
        let s=c.size,wide=s.width>s.height*1.7,full=c.tier == .full
        let n=m.sheet.done.count
        let active=m.sheet.file != nil && !m.blocked
        let status=m.busy ? "Loading":(!m.error.isEmpty ? "Retry":"Add photo")
        let tiny=s.width<52
        let title=m.busy ? "Loading":active ? "\(n) done":status
        let picture=PrintView(m:m,tile:true).allowsHitTesting(false)
        ZStack{
            RoundedRectangle(cornerRadius:5).fill(c.isPopupOpen ? Color(red:1,green:0.88,blue:0.7):paper)
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(c.isHovered ? red:kraft,lineWidth:c.isHovered ? 2:1))
            if tiny && active && n<100{
                HStack(spacing:1){
                    picture.padding(.vertical,3)
                    Text(active ? "✓\(n)":m.busy ? "Wait":m.error.isEmpty ? "Grid":"Retry")
                        .font(.system(size:s.width>42 ? 13:n>9 ? 10:11,weight:.bold)).foregroundStyle(red)
                        .fixedSize()
                }.padding(.horizontal,2)
            }else if wide{
                HStack(spacing:3){
                    picture.frame(width:s.width*0.42).padding(.vertical,m.sheet.focus == nil ? 3:5)
                    VStack(alignment:.leading,spacing:0){
                        if full{Text("Grid Transfer").font(.system(size:min(16,s.height*0.19),weight:.bold,design:.serif))}
                        Text(title).font(.system(size:active ? min(38,s.height*0.36):min(15,s.height*0.3),weight:.bold)).foregroundStyle(red).minimumScaleFactor(0.66)
                        if full && active{Text("of \(m.sheet.grid?.count ?? 0) cells").font(.system(size:min(15,s.height*0.18),weight:.medium))}
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,4)
            }else if full{
                ZStack(alignment:.bottom){
                    picture.padding(.horizontal,5).padding(.top,4).padding(.bottom,8)
                    HStack(spacing:3){
                        Text("Grid").font(.system(size:11,weight:.bold,design:.serif))
                        Text(title).font(.system(size:active ? 16:11,weight:.bold)).foregroundStyle(red)
                    }.minimumScaleFactor(0.73).padding(.horizontal,3).frame(maxWidth:.infinity)
                        .background(paper).padding(2)
                }
            }else{
                VStack(spacing:0){
                    picture.padding(.vertical,2)
                    Text(tiny ? (active ? "✓\(n)":m.busy ? "Wait":m.error.isEmpty ? "Grid":"Retry"):title)
                        .font(.system(size:full && active ? 17:tiny ? 11:13,weight:.bold)).minimumScaleFactor(0.7).foregroundStyle(red)
                }.padding(.horizontal,3).padding(.vertical,2)
            }
        }.foregroundStyle(ink).padding(1).scaleEffect(c.isPressed ? 0.91:1).tileValue(title)
    }
}
struct Stamp:ButtonStyle{
    var solid=false
    func makeBody(configuration c:Configuration)->some View{
        c.label.font(.system(size:13,weight:.semibold)).padding(.horizontal,10).frame(height:31)
            .foregroundStyle(solid ? paper:ink)
            .background(RoundedRectangle(cornerRadius:4).fill(solid ? red:paper).shadow(color:ink.opacity(0.23),radius:1,y:2))
            .opacity(c.isPressed ? 0.65:1)
    }
}
struct Desk:View{
    @ObservedObject var m:Studio
    @State var confirm=""
    var a:Sheet{m.sheet}
    func field(_ name:String,_ i:Int)->some View{
        VStack(alignment:.leading,spacing:4){
            Text(name).font(.system(size:12,weight:.medium))
            TextField("",text:Binding(get:{a.fields[i]},set:{v in
                var d=a.fields;d[i]=String(v.prefix(80));m.change{$0.draft=d};confirm=""
            })).textFieldStyle(.plain).padding(6).background(paper).overlay(alignment:.bottom){Rectangle().fill(ink).frame(height:1)}
        }
    }
    func rule(_ g:Grid,_ horizontal:Bool)->some View{
        VStack(alignment:.leading,spacing:5){
            Text(horizontal ? "From top":"From left").bold()
            let lines=g.lines(horizontal)
            ForEach(lines.indices,id:\.self){i in
                Text(i+1==lines.count ? "Edge  "+Grid.fmt(lines[i]):"\(i+1)   "+Grid.fmt(lines[i])).monospacedDigit()
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    func tools(_ g:Grid)->some View{
        VStack(alignment:.leading,spacing:12){
            HStack{
                Text("Canvas").font(.system(size:18,weight:.bold,design:.serif))
                Spacer()
                ForEach(["cm","in"],id:\.self){u in
                    Button(u){var d=a.fields;d[3]=u;m.change{$0.draft=d}}.buttonStyle(Stamp(solid:a.fields[3]==u))
                }
            }
            HStack(spacing:5){field("Width",0);field("Height",1);field("Columns",2)}
            if a.draft != nil{
                if let p=a.proposal{
                    HStack{
                        Button("Apply grid"){
                            var next=a;next.apply()
                            if next.done != a.done {confirm="Reset ticks and apply grid?"}else{m.change{$0.apply()}}
                        }.buttonStyle(Stamp(solid:true))
                        Text("\(p.rows) rows")
                    }
                }else{Text("Use 1–10,000 per side, up to 10× longer than wide or vice versa, 1–26 columns and up to 36 rows.").foregroundStyle(red).fixedSize(horizontal:false,vertical:true)}
                Button("Revert"){m.change{$0.draft=nil}}
            }
            Divider()
            Text("Cell side   "+Grid.fmt(g.side)+" "+a.unit).font(.system(size:18,weight:.bold,design:.serif)).foregroundStyle(red)
            if g.rect(g.count-1).height<g.side-1e-9{Text("Last row is "+Grid.fmt(g.rect(g.count-1).height)+" "+a.unit+" high.")}
            Text("Line positions (\(a.unit))").bold()
            ScrollView{HStack(alignment:.top){rule(g,false);rule(g,true)}.padding(.bottom,8)}
        }.frame(width:184)
    }
    @ViewBuilder func footer(_ g:Grid)->some View{
        if let i=a.focus{
            HStack{
                Button("Grid"){m.change{$0.focus=nil}}
                Button("‹"){m.change{$0.focus=(i+g.count-1)%g.count}}.accessibilityLabel("Previous cell")
                Text(g.label(i)).bold()
                Button("›"){m.change{$0.focus=(i+1)%g.count}}.accessibilityLabel("Next cell")
                Button(a.inverted==true ? "Upright":"Invert"){m.change{$0.inverted = !($0.inverted ?? false)}}
                Button(a.done.contains(i) ? "Untick":"✓ Done"){m.change{$0.tick()}}.buttonStyle(Stamp(solid:true))
            }
        }else if a.file != nil{
            HStack{
                Text("Select a cell to enlarge it.")
                Spacer()
                Button("Next unfinished"){m.change{$0.focus=(0..<g.count).first{!a.done.contains($0)}}}.disabled(a.done.count==g.count)
            }
        }else{Text("The photo will be cropped from the center.")}
    }
    var body:some View{
        VStack(spacing:14){
            HStack{
                Text("Grid Transfer").font(.system(size:29,weight:.bold,design:.serif))
                Spacer()
                if a.file != nil && !m.blocked{
                    Text("\(a.done.count) of \(a.grid?.count ?? 0) cells done").bold().foregroundStyle(red)
                    Button("Replace photo"){confirm="Replace photo and clear ticks?"}
                    Button("Delete"){confirm="Delete photo and ticks?"}
                }
            }
            if !m.error.isEmpty && !m.blocked{
                HStack{Text(m.error);if m.error.contains("saved"){Button("Retry save"){m.change{_ in}}}else{Button("Dismiss"){m.error=""}}}
            }
            if let g=a.grid{
                HStack(spacing:12){
                    VStack{
                        ZStack{
                            PrintView(m:m).padding(16).allowsHitTesting(!m.blocked)
                            if m.busy || a.file==nil || m.blocked{
                                VStack(spacing:12){
                                    Text(m.busy ? "Opening print…":m.blocked ? m.error:"Start with a photo").font(.system(size:19,weight:.bold,design:.serif))
                                    if !m.busy{
                                        if m.blocked{Button("Retry"){Task{await m.load()}};Button("Clear saved print"){confirm="Delete photo and ticks?"}}
                                        else{Button("Choose photo"){Task{await m.replace()}}.buttonStyle(Stamp(solid:true))}
                                    }
                                }.padding(20).background(paper.shadow(color:ink.opacity(0.3),radius:5,y:4)).overlay(alignment:.top){Tape().frame(width:72,height:19).rotationEffect(.degrees(-6)).offset(y:-10)}
                            }
                        }
                        footer(g).frame(height:34).disabled(m.blocked)
                    }
                    Divider()
                    tools(g).disabled(m.blocked)
                }
            }
        }.disabled(m.busy || !confirm.isEmpty).padding(15)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(LinearGradient(colors:[paper,kraft],startPoint:.topLeading,endPoint:.bottomTrailing))
        .overlay{
            if !confirm.isEmpty{
                ZStack{
                    ink.opacity(0.35)
                    VStack(spacing:16){
                        Text(confirm).font(.headline)
                        HStack{
                            Button("Cancel"){confirm=""}
                            Button("Confirm"){
                                let q=confirm;confirm=""
                                if q.hasPrefix("Reset"){m.change{$0.apply()}}
                                else{Task{await m.replace(delete:q.hasPrefix("Delete"))}}
                            }.buttonStyle(Stamp(solid:true))
                        }
                    }.padding(24).background(paper.shadow(radius:6))
                }
            }
        }.buttonStyle(Stamp()).font(.system(size:13)).foregroundStyle(ink).tint(red).environment(\.colorScheme,.light)
    }
}
