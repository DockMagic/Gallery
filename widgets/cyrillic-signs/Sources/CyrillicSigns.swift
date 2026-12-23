import SwiftUI
import DockMagicKit

private let cream = Color(red:1,green:0.91,blue:0.73)
private let ink = Color(red:0.09,green:0.1,blue:0.15)
private let gold = Color(red:1,green:0.68,blue:0.28)
private let mint = Color(red:0.47,green:0.95,blue:0.8)

struct CyrillicSigns: DockWidget {
    let id = "cyrillic-signs"
    let name = "Cyrillic Signs"
    let symbol = "signpost.right.fill"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Lit","Enamel","Paint","Quiz","Miss","Tea"] }
    var popupSizing:PopupSizing {
        let s = CGSize(width:456,height:550)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext) -> some View {
        WithPractice(preview:c.isPreview) { SignTile(c:c,model:$0) }
    }
    func popup(_ c:PopupContext) -> some View {
        WithPractice(preview:c.isPreview) { Counter(c:c,model:$0) }
    }
}

private struct WithPractice<Content:View>:View {
    let preview:Bool
    let content:(Practice)->Content
    var body:some View { content(preview ? .sample : .shared) }
}

private func example(_ name:String?,_ current:Notebook) -> Notebook {
    var n = current
    if name == "Lesson" || name == "Quiz" {
        n.completed = 1
        n.index = 1
        n.card = name == "Quiz" ? 7 : 3
    } else if let name {
        let words = ["Tea":"ЧАЙ","Enamel":"ВХОД","Paint":"ТОМАТ","Blade":"КАССА","Long sign":"ГОСТИНИЦА","Miss":"ВХОД"]
        n.index = Street.all.firstIndex { $0.word == (words[name] ?? "МЕТРО") } ?? 0
        n.completed = 6
        n.group = n.street.level
        if name != "Metro" {
            n.draft = name == "Miss" ? "bhod" : n.street.answer
            n.check()
        }
    }
    return n
}

private struct Wall:View {
    var body:some View {
        Canvas { ctx,size in
            for row in 0...Int(size.height/19) {
                for col in 0...Int(size.width/54)+1 {
                    let rect = CGRect(x:col*54-row%2*27,y:row*19,width:52,height:17)
                    ctx.fill(Path(roundedRect:rect,cornerRadius:2),with:.color(cream.opacity(0.04+Double((col*17+row*3)%7)*0.006)))
                }
            }
        }.background(ink).overlay(RadialGradient(colors:[.clear,.black.opacity(0.48)],center:.center,startRadius:15,endRadius:290))
    }
}

private struct Plate:Shape {
    let style:Int
    func path(in rect:CGRect)->Path {
        let polygons = [
            2:[(0,23),(18,23),(25,5),(75,5),(82,23),(100,23),(100,90),(60,90),(50,100),(40,90),(0,90)],
            3:[(0,0),(91,0),(100,50),(91,100),(0,100)],
            4:[(9,0),(91,0),(100,28),(100,72),(91,100),(9,100),(0,72),(0,28)],
            5:[(0,0),(100,0),(93,50),(100,100),(0,100),(7,50)],
            6:[(0,10),(50,0),(100,10),(100,75),(50,100),(0,75)]]
        if style == 0 { return Path(ellipseIn:rect) }
        var p = Path()
        if let pts = polygons[style] {
            p.addLines(pts.map { CGPoint(x:$0.0,y:$0.1) })
        } else {
            p.move(to:CGPoint(x:0,y:100))
            p.addLine(to:CGPoint(x:0,y:28))
            p.addQuadCurve(to:CGPoint(x:100,y:28),control:CGPoint(x:50,y:-27))
            p.addLine(to:CGPoint(x:100,y:100))
        }
        p.closeSubpath()
        return p.applying(CGAffineTransform(translationX:rect.minX,y:rect.minY).scaledBy(x:rect.width/100,y:rect.height/100))
    }
}

