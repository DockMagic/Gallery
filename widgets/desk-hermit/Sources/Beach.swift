import DockMagicKit
import SwiftUI

struct Token:View {
    let i:Int
    var body:some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/40,y:s.height/40)
            func dot(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Int) {
                let p = Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h))
                g.fill(p,with:.color(Color(color)))
                g.stroke(p,with:.color(.black.opacity(0.15)),lineWidth:1)
            }
            switch i {
            case 0:
                dot(4,9,32,29,0xdb4352)
                dot(17,2,14,9,0x40815b)
                for x in [10.0,18,26] {dot(x,17,3,4,0xffdf83);dot(x-1,26,3,4,0xffdf83)}
            case 1:
                dot(2,3,36,35,0x689453);dot(6,7,28,27,0xb6dc79);dot(15,15,10,10,0xfff5cc)
                for n in 0..<9 {let a=Double(n)*0.7;dot(19+8*cos(a),19+8*sin(a),2,3,0x55443b)}
            case 2:
                dot(2,6,36,29,0x965339);dot(5,7,30,20,0xfffcef)
                dot(9,10,22,12,0xd6edf0)
            case 3:
                for x in [4.0,17,30] { dot(x-2,12+abs(x-17),10,14,0x327c63) }
                dot(2,7,13,13,0xdd4270);dot(14,1,13,13,0xf58799);dot(24,9,13,13,0xe24c74)
                dot(12,15,15,14,0xffae42)
            case 4:
                var p = Path()
                for n in 0..<10 {
                    let a=Double(n)*Double.pi/5-Double.pi/2, r:Double=n%2==0 ? 18:9
                    let pt=CGPoint(x:20+r*cos(a),y:21+r*sin(a))
                    if n==0 {p.move(to:pt)} else {p.addLine(to:pt)}
                }
                p.closeSubpath()
                g.fill(p,with:.color(Color(0xf58146)))
                g.stroke(p,with:.color(Color(0xce5536)),style:StrokeStyle(lineWidth:2,lineJoin:.round))
                dot(16,17,7,7,0xffce75)
            default:
                g.fill(Path(CGRect(x:18,y:15,width:3,height:24)),with:.color(Color(0x8c503b)))
                for n in 0..<3 {
                    var p=Path()
                    p.move(to:CGPoint(x:2+n*6,y:20))
                    p.addQuadCurve(to:CGPoint(x:38-n*6,y:20),control:CGPoint(x:20,y:-13))
                    g.fill(p,with:.color(n==1 ? cream:Color(0xe85b52)))
                }
            }
        }.shadow(color:.black.opacity(0.18),radius:0.6,y:1)
    }
}
struct Coast:View {
    let decor:Set<Int>
    var body:some View {
        ZStack {
            Canvas { g,s in
                g.scaleBy(x:s.width/360,y:s.height/192)
                g.fill(Path(CGRect(x:0,y:0,width:360,height:192)),with:.color(Color(0x9cdedd)))
                func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:Color) {
                    g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),with:.color(c))
                }
                oval(277,17,44,44,Color(0xffcb57))
                g.stroke(Path(ellipseIn:CGRect(x:281,y:21,width:36,height:36)),with:.color(cream),style:StrokeStyle(lineWidth:1.4,dash:[3,3]))
                for x in [39.0,224] {
                    let y = x==39 ? 31.0:44
                    oval(x,y,57,15,cream);oval(x+12,y-11,24,25,cream);oval(x+28,y-6,17,17,cream)
                }
                for (y,col) in [(73.0,0x339eaa),(90,0x59c3bf),(112,0xfff9de),(119,0xf6d499)] {
                    var p=Path()
                    p.move(to:CGPoint(x:0,y:192))
                    for x in stride(from:0.0,through:360,by:3) {
                        p.addLine(to:CGPoint(x:x,y:y+4*sin(x/23+y/17)+2*cos(x/9)))
                    }
                    p.addLine(to:CGPoint(x:360,y:192))
                    g.fill(p,with:.color(Color(col)))
                }
                for j in 0..<24 {oval(Double(j*73%340),Double(81+j*13%24),14,1.7,cream.opacity(0.66))}
                for j in 0..<44 {oval(Double((j*79+j*j*3)%351),Double(129+j*37%59),4,2,Color(0xc98c5d).opacity(0.55))}
                var seed:UInt64=71
                for _ in 0..<4500 {
                    seed = seed &* 6364136223846793005 &+ 1
                    let x=Double(seed%3600)/10,y=Double((seed>>20)%1920)/10
                    oval(x,y,1.6,0.8,(seed%2==0 ? Color.white:Color.brown).opacity(0.19))
                }
            }
            ForEach(0..<3) { n in
                if decor.contains(n) {
                    let w:CGFloat=[46,36,84][n]
                    Token(i:n+3).frame(width:w,height:w)
                        .rotationEffect(.degrees([0,14,-10][n])).offset(x:[124,-98,-122][n],y:[44,61,2][n])
                }
            }
            RoundedRectangle(cornerRadius:15).inset(by:6).stroke(cream.opacity(0.85),style:StrokeStyle(lineWidth:1.6,lineCap:.round,dash:[4,5]))
        }.clipShape(RoundedRectangle(cornerRadius:20))
    }
}

