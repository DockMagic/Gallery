import SwiftUI
import DockMagicKit

struct Round:Codable {
    var target = 5
    var choices = [2,5,11,18]
    var picked:Int?
    var correct = 0
    var total = 0
    mutating func answer(_ n:Int) {
        guard picked == nil, choices.contains(n), total < Int.max else {return}
        picked = n
        total += 1
        if n == target { correct += 1 }
    }
    mutating func next() {
        target = (0..<26).filter{$0 != target}.randomElement()!
        choices = (Array((0..<26).filter{$0 != target}.shuffled().prefix(3))+[target]).shuffled()
        picked = nil
    }
    var valid:Bool {
        choices.count == 4 && Set(choices).count == 4 && choices.allSatisfy{(0..<26).contains($0)}
        && choices.contains(target) && (picked == nil || choices.contains(picked!))
        && correct >= 0 && correct <= total && total < Int.max
    }
}
struct Logbook:Codable {
    var word = ""
    var round = Round()
    var json:String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func restore(_ json:String)->Self {
        if let saved = try? JSONDecoder().decode(Self.self,from:Data(json.utf8)), saved.round.valid { return saved }
        var fresh = Self()
        fresh.round.next()
        return fresh
    }
}
@MainActor final class Records:ObservableObject {
    static let shared = Records()
    @Published var data = Logbook()
    @Published var ready = false
    var pending:Task<Void,Never>?
    init(preview:String? = nil) {
        if let preview {
            ready = true
            if preview=="Spell" {data.word = "AHOY"}
            if preview=="Long" {data.word = "CIRCUMNAVIGATION"}
            if preview=="Answer" {data.round.answer(11)}
        } else {
            Task {
                do {
                    data = Logbook.restore(try await DM.storageGet("signal-log") ?? "")
                    ready = true
                } catch { ready = true; failed = true }
            }
        }
    }
    @Published var failed = false
    func save() {
        guard ready && !failed else {return}
        let previous = pending, value = data.json
        pending = Task {
            await previous?.value
            do {try await DM.storageSet("signal-log",value)} catch { failed = true }
        }
    }
}