struct Tubes:View {
    let word:String
    let tint:Color
    let on:Bool
    // Each pair is a bend on a 6 by 9 glass former. Spaces separate tubes.
    static let bends:[Character:String] = [
        "М":"0900336069","Е":"60000969 0464","Т":"0060 3039","Р":"09005061635404","О":"011050616859190801",
        "В":"09005061635404 5465685909","Ы":"00093948453404 6069","Х":"0069 6009","Д":"090717206067 176769",
        "С":"6150100108195968","А":"093069 1555","Н":"0009 6069 0464","К":"0009 600469","Ф":"3039 021151626657170602",
        "Б":"6000095968655404","Г":"090060","Ж":"00012444 3039 60614424 090624 696644","Ч":"00031464 6069",
        "Й":"02096269 10214150","Ё":"62020969 0565 1011 5051","Я":"69001001031464 3409"]
    var body:some View {
        Canvas { ctx,size in
            let cell = size.width / CGFloat(max(1,word.count))
            let unit = min(cell/9,size.height/11)
            var path = Path()
            for (i,ch) in word.enumerated() {
                for segment in (Self.bends[ch] ?? "").split(separator:" ") {
                    let digits = segment.compactMap { $0.wholeNumberValue }
                    for j in stride(from:0,to:digits.count-1,by:2) {
                        let x = cell*(CGFloat(i)+0.5)+CGFloat(digits[j]-3)*unit
                        let y = size.height/2+(CGFloat(digits[j+1])-4.5)*unit
                        let point = CGPoint(x:x,y:y)
                        if j == 0 { path.move(to:point) } else { path.addLine(to:point) }
                    }
                }
            }
            func stroke(_ width:CGFloat,_ color:Color) {
                ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:max(0.55,width*unit),lineCap:.round,lineJoin:.round))
            }
            stroke(2.3,.black)
            stroke(1.86,tint)
            stroke(1.13,on ? .white : ink)
            if !on && unit > 2 { stroke(0.32,tint.opacity(0.74)) }
        }.shadow(color:on ? tint : .clear,radius:3).shadow(color:on ? tint : .clear,radius:8)
    }
}

private struct Lamp:View {
    let on:Bool
    var body:some View {
        Canvas { ctx,size in
            let h = size.height, x = size.width/2
            var neck = Path()
            neck.move(to:CGPoint(x:x-h*1.35,y:h*0.84))
            neck.addCurve(to:CGPoint(x:x,y:h*0.57),control1:CGPoint(x:x-h*1.35,y:-h*0.1),control2:CGPoint(x:x,y:0))
            ctx.stroke(neck,with:.color(cream.opacity(0.7)),lineWidth:max(1.2,h*0.13))
            var shade = Path()
            shade.addLines([CGPoint(x:x-h*0.7,y:h),CGPoint(x:x-h*0.25,y:h*0.48),CGPoint(x:x+h*0.25,y:h*0.48),CGPoint(x:x+h*0.7,y:h)])
            ctx.fill(shade,with:.linearGradient(Gradient(colors:[.brown,gold,.brown]),startPoint:CGPoint(x:x-h*0.6,y:0),endPoint:CGPoint(x:x+h*0.6,y:0)))
            ctx.fill(Path(ellipseIn:CGRect(x:x-h*0.69,y:h*0.9,width:h*1.38,height:max(1,h*0.22))),with:.color(on ? .white : ink))
        }.shadow(color:on ? gold : .clear,radius:4)
    }
}

