import SwiftUI
import DockMagicKit

struct ShelfPopup: View {
    let c: PopupContext
    let daily: Element
    @ObservedObject private var practice = Practice.shared
    @State private var selection: Int?
    @State private var studying = false
    @State private var hovered: Int?

    private var item: Element { selection.map { Element.all[$0 - 1] } ?? daily }
    private var playing: Bool {
        if c.isPreview { return ["Symbol quiz","Position quiz","Answer","Results"].contains(c.previewExample ?? "") }
        return studying
    }
    private var quiz: Quiz {
        if !c.isPreview { return practice.quiz }
        var q = Quiz.example(spot:c.previewExample == "Position quiz")
        if c.previewExample == "Answer" { q.choose(9) }
        if c.previewExample == "Results" {
            for _ in 0..<10 { q.choose(q.target.id); q.next() }
        }
        return q
    }
    var body: some View {
        let round = quiz
        VStack(spacing:10) {
            header.frame(width:684,height:40)
            table(round).frame(width:684,height:448)
            Group {
                if playing { answerPanel(round) }
                else { details }
            }
            .frame(width:684,height:124)
            .background(well)
        }
        .foregroundStyle(Color.ivory)
        .buttonStyle(.plain)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background {
            ZStack {
                LinearGradient(colors:[Color(rgb:0x302132),.velvet,Color(rgb:0x251A2A)],startPoint:.topLeading,endPoint:.bottomTrailing)
                RadialGradient(colors:[Color(rgb:0x724454).opacity(0.23),.clear],center:UnitPoint(x:0.38,y:0.23),startRadius:5,endRadius:360)
                RoundedRectangle(cornerRadius:14).strokeBorder(Color.brass.opacity(0.25)).padding(5)
            }
        }
    }
    var well: some View {
        RoundedRectangle(cornerRadius:12)
            .fill(LinearGradient(colors:[Color(rgb:0x392839),Color(rgb:0x211B2B)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(Color.brass.opacity(0.34)))
    }
    var header: some View {
        HStack(spacing:10) {
            Image(systemName:"atom").font(.system(size:24)).foregroundStyle(Color.brass)
            Text("Element Shelf").font(.system(size:25,weight:.semibold,design:.serif))
            Spacer()
            if !playing && item.id != daily.id {
                Button { selection = nil } label: {
                    Label("Today", systemImage:"sun.max").foregroundStyle(Color.brass).font(.system(size:13,weight:.medium))
                        .padding(6)
                }
            }
            HStack(spacing:2) {
                tab("Explore", "square.grid.3x3", !playing) { studying = false }
                tab("Quiz","questionmark.circle",playing) { studying = true; hovered = nil }
            }.padding(3).background(.black.opacity(0.34),in:Capsule())
        }
    }
    func tab(_ label: String,_ icon: String,_ active: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Label(label,systemImage:icon).font(.system(size:13,weight:.semibold))
                .padding(.horizontal,14).frame(height:29)
                .foregroundStyle(active ? Color.velvet : .captionInk)
                .background(active ? Color.brass : .clear,in:Capsule())
                .contentShape(Capsule())
        }
    }

    // Group labels follow the stepped top edge of the table.
    func x(_ col:Int) -> CGFloat { CGFloat(col)*38-19 }
    func y(_ row:Int) -> CGFloat { CGFloat(row)*47-23.5+16+(row > 7 ? 9 : 0) }
    func table(_ q:Quiz) -> some View {
        let testing = playing && !q.finished
        let hidden = testing && q.picked == nil
        let focus = playing ? (q.finished ? 0 : (hidden && q.mode == .symbol ? 0 : q.target.id)) : item.id
        return ZStack(alignment:.topLeading) {
            ForEach(1...18,id:\.self) { col in
                let start = col == 1 || col == 18 ? 1 : col == 2 || col >= 13 ? 2 : 4
                Text(String(col)).font(.system(size:11,weight:.medium)).foregroundStyle(Color.captionInk)
                    .position(x:x(col),y:y(start)-31)
            }
            ForEach(0..<2,id:\.self) { index in
                VStack(spacing:1) {
                    Text(index == 0 ? "57" : "89")
                    Image(systemName:"arrow.down.right")
                    Text(index == 0 ? "71" : "103")
                }.font(.system(size:10,weight:.medium)).foregroundStyle(Color.brass.opacity(0.88))
                    .position(x:x(3),y:y(6+index))
                Text(index == 0 ? "Lanthanides" : "Actinides")
                    .font(.system(size:13,weight:.medium,design:.serif))
                    .foregroundStyle(Color.brass).frame(width:102,alignment:.trailing)
                    .position(x:53,y:y(8+index))
            }
            ForEach(Element.all) { element in
                let selected = focus == element.id
                let covered = hidden && q.mode == .spot
                Button { selection = element.id } label: {
                    Compartment(e:element, selected:selected, hovered:!playing && hovered == element.id, covered:covered)
                }
                .accessibilityLabel(covered ? (selected ? "Identify this position" : "Covered") : element.name)
                .allowsHitTesting(!playing)
                .onHover { inside in
                    if !playing {
                        if inside { hovered = element.id }
                        else if hovered == element.id { hovered = nil }
                    }
                }
                .position(x:x(element.column),y:y(element.row))
            }
            Group {
                if playing { challenge(q) }
                else { featured }
            }.frame(width:370,height:130).position(x:266,y:70)
        }
    }

    var featured: some View {
        HStack(spacing:9) {
            arrow(-1)
            ZStack {
                RadialGradient(colors:[item.tint.opacity(0.25),.clear],center:.center,startRadius:0,endRadius:58)
                Ellipse().fill(RadialGradient(colors:[Color.brass.opacity(0.32),.clear],center:.center,startRadius:0,endRadius:51))
                    .frame(width:103,height:14).offset(y:45)
                DMAnimation(c,fps:8) { time in
                    Cloche(element:item,time:time)
                }.frame(width:96,height:96)
            }.frame(width:104,height:116)
                .help("Illustrated specimen with color-coded lighting")
            VStack(alignment:.leading,spacing:5) {
                Text(daily.id == item.id ? "ELEMENT OF THE DAY" : "SELECTED ELEMENT")
                    .font(.system(size:10.5,weight:.bold)).tracking(1.1).foregroundStyle(Color.brass)
                Text(item.name).font(.system(size:26,weight:.semibold,design:.serif))
                    .lineLimit(1).minimumScaleFactor(0.72)
                Text(item.family).font(.system(size:13,weight:.medium)).foregroundStyle(item.tint)
                if item.id >= 100 {
                    Text("Illustrative sample").font(.system(size:11)).foregroundStyle(Color.captionInk)
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
            arrow(1)
        }
    }
    func arrow(_ step:Int) -> some View {
        Button { selection = (item.id-1+step+118)%118+1 } label: {
            Image(systemName:step < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size:12,weight:.semibold)).foregroundStyle(Color.brass)
                .frame(width:26,height:30).background(.white.opacity(0.065),in:Capsule())
        }.accessibilityLabel(step < 0 ? "Previous element" : "Next element")
    }

    var details: some View {
        HStack(spacing:18) {
            Text(item.symbol).font(.system(size:41,weight:.bold,design:.serif)).foregroundStyle(item.tint)
                .frame(width:80,height:84)
                .background(item.tint.opacity(0.075),in:RoundedRectangle(cornerRadius:9))
                .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(item.tint.opacity(0.4)))
            VStack(alignment:.leading,spacing:10) {
                HStack(spacing:0) {
                    metric("Atomic number",String(item.id))
                    metric(item.weight.hasPrefix("[") ? "Isotope mass number" : "Atomic weight",item.weight)
                    metric("Group", item.row > 7 ? item.family : String(item.column))
                    metric("Period",String(item.period)).frame(width:72)
                }
                HStack(alignment:.top,spacing:7) {
                    Image(systemName:"sparkle").foregroundStyle(Color.brass)
                    Text(item.fact).fixedSize(horizontal:false,vertical:true)
                }.font(.system(size:14)).lineSpacing(2).frame(height:38,alignment:.leading)
            }
        }.padding(.horizontal,20)
    }
    func metric(_ key:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(key).font(.system(size:12,weight:.medium)).foregroundStyle(Color.captionInk)
            Text(value).font(.system(size:18,weight:.semibold,design:.serif)).monospacedDigit()
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}

struct Compartment: View {
    let e: Element
    let selected, hovered, covered: Bool
    var body: some View {
        let edge = selected ? Color.brass : hovered ? e.tint : Color.brass.opacity(0.24)
        VStack(spacing:0) {
            if covered && selected {
                Text("?").font(.system(size:27,weight:.bold,design:.serif)).foregroundStyle(Color.velvet)
            } else {
                Cloche(element:e).frame(width:25,height:25)
                if !covered {
                    Text(e.symbol).font(.system(size:13,weight:.semibold))
                        .foregroundStyle(selected ? Color.ivory : e.tint)
                        .frame(height:17)
                }
            }
        }
        .frame(width:35,height:44)
        .background {
            let box = RoundedRectangle(cornerRadius:5)
            box.fill(Color(rgb:0x100F18))
            box.fill(LinearGradient(colors:[e.tint.opacity(hovered || selected ? 0.37 : 0.115),.clear],startPoint:.top,endPoint:.bottom))
            if covered && selected { box.fill(Color.brass) }
            box.strokeBorder(edge,lineWidth:selected ? 2 : hovered ? 1.5 : 0.65)
                .shadow(color:selected ? Color.brass.opacity(0.45) : .clear,radius:4)
        }
        .contentShape(Rectangle())
    }
}

extension ShelfPopup {
    func challenge(_ q:Quiz) -> some View {
        VStack(spacing:7) {
            HStack(spacing:2) {
                ForEach([Quiz.Mode.symbol,.spot],id:\.self) { mode in
                    tab(mode.rawValue,mode == .symbol ? "textformat" : "scope",q.mode == mode) {
                        if mode != q.mode { practice.update { $0 = Quiz(mode) } }
                    }.help("Start a new \(mode.rawValue.lowercased()) quiz")
                }
            }.padding(3).background(.black.opacity(0.32),in:Capsule())
            if q.finished {
                Text("Round complete").font(.system(size:24,weight:.medium,design:.serif))
                Text("\(q.score) of 10 correct").foregroundStyle(Color.brass)
            } else {
                HStack(spacing:0) {
                    Text(q.mode == .symbol ? "Which element is " : "Which element belongs here?")
                    if q.mode == .symbol {
                        Text(q.target.symbol).font(.system(size:27,weight:.bold,design:.serif)).foregroundStyle(Color.brass)
                        Text("?")
                    }
                }.font(.system(size:18,weight:.medium,design:.serif)).frame(height:33)
                Text("Question \(q.index+1) of 10    ·    \(q.score) correct")
                    .font(.system(size:13,weight:.medium)).foregroundStyle(Color.captionInk)
            }
        }
    }
    @ViewBuilder func answerPanel(_ q:Quiz) -> some View {
        if q.finished {
            HStack(spacing:24) {
                VStack(alignment:.leading,spacing:6) {
                    Text(q.score == 10 ? "Perfect score" : "Review the highlighted answers")
                        .font(.system(size:17,weight:.semibold,design:.serif))
                    HStack(spacing:7) {
                        ForEach(q.questions.indices,id:\.self) { i in
                            let e = Element.all[q.questions[i]-1]
                            let right = q.answers[i] == e.id
                            Button { selection = e.id; studying = false } label: {
                                VStack(spacing:4) {
                                    Text(e.symbol).font(.system(size:14,weight:.semibold))
                                    Image(systemName:right ? "checkmark" : "xmark").font(.system(size:11,weight:.bold))
                                }.frame(width:38,height:47).foregroundStyle(right ? Color(rgb:0x97E2C5) : .brass)
                                    .background(.white.opacity(0.07),in:RoundedRectangle(cornerRadius:6))
                            }.help("Explore \(e.name)")
                        }
                    }
                }
                primary("Play again") { practice.update { $0 = Quiz(q.mode) } }
            }
        } else {
            VStack(spacing:10) {
                HStack(spacing:9) {
                    ForEach(q.choices,id:\.self) { id in
                        let right = q.picked != nil && q.target.id == id
                        let wrong = q.picked == id && !right
                        let color = right ? Color(rgb:0x99F9CE) : wrong ? Color(rgb:0xFF9C90) : .ivory
                        Button { practice.update { $0.choose(id) } } label: {
                            HStack(spacing:4) {
                                if right || wrong { Image(systemName:right ? "checkmark" : "xmark") }
                                Text(Element.all[id-1].name).lineLimit(1).minimumScaleFactor(0.87)
                            }.font(.system(size:14,weight:.semibold)).foregroundStyle(color)
                                .frame(width:156,height:38)
                                .background(color.opacity(0.085),in:RoundedRectangle(cornerRadius:8))
                                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(color.opacity(right || wrong ? 1 : 0.3)))
                        }.allowsHitTesting(q.picked == nil)
                    }
                }
                HStack(spacing:10) {
                    if let picked = q.picked {
                        VStack(alignment:.leading,spacing:2) {
                            Text((picked == q.target.id ? "Correct! " : "The answer is ") + "\(q.target.name) (\(q.target.symbol))")
                                .fontWeight(.semibold).foregroundStyle(Color.brass)
                            Text(q.target.fact).fixedSize(horizontal:false,vertical:true)
                        }
                        Spacer(minLength:0)
                        primary(q.index == 9 ? "Results" : "Next") { practice.update { $0.next() } }
                    } else {
                        Text(q.mode == .spot ? "Choose the name for the gold compartment." : "Choose the name that matches the symbol.")
                            .foregroundStyle(Color.captionInk)
                    }
                }.font(.system(size:13)).frame(width:650,height:50)
            }
        }
    }
    func primary(_ title:String, action:@escaping () -> Void) -> some View {
        Button(action:action) {
            Label(title,systemImage:"arrow.right").font(.system(size:14,weight:.semibold))
                .padding(.horizontal,16).frame(height:36).foregroundStyle(Color.velvet).background(Color.brass,in:Capsule())
        }
    }
}