struct Book:View {
    let c:PopupContext
    @ObservedObject var records:Records
    @State var tab:Int
    @State var index:Int
    init(c:PopupContext) {
        self.c = c
        let example = c.previewExample ?? ""
        records = c.isPreview ? Records(preview:example) : Records.shared
        _tab = State(initialValue:["Spell","Blank","Long"].contains(example) ? 1 : ["Quiz","Answer"].contains(example) ? 2 : 0)
        _index = State(initialValue:c.isPreview ? 25 : daily(Date()))
    }
    var body:some View {
        VStack(spacing:16) {
            HStack {
                Text("Signal Flags").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                HStack(spacing:3) {
                    ForEach(0..<3) { k in
                        Button {tab = k} label:{
                            Text(["Browse","Spell","Quiz"][k]).font(.system(size:13,weight:.semibold))
                                .padding(.horizontal,12).frame(height:31)
                                .foregroundStyle(tab==k ? linen : ink)
                                .background(tab==k ? ink : .clear,in:RoundedRectangle(cornerRadius:7))
                        }
                    }
                }.padding(3).background(ink.opacity(0.08),in:RoundedRectangle(cornerRadius:10))
            }
            if tab==0 { browse }
            else if !records.ready { VStack(spacing:12) { Flag(i:index,mast:true).frame(width:108,height:108); Text("Opening your logbook…") }.frame(maxHeight:.infinity) }
            else if tab==1 { spell }
            else { quiz }
        }
        .buttonStyle(.plain).foregroundStyle(ink).padding(20)
        .frame(width:c.size.width,height:c.size.height)
        .background(linen)
        .overlay(alignment:.bottom) {
            if records.failed {Text("Local saving unavailable").font(.system(size:11)).foregroundStyle(rust).padding(.bottom,3)}
        }
    }
    func arrow(_ delta:Int)->some View {
        Button {index = (index+26+delta)%26} label:{
            Image(systemName:delta<0 ? "arrow.left":"arrow.right").font(.system(size:16,weight:.semibold))
                .frame(width:54,height:32).background(ink.opacity(0.09),in:Capsule())
        }.accessibilityLabel(delta<0 ? "Previous flag":"Next flag")
    }
    var browse:some View {
        VStack(spacing:13) {
            HStack(spacing:28) {
                Flag(i:index,animate:!c.isPreview,mast:true).frame(width:178,height:178)
                    .shadow(color:ink.opacity(0.19),radius:3,y:3)
                VStack(spacing:4) {
                    Text(letter(index)).font(.system(size:68,weight:.black,design:.serif))
                    Text(names[index]).font(.system(size:23,weight:.semibold,design:.serif)).foregroundStyle(rust)
                    HStack(spacing:12){arrow(-1);arrow(1)}.padding(.top,10)
                }.frame(width:172)
            }.frame(maxHeight:.infinity)
            Rectangle().fill(ink.opacity(0.23)).frame(height:1)
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:3),count:13),spacing:5) {
                ForEach(0..<26) { n in
                    Button { index = n } label:{
                        VStack(spacing:4) {
                            Flag(i:n).frame(width:21,height:21)
                            Text(letter(n)).font(.system(size:12,weight:.bold)).foregroundStyle(n==index ? linen : ink)
                        }.frame(maxWidth:.infinity).frame(height:51)
                            .background(n==index ? ink : .clear,in:RoundedRectangle(cornerRadius:6)).contentShape(Rectangle())
                    }.accessibilityLabel(names[n]).help(names[n])
                }
            }
        }
    }
    var spell:some View {
        let word = records.data.word
        let flags = letters(word)
        return VStack(spacing:14) {
            HStack {
                TextField("",text:Binding(get:{records.data.word},set:{ records.data.word=$0;records.save() }),prompt:Text("Type a word").foregroundColor(ink.opacity(0.65)))
                    .textFieldStyle(.plain).font(.system(size:19,weight:.medium)).environment(\.colorScheme,.light)
                Button("Clear"){ records.data.word="";records.save() }.foregroundStyle(rust).disabled(word.isEmpty)
            }.padding(12).background(.white.opacity(0.7),in:RoundedRectangle(cornerRadius:9))
            Text("Only letters A–Z are hoisted.").font(.system(size:13,weight:.medium))
            if flags.isEmpty {
                VStack(spacing:12) {
                    HStack(spacing:10) {
                        ForEach([18,4,0],id:\.self) { n in Flag(i:n,mast:true).frame(width:60,height:60) }
                    }
                    Text("Try “SEA”").font(.system(size:22,weight:.bold,design:.serif))
                }.frame(maxHeight:.infinity)
            } else {
                let count = flags.count<=4 ? flags.count : (flags.count > 12 ? 8 : 6)
                let width = min(116,406/CGFloat(count))
                ScrollView {
                    LazyVStack(spacing:16) {
                        ForEach(0..<((flags.count+count-1)/count),id:\.self) { row in
                            HStack(spacing:0) {
                                ForEach(row*count..<min(flags.count,(row+1)*count),id:\.self){ k in
                                    VStack(spacing:6) {
                                        VStack(spacing:0) {
                                            HStack { Rectangle().frame(width:2);Spacer();Rectangle().frame(width:2) }
                                                .frame(width:width*0.7,height:7).foregroundStyle(ink)
                                            Flag(i:flags[k],animate:!c.isPreview,hanging:true).frame(width:width,height:width).padding(.top,-width*0.07)
                                        }
                                        Text(letter(flags[k])).font(.system(size:21,weight:.bold,design:.serif))
                                    }
                                }
                            }.padding(.horizontal,6).overlay(alignment:.top){Capsule().fill(ink).frame(height:2)}
                        }
                    }.padding(.vertical,8).frame(minHeight:233)
                }
            }
        }
    }
    var quiz:some View {
        let q = records.data.round
        return VStack(spacing:12) {
            HStack {
                Text("Which letter is this?").font(.system(size:20,weight:.bold,design:.serif))
                Spacer()
                Text("\(q.correct) of \(q.total) correct").font(.system(size:14,weight:.medium))
            }
            Flag(i:q.target,animate:!c.isPreview,mast:true).frame(width:162,height:162)
            HStack(spacing:10) {
                ForEach(q.choices,id:\.self) { n in
                    let marked = q.picked != nil && n==q.target
                    Button {records.data.round.answer(n);records.save()} label:{
                        Text(letter(n)).font(.system(size:24,weight:.bold,design:.serif))
                            .frame(maxWidth:.infinity).frame(height:47)
                            .foregroundStyle(marked || q.picked==n ? linen : ink)
                            .background(marked ? ink : q.picked==n ? rust : ink.opacity(0.09),in:RoundedRectangle(cornerRadius:9))
                    }
                }
            }
            HStack {
                if let pick = q.picked {
                    Text((pick==q.target ? "Correct!  " : "It’s  ")+letter(q.target)+" · "+names[q.target]).font(.system(size:16,weight:.semibold))
                    Spacer()
                    Button {records.data.round.next();records.save()} label:{
                        Text("Next flag →").padding(.horizontal,16).frame(height:34).foregroundStyle(linen).background(ink,in:Capsule())
                    }
                } else {Text("Choose one of the four letters.").font(.system(size:14))}
            }.frame(height:36)
        }.frame(maxHeight:.infinity)
    }
}