private struct Board:View {
    let n:Notebook
    var panel = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var dim = false
    var s:Street { n.street }
    var style:Int {
        switch s.word {
        case "ВХОД","АПТЕКА","ЧАЙ","МЁД": return 0
        case "ТОМАТ","ХЛЕБ","МЕНЮ","ГОСТИНИЦА": return 1
        case "ВОКЗАЛ","РЕСТОРАН","БАГАЖ": return 2
        case "КАССА","ВЫХОД","УЛИЦА": return 3
        case "ПОДЪЕЗД","ШКОЛА","ЭТАЖ": return 4
        case "ЦЕНТР","КАФЕ","ЯРМАРКА": return 5
        default:return 6
        }
    }
    var body:some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let round = s.word == "МЕТРО"
            let blade = s.word == "КАССА"
            let glow = n.lit && !dim
            let tiny = h < 34
            let top = s.neon ? h*0.035 : h*(tiny ? 0.14 : 0.21)
            let height = h-top-h*0.04
            let width = w*(blade ? 0.88 : 0.955)
            let plate = Plate(style:style)
            let trim = style == 1 ? gold : s.neon ? s.color : cream
            ZStack(alignment:.top) {
                if round {
                    Circle().fill(ink).overlay(Circle().strokeBorder(s.color,lineWidth:h*0.035))
                        .overlay(Circle().strokeBorder(glow ? .white : s.color.opacity(0.55),lineWidth:h*0.015).padding(h*0.08))
                        .frame(width:h*0.98,height:h*0.98)
                        .shadow(color:glow ? s.color : .clear,radius:6)
                } else {
                    if blade {
                        Rectangle().fill(cream.gradient).frame(width:w*0.92,height:max(1,h*0.035))
                        HStack { Rectangle().frame(width:2); Spacer(); Rectangle().frame(width:2) }.foregroundStyle(cream)
                            .frame(width:w*0.72,height:top+2)
                    }
                    plate.fill((s.neon ? ink : s.color).gradient)
                        .overlay {
                            if style == 1 {
                                Canvas { ctx,size in
                                    for i in 1...38 {
                                        let y = CGFloat(i)*size.height/39
                                        var p = Path()
                                        p.move(to:CGPoint(x:0,y:y))
                                        p.addQuadCurve(to:CGPoint(x:size.width,y:y),control:CGPoint(x:size.width*0.4,y:y+sin(Double(i))*6))
                                        ctx.stroke(p,with:.color(.black.opacity(0.18)),lineWidth:0.7)
                                    }
                                }.clipShape(plate)
                            }
                        }
                        .overlay(plate.stroke(trim,lineWidth:max(1,h*0.018)).padding(h*0.048))
                        .overlay(plate.stroke(trim.opacity(0.6),lineWidth:1))
                        .shadow(color:glow && s.neon ? trim : .black,radius:4,y:1)
                        .frame(width:width,height:height).offset(y:top)
                }
                if !s.neon {
                    if glow {
                        RadialGradient(colors:[.white.opacity(0.68),gold.opacity(0.35),.orange.opacity(0)],center:.top,startRadius:0,endRadius:max(height,width*0.53))
                            .frame(width:width,height:height)
                            .clipShape(plate).blendMode(.screen).offset(y:top)
                        Path { p in
                            p.addLines([CGPoint(x:w*0.48,y:top),CGPoint(x:w*0.15,y:h),CGPoint(x:w*0.85,y:h),CGPoint(x:w*0.52,y:top)])
                        }.fill(LinearGradient(colors:[gold.opacity(0.54),.clear],startPoint:.top,endPoint:.bottom)).blur(radius:h*0.06)
                    }
                    Lamp(on:glow).frame(width:w,height:top)
                }
                lettering(width:width,height:height,round:round,glow:glow)
                    .offset(y:top+(style == 1 ? height*0.055 : 0))
            }.frame(width:w,height:h,alignment:.top)
        }
        .onChange(of:n.lit) { _,new in
            guard new && n.correct && n.street.neon && !reduce else { return }
            Task { @MainActor in
                for delay in [120,95,155,80] {
                    try? await Task.sleep(for:.milliseconds(delay))
                    dim.toggle()
                }
                dim = false
            }
        }
    }
    @ViewBuilder func lettering(width:CGFloat,height:CGFloat,round:Bool,glow:Bool)->some View {
        if s.neon {
            let split = width < 92 && s.word.count > 6
            let count = (s.word.count+1)/2
            VStack(spacing:1) {
                if split {
                    Tubes(word:String(s.word.prefix(count)),tint:s.color,on:glow)
                    Tubes(word:String(s.word.dropFirst(count)),tint:s.color,on:glow)
                } else {
                    Tubes(word:s.word,tint:s.color,on:glow)
                }
            }
            .frame(width:width*(round ? 0.84 : 0.76),height:height*(split ? 0.66 : round ? 0.53 : 0.51))
            .frame(width:width*0.97,height:height*0.68)
            .background {
                if round {
                    RoundedRectangle(cornerRadius:height*0.14).fill(ink)
                        .overlay(RoundedRectangle(cornerRadius:height*0.14).stroke(s.color,lineWidth:max(1,height*0.02)))
                        .shadow(color:glow ? s.color : .clear,radius:5)
                }
            }.frame(height:height)
        } else {
            let narrow = width < 100
            let split = narrow && s.word.count > 6
            let mid = (s.word.count+1)/2
            let lines = split ? [String(s.word.prefix(mid)),String(s.word.dropFirst(mid))] : [s.word]
            VStack(spacing:-1) {
                ForEach(lines.indices,id:\.self) { i in
                    Text(lines[i]).font(.system(size:height*(split ? 0.32 : 0.65),weight:.black,design:style == 1 ? .serif : style == 3 ? .rounded : style == 4 ? .monospaced : .default))
                        .fontWidth(narrow || style == 0 ? .condensed : .standard)
                        .italic(style == 5 || s.word == "МЕНЮ")
                        .tracking(panel ? 2 : 0)
                        .foregroundStyle(style == 1 ? (glow ? cream : gold) : Color.white)
                        .lineLimit(1).minimumScaleFactor(0.18)
                        .shadow(color:.black,radius:1,y:1)
                }
            }.frame(width:width*(narrow ? 0.84 : 0.77),height:height)
        }
    }
}
private struct SignTile:View {
    let c:TileContext
    @ObservedObject var model:Practice
    var body:some View {
        let n = example(c.previewExample ?? (c.isPreview && c.previewState != .empty ? "Metro" : nil),model.book)
        let fail = c.previewState == .failed || model.error
        let wait = c.previewState == .loading || !model.ready
        let title = fail ? "Retry" : wait ? "Loading" : n.lit ? "Solved" : "Read sign"
        let frame = RoundedRectangle(cornerRadius:min(15,c.size.height*0.22))
        Group {
            if fail || wait {
                Text(title).font(.system(size:12,weight:.bold)).minimumScaleFactor(0.75).foregroundStyle(cream)
            } else if n.learning {
                StudyPlate(n:n)
            } else { Board(n:n) }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Wall()).clipShape(frame)
            .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.13 : 0)
            .overlay(frame.strokeBorder(c.isPopupOpen ? gold : .clear,lineWidth:2))
            .scaleEffect(c.isPressed ? 0.93 : 1)
            .tileValue(n.learning ? "Learn "+n.letter : title+" "+n.street.word)
    }
}