func pose(_ example:String?) -> Mood {
    example=="Hiding" ? .hide : example=="Napping" ? .nap : .calm
}
struct BuddyTile:View {
    let c:TileContext
    @ObservedObject var pet = Buddy.shared
    var body:some View {
        let m = c.isPreview ? pose(c.previewExample):pet.mood
        let shell = c.isPreview ? 0:pet.items.worn
        Group {
            if m == .rush || m == .joy || m == .peek {
                DMAnimation(c,fps:16) { _ in Crab(shell:shell,mood:m,t:Date().timeIntervalSince(pet.start)) }
            } else { Crab(shell:shell,mood:m,t:0) }
        }.frame(width:min(c.size.width,c.size.height)*0.94,height:min(c.size.width,c.size.height)*0.94)
        .tileValue(m.rawValue)
        .onChange(of:c.isPressed) { _,down in if down && !c.isPreview {pet.poke()} }
    }
}

struct Beach:View {
    let c:PopupContext
    @ObservedObject var pet = Buddy.shared
    @State var cabinet=false
    @State var decorating=false
    var showing:Bool { c.isPreview ? c.previewExample=="Cabinet":cabinet }
    var items:Keepsakes {
        if !c.isPreview {return pet.items}
        if c.previewState == .empty || c.previewState == .loading {return Keepsakes()}
        return Keepsakes(worn:0,shells:Array(0...7),decor:[0,1,2])
    }
    var mood:Mood {c.isPreview ? pose(c.previewExample):pet.mood}
    var body:some View {
        VStack(spacing:10) {
            HStack {
                Text(showing ? "Shell cabinet":"Shell Buddy").font(.system(size:21,weight:.heavy,design:.rounded))
                Spacer()
                Button {cabinet.toggle()} label:{
                    Label(showing ? "Beach":"Cabinet",systemImage:showing ? "sun.max.fill":"cabinet.fill")
                        .padding(.horizontal,13).frame(height:32).background(Color(0xf1e2c6),in:Capsule())
                }
            }.disabled(!pet.ready && !c.isPreview).frame(height:34)
            if showing { collection }
            else {
                ZStack {
                    Coast(decor:items.decor)
                    Button {pet.poke()} label:{
                        Group {
                            if mood == .peek || mood == .rush || mood == .joy {
                                DMAnimation(c,fps:18) { _ in
                                    Crab(shell:items.worn,mood:mood,t:Date().timeIntervalSince(pet.start),food:pet.snack)
                                }
                            } else { Crab(shell:items.worn,mood:mood,t:0) }
                        }.frame(width:148,height:148).contentShape(Rectangle())
                    }.accessibilityLabel("Poke crab").offset(y:10)
                }.frame(height:192)
                HStack(spacing:6) {
                    ForEach(["Snacks","Decorate"],id:\.self) { label in
                        let selected = decorating == (label=="Decorate")
                        Button { decorating = label=="Decorate" } label: { Text(label)
                            .frame(maxWidth:.infinity).frame(height:30)
                            .foregroundStyle(selected ? cream:sea)
                            .background(selected ? sea:Color(0xf1e2c6),in:Capsule())
                            .contentShape(Capsule()) }
                    }
                }
                HStack(spacing:8) {
                    ForEach(0..<3) { n in
                        let i = n+(decorating ? 3:0)
                        let on = decorating && items.decor.contains(n)
                        Button {
                            if decorating {
                                if on {pet.items.decor.remove(n)} else {pet.items.decor.insert(n)}
                                pet.save()
                            }
                            pet.react(.joy,food:decorating ? nil:n)
                        } label:{
                            HStack(spacing:5) {
                                Token(i:i).frame(width:28,height:28)
                                Text(["Berry","Kiwi","Coconut","Flowers","Starfish","Parasol"][i])
                            }.frame(maxWidth:.infinity).frame(height:46)
                             .background(on ? Color(0xb7e2ce):Color.white.opacity(0.76),in:RoundedRectangle(cornerRadius:13))
                             .overlay { if on {RoundedRectangle(cornerRadius:13).stroke(sea,lineWidth:2)} }
                        }.disabled(decorating && !pet.ready)
                    }
                }
                TimelineView(.periodic(from:.now,by:60)) { time in
                    daily(c.isPreview ? 9:Keepsakes.tide(time.date))
                }.frame(height:58)
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity).background(cream)
        .onAppear {
            if !c.isPreview && Date().timeIntervalSince(pet.last) > 0.6 {pet.poke()}
        }
        .font(.system(size:13,weight:.bold,design:.rounded)).foregroundStyle(ink).buttonStyle(.plain)
    }
    func daily(_ i:Int) -> some View {
        HStack(spacing:10) {
            Patch(index:i).frame(width:46,height:46)
            if pet.error && !c.isPreview {
                Text(pet.ready ? "Couldn’t save changes":"Couldn’t load cabinet")
                Spacer()
                Button("Retry"){if pet.ready {pet.save()} else { Task {await pet.load()} }}
            } else if c.previewState == .loading || (!c.isPreview && !pet.ready) {
                Text("Opening the shell cabinet…")
                Spacer()
            } else {
                VStack(alignment:.leading,spacing:2) {
                    Text("Today’s shell").font(.system(size:12,weight:.medium))
                    Text(names[i]).font(.system(size:17,weight:.heavy,design:.rounded))
                }
                Spacer()
                let worn = items.worn == i
                Button {
                    pet.items.wear(i); pet.save(); pet.react(.joy)
                } label:{
                    Text(worn ? "Wearing":items.shells.contains(i) ? "Try on":"Keep & wear")
                        .padding(.horizontal,14).frame(height:34).foregroundStyle(cream).background(sea,in:Capsule())
                }.disabled(worn)
            }
        }.padding(.horizontal,10).frame(height:58).background(Color(0xf1e2c6),in:RoundedRectangle(cornerRadius:16))
    }
    var collection:some View {
        VStack(spacing:10) {
            Text(items.shells.count == 1 ? "Keep today’s shell on the beach to start collecting." : "Choose a shell to wear on the beach.")
            ScrollView {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:10) {
                    ForEach(items.shells,id:\.self) { i in
                        Button {
                            pet.items.wear(i);pet.save();cabinet=false;pet.react(.joy)
                        } label:{
                            VStack(spacing:4) {
                                Patch(index:i).frame(width:66,height:66)
                                HStack(spacing:3) {
                                    if items.worn==i {Image(systemName:"checkmark")}
                                    Text(names[i])
                                }
                            }.frame(maxWidth:.infinity).frame(height:102)
                            .background(items.worn==i ? Color(0xb7e2ce):Color(0xf1e2c6),in:RoundedRectangle(cornerRadius:16))
                        }.disabled(!c.isPreview && !pet.ready)
                    }
                }
            }
        }
    }
}
