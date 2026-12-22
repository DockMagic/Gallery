import SwiftUI
import DockMagicKit
import Combine

let words = ["Tired","Sad","Calm","Lonely","Content","Proud","Unsure","Hopeful","Anxious","Irritated","Excited","Joyful"]
let ink = Color(red:0.17,green:0.20,blue:0.16)
let moss = Color(red:0.27,green:0.36,blue:0.21)
let paper = Color(red:0.97,green:0.96,blue:0.92)
struct Stone: Codable, Equatable {
    let mood:Int
    let level:Int
    var valid:Bool { words.indices.contains(mood) && (1...5).contains(level) }
    var label:String { "\(words[mood]), \(level) out of 5" }
}
typealias Journal = [String:[Stone]]
func days(_ date:Date, zone:TimeZone = .current) -> [String] {
    var cal = Calendar(identifier:.gregorian)
    cal.timeZone = zone
    return (-7...0).map { offset in
        let d = cal.date(byAdding:.day,value:offset,to:date) ?? date
        let p = cal.dateComponents([.year,.month,.day],from:d)
        return String(format:"%04d-%02d-%02d",p.year!,p.month!,p.day!)
    }
}
func unpack(_ raw:String) -> Journal? {
    guard let j = try? JSONDecoder().decode(Journal.self,from:Data(raw.utf8)),
          j.values.allSatisfy({ $0.allSatisfy(\.valid) }) else { return nil }
    return j
}
func pack(_ j:Journal) throws -> String { String(decoding:try JSONEncoder().encode(j),as:UTF8.self) }
func changed(_ j:Journal,_ keys:[String],_ stone:Stone?) -> Journal {
    var next = j.filter { keys.contains($0.key) }
    guard let today = keys.last else { return j }
    if let stone {
        if stone.valid { next[today,default:[]].append(stone) }
    } else { _ = next[today]?.popLast() }
    return next
}
@MainActor final class Garden:ObservableObject {
    static let shared = Garden()
    @Published var journal:Journal = [:]
    @Published var ready = false
    @Published var issue = ""
    @Published var busy = false
    init(){ Task { await load() } }
    func load() async {
        issue = ""
        do {
            let raw = try await DM.storageGet("trays") ?? "{}"
            guard let data = unpack(raw) else { issue = "Unreadable trays"; return }
            journal = data
            ready = true
        } catch { issue = "Couldn’t load" }
    }
    func edit(_ stone:Stone?, done:@escaping ()->Void) {
        guard ready && !busy else { return }
        busy = true
        issue = ""
        let next = changed(journal,days(.now),stone)
        Task {
            defer { busy = false }
            do {
                try await DM.storageSet("trays",try pack(next))
                journal = next
                done()
            } catch { issue = "Couldn’t save" }
        }
    }
}
func sample(_ keys:[String]) -> Journal {
    var j:Journal = [:]
    for (i,n) in [3,2,4,1,0,3,2,5].enumerated() {
        j[keys[i]] = (0..<n).map { k in
            let m = i == 7 ? [0,8,5,4,2][k] : (i*5+k*3)%12
            return Stone(mood:m,level:1+(i+k*2)%5)
        }
    }
    return j
}
struct FeelingStones:DockWidget {
    let id = "feeling-stones"
    let name = "Feeling Stones"
    let symbol = "leaf.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .wide }
    var previewStates:[PreviewState] { [.empty,.loading] }
    var previewExamples:[String] { ["Irritated"] }
    var popupSizing:PopupSizing {
        let s = CGSize(width:580,height:568)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { StoneTile(c:c) }
    func popup(_ c:PopupContext)->some View { Panel(c:c) }
}

struct Pebble:View {
    let mood:Int
    var title:String? = nil
    var selected = false
    var level:Int? = nil
    var body:some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let rgb = [0x737579,0x536675,0x63784c,0x696075,0x66745e,0x886944,0x6b7068,0x467367,0x565568,0x8d5141,0x966339,0x73813e][mood]
            let base = Color(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
            func p(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x*w,y:y*h) }
            let a = CGFloat(mood%4)*0.05
            var path = Path()
            path.move(to:p(0.04,0.59))
            path.addCurve(to:p(0.42+a,0.07),control1:p(0.06,0.23),control2:p(0.21+a,0.08))
            path.addCurve(to:p(0.96,0.56),control1:p(0.79,0.04),control2:p(0.92,0.21+a))
            path.addCurve(to:p(0.52,0.93),control1:p(1,0.87),control2:p(0.75,0.94))
            path.addCurve(to:p(0.04,0.59),control1:p(0.26,0.92),control2:p(0.02,0.94-a))
            if selected { g.stroke(path,with:.color(moss),lineWidth:6) }
            g.drawLayer { layer in
                layer.addFilter(.shadow(color:.black.opacity(0.26),radius:1,y:1.5))
                layer.fill(path,with:.color(base))
            }
            g.clip(to:path)
            g.fill(path,with:.radialGradient(Gradient(colors:[.white.opacity(0.31),.clear,.black.opacity(0.45)]),center:p(0.39,0.19),startRadius:0,endRadius:h*0.91))
            for i in 0..<64 {
                let x = CGFloat((i*73+mood*7)%101)/101
                let y = CGFloat((i*i*37+7)%103)/103
                if y>0.29 && y<0.73 && x>0.1 && x<0.9 { continue }
                g.fill(Path(ellipseIn:CGRect(x:w*x,y:h*y,width:w*0.018,height:h*0.032)),with:.color((i%2==0 ? Color.white : .black).opacity(0.17)))
            }
            if selected { g.stroke(path,with:.color(paper),lineWidth:4) }
            if let title {
                g.draw(Text(title).font(.system(size:14,weight:.semibold,design:.serif)).foregroundColor(.white),at:p(0.5,level == nil ? 0.52 : 0.44))
                if let level {
                    for i in 0..<5 {
                        let dot = Path(ellipseIn:CGRect(x:w/2+CGFloat(i-2)*6-1.7,y:h*0.73-1.7,width:3.4,height:3.4))
                        g.fill(dot,with:.color(.white.opacity(i<level ? 1 : 0.25)))
                    }
                }
            } else {
                let happy = [4,5,7,10,11].contains(mood)
                for x:CGFloat in [0.34,0.66] {
                    var eye = Path()
                    eye.move(to:p(x-0.059,0.46))
                    let bend:CGFloat = mood == 9 ? (x<0.5 ? 0.1 : -0.1) : 0
                    eye.addQuadCurve(to:p(x+0.059,0.46+bend),control:p(x,happy ? 0.31 : 0.58))
                    g.stroke(eye,with:.color(.white),style:StrokeStyle(lineWidth:max(1,h*0.052),lineCap:.round))
                }
                var lip = Path()
                lip.move(to:p(0.425,0.65))
                lip.addQuadCurve(to:p(0.575,0.65),control:p(0.5,happy || mood==2 ? 0.77 : mood==0 ? 0.65 : 0.54))
                g.stroke(lip,with:.color(.white),style:StrokeStyle(lineWidth:max(1,h*0.047),lineCap:.round))
            }
        }
    }
}
struct StoneTile:View {
    let c:TileContext
    @ObservedObject var model = Garden.shared
    var body:some View {
        let extra = c.previewExample == "Irritated"
        let stone = c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? nil : Stone(mood:extra ? 9 : 2,level:4)) : model.journal.keys.sorted().reversed().compactMap{ model.journal[$0]?.last }.first
        let loading = c.isPreview ? c.previewState == .loading : !model.ready && model.issue.isEmpty
        let label = stone.map{words[$0.mood]} ?? (loading ? "Opening" : "Feelings")
        let w = c.size.width, h = c.size.height
        let show = w >= 49 && h >= 34
        let font = min(w/(label.count>6 ? 4.95 : 3.95),h*0.33)
        let d = min(w*0.86,(h-(show ? font*1.24 : 0))*1.32)
        VStack(spacing:0){
            if c.tier == .compact && !show {
                Text(label).font(.system(size:max(10,min(h*0.5,w/(label.count>6 ? 4.15 : 3.45))),weight:.semibold).width(.condensed)).foregroundStyle(.white)
            } else if stone != nil {
                Pebble(mood:stone!.mood).frame(width:d,height:d*0.74)
            } else {
                Image(systemName:loading ? "leaf" : "leaf.fill").resizable().scaledToFit().foregroundStyle(Color(red:0.77,green:0.86,blue:0.56)).frame(width:d*0.71,height:d*0.66)
            }
            if show { Text(label).font(.system(size:max(10,font),weight:.semibold,design:.rounded)).foregroundStyle(.white).shadow(radius:1) }
        }.frame(width:w,height:h).tileValue(stone?.label ?? label)
    }
}