private struct StudyPlate:View {
    let n:Notebook
    var body:some View {
        GeometryReader { g in
            let h = g.size.height
            let w = g.size.width
            let show = w > 68 && h > 38
            let rim = RoundedRectangle(cornerRadius:h*0.14)
            HStack(spacing:w*0.06) {
                Text(n.letter+n.letter.lowercased()).font(.system(size:h*0.69,weight:.heavy,design:.serif)).foregroundStyle(cream)
                if show {
                    VStack {
                        Text(n.quiz ? "Check" : "Learn").font(.system(size:min(18,max(10,h*0.16)),weight:.bold))
                        Text(n.quiz ? "?" : Street.key[n.letter] ?? "").font(.system(size:h*0.32,weight:.bold,design:.rounded))
                    }.foregroundStyle(gold)
                }
            }.lineLimit(1).minimumScaleFactor(0.3).padding(.horizontal,w*0.08)
            .frame(width:w,height:h).background(Color(red:0.04,green:0.27,blue:0.29).gradient,in:rim)
            .overlay(rim.strokeBorder(cream,lineWidth:1.3).padding(h*0.05))
        }
    }
}

private struct Counter:View {
    let c:PopupContext
    @ObservedObject var model:Practice
    @FocusState private var focused:Bool
    @State private var review = false
    var n:Notebook { example(c.previewExample ?? (c.isPreview && c.previewState != .empty ? "Metro" : nil),model.book) }
    var failed:Bool { c.previewState == .failed || model.error }
    var loading:Bool { c.previewState == .loading || !model.ready }
    func button(_ title:String,_ bright:Bool = false,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Text(title).font(.system(size:13,weight:.bold,design:.rounded)).padding(.horizontal,13).frame(height:32)
                .foregroundStyle(bright ? ink : cream)
                .background((bright ? gold : ink).gradient,in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(cream.opacity(0.4)))
                .shadow(color:.black.opacity(0.6),radius:1,y:2)
        }.buttonStyle(.plain)
    }
    func navigate(_ step:Int) { model.book.move(step); focused = true }
    func submit() { if n.correct { navigate(1) } else { model.book.check() } }
    var body:some View {
        Group {
            if n.learning && !loading { study } else if review {
                VStack(spacing:24) {
                    let cards = Street.groups[n.group].map(String.init)
                    let l = cards.indices.contains(n.card) ? cards[n.card] : "А"
                    Text(Street.titles[n.group]).font(.title2.bold())
                    Text(l+l.lowercased()).font(.system(size:90,weight:.bold,design:.serif))
                    Text(Street.hints[Street.letters.firstIndex(of:l) ?? 0]).font(.title3)
                    Text("Latin spelling · "+(Street.key[l] ?? "")).foregroundStyle(mint)
                    HStack {
                        ForEach(cards.indices,id:\.self) { j in
                            button(cards[j],j == n.card) { model.book.card = j }
                        }
                    }
                    button("Return to sign",true) { review = false; model.book.group = n.street.level; model.book.card = 0 }
                }
            } else { practice }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).foregroundStyle(cream).background(Wall())
    }
    var study:some View {
        VStack(spacing:16) {
            Text("Cyrillic Signs").font(.system(size:22,weight:.black,design:.serif))
            Text("LESSON \(n.lessonGroup+1) OF 6").font(.headline).tracking(2).foregroundStyle(gold)
            Text(Street.titles[n.lessonGroup]).font(.title2.bold())
            StudyPlate(n:n).frame(width:340,height:146)
            if n.quiz {
                Text("Quick check · What would you type?").font(.headline)
                HStack(spacing:20) {
                    ForEach(Street.choices[n.lessonGroup],id:\.self) { option in
                        button(option,true) { model.book.choose(option) }
                    }
                }
                Text(n.retry ? "Try again, or review the letters." : "Choose the matching Latin spelling.").foregroundStyle(gold)
            } else {
                let i = Street.letters.firstIndex(of:n.letter) ?? 0
                Text(Street.hints[i]).font(.system(size:18,weight:.semibold))
                Text("Latin spelling · "+(Street.key[n.letter] ?? "")).foregroundStyle(mint)
                HStack {
                    ForEach(n.cards.indices,id:\.self) { j in
                        if j < n.card {
                            button(n.cards[j]) { model.book.card = j }
                        } else {
                            Text(n.cards[j]).font(.headline).frame(width:35,height:32)
                                .foregroundStyle(j == n.card ? ink : cream)
                                .background(j == n.card ? gold : ink,in:RoundedRectangle(cornerRadius:7))
                        }
                    }
                }
            }
            HStack {
                if n.card > 0 {
                    button("‹ Back") { model.book.card -= 1; model.book.retry = false }
                } else if n.completed > 0 {
                    button("‹ Previous signs") { model.book.previousSigns() }
                }
                Spacer()
                if n.quiz {
                    button("Review letters") { model.book.card = 0; model.book.retry = false }
                } else {
                    Text("\(n.card+1) of \(n.cards.count)")
                    button(n.card+1 == n.cards.count ? "Quick check" : "Next letter ›",true) { model.book.advance() }
                }
            }.frame(width:340)
            if failed { button("Couldn’t save · Retry") { model.save() } }
        }
    }
    var practice:some View {
        VStack(spacing:0) {
            HStack {
                button("‹  Back") { navigate(-1) }
                Spacer()
                Text("Cyrillic Signs").font(.system(size:21,weight:.black,design:.serif))
                Spacer()
                button("Next  ›") { navigate(1) }
            }.disabled(loading).frame(height:46)
            Board(n:n,panel:true).frame(height:130)
            HStack {
                Text("Sign \(n.index+1) of \(Street.all.count)")
                Spacer()
                Text(n.lit || n.checked ? n.street.meaning : "Read in Latin letters").foregroundStyle(gold)
                Spacer()
                Text("\(n.solved.count) solved")
            }.font(.system(size:13,weight:.semibold)).frame(height:34)
            if loading {
                Spacer()
                Text(failed ? "Couldn’t open your practice history." : "Opening your practice history…").padding(10)
                if failed { button("Try again",true) { model.load() } }
                Spacer()
            } else {
                HStack {
                    ZStack(alignment:.leading) {
                        if n.draft.isEmpty { Text("Type the sign here").foregroundStyle(ink.opacity(0.78)).padding(.leading,12).allowsHitTesting(false) }
                        TextField("",text:Binding(get:{ n.draft },set:{ value in
                        model.book.group = n.street.level
                        model.book.checked = false
                        model.book.draft = String(value.prefix(128))
                    }))
                        .textFieldStyle(.plain).font(.system(size:18,weight:.medium,design:.monospaced))
                        .foregroundStyle(ink).padding(.horizontal,12).frame(height:38)
                        .focused($focused).onSubmit(submit)
                    }.background(cream.gradient,in:RoundedRectangle(cornerRadius:7))
                        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(focused ? gold : .gray,lineWidth:2))
                    button(n.correct ? "Next sign" : "Check",true,submit)
                        .disabled(Street.clean(n.draft).isEmpty)
                }
                feedback.frame(height:96)
            }
            lesson
            if failed && !loading {
                button("Couldn’t save · Retry") { model.save() }
            } else {
                HStack {
                    Text("To review").foregroundStyle(gold)
                    if n.missed.isEmpty {
                        Text(n.checked ? "No missed letters" : "Missed letters will appear here.")
                    } else {
                        ScrollView(.horizontal,showsIndicators:false) {
                            HStack {
                                ForEach(Street.letters.filter(n.missed.contains),id:\.self) { l in
                                    button(l) {
                                        if let i = Street.groups.firstIndex(where:{$0.contains(l)}) { model.book.group = i }
                                    }
                                }
                            }
                        }
                    }
                    Spacer(minLength:0)
                }.font(.system(size:13,weight:.semibold)).frame(height:44)
            }
        }.padding(.horizontal,18).frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(cream).background(Wall())
    }
    @ViewBuilder var feedback:some View {
        if n.checked {
            let grade = n.street.grade(n.draft)
            VStack(spacing:5) {
                Text(n.correct ? "Correct · "+n.street.answer : grade.extra ? "Remove extra characters · "+n.street.answer : "Try again · "+n.street.answer)
                    .foregroundStyle(n.correct ? mint : gold).font(.headline)
                HStack(spacing:5) {
                    ForEach(n.street.glyphs.indices,id:\.self) { i in
                        VStack(spacing:1) {
                            Text(n.street.glyphs[i]).font(.headline)
                            Text(n.street.tokens[i]).font(.system(size:13,weight:.bold))
                            Text(grade.hits[i] ? "✓" : "×").font(.system(size:13,weight:.bold))
                        }.frame(width:40,height:57).background(ink,in:RoundedRectangle(cornerRadius:5))
                            .foregroundStyle(grade.hits[i] ? mint : gold)
                    }
                }
            }
        } else {
            VStack(spacing:5) {
                Text("Match each letter using the guide below.").font(.headline)
                Text("Tap a letter for its sound. Use the spelling shown.").font(.system(size:13))
            }
        }
    }
    var lesson:some View {
        VStack(spacing:7) {
            HStack {
                button("‹") { model.book.group = (n.group+5)%6 }.accessibilityLabel("Previous letter group")
                Spacer()
                VStack {
                    Text("LETTER GROUP  \(n.group+1) / 6").font(.system(size:11,weight:.bold)).tracking(1.3).foregroundStyle(gold)
                    Text(Street.titles[n.group]).font(.system(size:14,weight:.bold))
                }
                Spacer()
                button("›") { model.book.group = (n.group+1)%6 }.accessibilityLabel("Next letter group")
            }.disabled(loading)
            HStack(spacing:5) {
                ForEach(Street.groups[n.group].map(String.init),id:\.self) { letter in
                    Button { model.book.card = Street.groups[n.group].map(String.init).firstIndex(of:letter) ?? 0; review = true } label: {
                    VStack(spacing:1) {
                        Text(letter+letter.lowercased()).font(.system(size:19,weight:.bold))
                        Text(Street.key[letter] ?? "").font(.system(size:15,weight:.bold,design:.monospaced)).foregroundStyle(mint)
                    }.frame(maxWidth:.infinity).frame(height:52)
                    .background(.black.opacity(0.28),in:RoundedRectangle(cornerRadius:5))
                    }.buttonStyle(.plain)
                }
            }
            Text("Й = j   ·   Ы = y   ·   Ъ = double quote   ·   Ь = apostrophe").font(.system(size:12,weight:.medium))
        }.padding(12).background(ink.gradient,in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(cream.opacity(0.38)))
    }
}