struct Sand:View {
    let stones:[Stone]
    var mini = false
    var pulse = 0
    @State var wave:CGFloat = 1
    @Environment(\.accessibilityReduceMotion) var reduced
    func point(_ i:Int,_ size:CGSize)->CGPoint {
        if mini { return CGPoint(x:size.width*(i%2==0 ? 0.29 : 0.71),y:size.height*(i<2 ? 0.29 : 0.71)) }
        return CGPoint(x:size.width*(CGFloat(i%6)+0.5)/6,y:size.height*(i<6 ? 0.29 : 0.71)+CGFloat((i*7)%5-2)*2)
    }
    var body:some View {
        GeometryReader { geo in
            let s = geo.size
            ZStack(alignment:.topLeading){
                Canvas { g,size in
                    let step:CGFloat = mini ? 5 : 8
                    var lines = Path()
                    for y in stride(from:CGFloat(2),to:size.height+2,by:step) {
                        for x in stride(from:CGFloat(0),through:size.width+3,by:3) {
                            var v = y + sin(x/43+y/50)*step*0.45
                            for i in stones.indices {
                                let center = point(i,size)
                                let dx = (center.x-x)/(mini ? 14 : 47)
                                let dy = (y-center.y)/(mini ? 9 : 24)
                                v += dy*exp(-dx*dx*2-dy*dy*1.5)*(mini ? 8 : 31)
                            }
                            let pt = CGPoint(x:x,y:v)
                            if x==0 { lines.move(to:pt) } else { lines.addLine(to:pt) }
                        }
                    }
                    g.stroke(lines,with:.color(.brown.opacity(0.25)),lineWidth:1.2)
                    g.translateBy(x:0,y:1.4)
                    g.stroke(lines,with:.color(.white.opacity(0.66)),lineWidth:1)
                }
                if !mini, let last = stones.indices.last, pulse>0 {
                    ForEach(0..<3,id:\.self){ n in
                        Ellipse().stroke(moss.opacity(0.52),lineWidth:1.4)
                            .frame(width:84,height:42)
                            .scaleEffect(1+wave*(0.4+CGFloat(n)*0.34))
                            .opacity(1-wave).position(point(last,s))
                    }
                }
                ForEach(stones.indices,id:\.self){ i in
                    let item = stones[i]
                    let w = mini ? CGFloat(17+item.level*2) : CGFloat(79+item.level*2)
                    Pebble(mood:item.mood,title:mini ? nil : words[item.mood],level:mini ? nil : item.level)
                        .frame(width:w,height:mini ? w*0.74 : CGFloat(35+item.level*2))
                        .position(point(i,s)).help(item.label).accessibilityLabel(item.label)
                }
            }
        }
        .background(LinearGradient(colors:[Color(red:0.86,green:0.82,blue:0.72),Color(red:0.94,green:0.91,blue:0.83)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .overlay(RoundedRectangle(cornerRadius:mini ? 9 : 16).strokeBorder(.brown.opacity(0.2),lineWidth:1.5))
        .clipShape(RoundedRectangle(cornerRadius:mini ? 9 : 16))
        .task(id:pulse){
            guard pulse>0 && !mini && !reduced else { return }
            wave = 0
            try? await Task.sleep(for:.milliseconds(30))
            if !Task.isCancelled { withAnimation(.easeOut(duration:1.8)){ wave = 1 } }
        }
    }
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var model = Garden.shared
    @State var choice:Int?
    @State var strength:Int?
    @State var history:String?
    @State var back = 0
    @State var pulse = 0
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)){ time in
            let keys = days(time.date)
            let empty = c.isPreview && c.previewState == .empty
            let loading = c.isPreview ? c.previewState == .loading : !model.ready
            let data = c.isPreview ? (empty || loading ? [:] : sample(keys)) : model.journal
            let picked = c.isPreview && !empty && !loading ? (c.previewExample == "Irritated" ? 9 : 5) : choice
            let rating = c.isPreview && picked != nil ? 3 : strength
            let today = keys[7]
            let key = history ?? today
            let list = c.isPreview && c.previewExample == "Irritated" ? Array(repeating:Stone(mood:9,level:1),count:12) : data[key] ?? []
            let pages = max(1,(list.count+11)/12)
            let index = max(0,pages-1-back)
            let visible = Array(list.dropFirst(index*12).prefix(12))
            VStack(spacing:0){
                HStack {
                    Image(systemName:"leaf.fill").foregroundStyle(moss)
                    Text("Feeling Stones").font(.system(size:23,weight:.medium,design:.serif))
                    Spacer()
                    if !c.isPreview && !model.issue.isEmpty {
                        Text(model.issue)
                        if loading { Button("Retry"){ Task { await model.load() } } }
                    } else if loading { Text("Opening trays") }
                    else {
                        Text(history == nil ? "Today" : key)
                        Text("·  \(list.count) " + (list.count == 1 ? "stone" : "stones"))
                        if pages>1 {
                            Button("Earlier"){ back += 1 }.disabled(index==0)
                            Button("Later"){ back -= 1 }.disabled(back==0)
                        }
                        if history != nil { Button("Today"){ history = nil; back = 0 } }
                        else if !list.isEmpty {
                            Button("Undo"){ model.edit(nil){ back = 0; pulse = 0 } }.disabled(model.busy)
                        }
                    }
                }.frame(height:32)
                Sand(stones:visible,pulse:pulse).frame(height:112).padding(.top,10)
                HStack {
                    Text("How do you feel?").font(.system(size:18,weight:.medium,design:.serif))
                    Spacer()
                    Text("Choose a stone").foregroundStyle(moss)
                }.frame(height:40)
                picker(picked)
                controls(picked,rating,loading)
                Divider()
                HStack{
                    Text("Past seven days").font(.system(size:17,weight:.medium,design:.serif))
                    Spacer()
                    Text("First four stones · Select a day to explore").foregroundStyle(moss)
                }.frame(height:40)
                week(keys,data,Calendar.current.component(.weekday,from:time.date))
            }
            .buttonStyle(.plain).font(.system(size:13)).foregroundStyle(ink)
            .padding(.horizontal,20).frame(width:580,height:568).background(paper)
            .onChange(of:today){ _,_ in history = nil; back = 0; pulse = 0 }
        }
    }

    @ViewBuilder func picker(_ picked:Int?) -> some View {
                ForEach(0..<3,id:\.self){ row in
                    HStack(spacing:6){
                        Text(["Low energy","Steady energy","High energy"][row]).frame(width:102,alignment:.leading)
                        ForEach(0..<4,id:\.self){ col in
                            let m = row*4+col
                            Button {
                                choice = m
                                history = nil
                                back = 0
                            } label:{
                                Pebble(mood:m,title:words[m],selected:picked==m)
                                    .frame(height:47).contentShape(Rectangle())
                            }.accessibilityLabel(words[m]).accessibilityAddTraits(picked==m ? .isSelected : [])
                        }
                    }.frame(height:50)
                }
    }
    func controls(_ picked:Int?,_ rating:Int?,_ loading:Bool) -> some View {
                HStack(spacing:6){
                    Text("Strength").fontWeight(.medium).frame(width:102,alignment:.leading)
                    ForEach(1...5,id:\.self){ n in
                        Button { strength = n } label:{
                            Text("\(n)").font(.system(size:14,weight:.semibold))
                                .frame(width:31,height:31)
                                .foregroundStyle(rating==n ? paper : ink)
                                .background(rating==n ? moss : ink.opacity(0.08),in:Circle())
                        }.accessibilityAddTraits(rating==n ? .isSelected : [])
                    }
                    Text(rating.map{["Faint","Mild","Moderate","Strong","Intense"][$0-1]} ?? "1 to 5").frame(maxWidth:.infinity)
                    Button {
                        if let m = choice, let n = strength {
                            model.edit(Stone(mood:m,level:n)){
                                history = nil; back = 0; pulse += 1; choice = nil; strength = nil
                            }
                        }
                    } label:{
                        Text("Place stone").fontWeight(.semibold).foregroundStyle(paper)
                            .frame(width:126,height:35).background(moss,in:Capsule())
                    }.disabled(loading || picked==nil || rating==nil || model.busy)
                    .opacity(picked==nil || rating==nil ? 0.66 : 1)
                }.frame(height:59)
    }
    func week(_ keys:[String],_ data:Journal,_ weekday:Int) -> some View {
        HStack(spacing:8){
            ForEach(0..<7,id:\.self){ i in
                dayButton(keys[i],data[keys[i]] ?? [],(weekday-1+i)%7)
            }
        }
    }
    func dayButton(_ day:String,_ all:[Stone],_ index:Int) -> some View {
        let label = ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"][index]+"  "+String(day.suffix(2))
        return Button { history = day; back = 0; pulse = 0 } label:{
            VStack(spacing:5){
                Sand(stones:Array(all.prefix(4)),mini:true).frame(height:55)
                    .overlay(RoundedRectangle(cornerRadius:9).stroke(history==day ? moss : Color.clear,lineWidth:2))
                Text(label).font(.system(size:12,weight:.medium))
            }.contentShape(Rectangle())
        }.help("\(all.count) stones")
    }
}
