import SwiftUI
import DockMagicKit

struct ActionStyle: ButtonStyle {
    var primary = false
    var selected = false
    var height: CGFloat = 34
    var expand = false
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: height*0.29,style:.continuous)
        configuration.label
            .font(.system(size:primary ? 16 : 14,weight:.semibold,design:.rounded))
            .padding(.horizontal,12)
            .frame(maxWidth:expand ? .infinity : nil).frame(height:height)
            .foregroundStyle(primary ? Color.ink : selected ? Color.pool : .white)
            .background(shape.fill(primary ? Color.pool : selected ? Color(0x103d59) : Color(0x142b46)))
            .overlay(shape.strokeBorder(selected ? Color.pool : Color.white.opacity(0.105)))
            .opacity(configuration.isPressed ? 0.65 : 1)
            .contentShape(shape)
    }
}

struct Keys: View {
    var selection = Set<String>()
    var errors: [String:Int] = [:]
    var toggle: ((String)->Void)?
    var body: some View {
        VStack(spacing:6) {
            ForEach(Lexicon.rows,id:\.self) { row in
                HStack(spacing:6) {
                    ForEach(row.map(String.init),id:\.self) { key in
                        if let toggle {
                            Button { toggle(key) } label: { cap(key) }
                                .buttonStyle(.plain)
                                .accessibilityValue(selection.contains(key) ? "Selected" : "Off")
                        } else {
                            cap(key).help("\(key.uppercased()) · \(errors[key] ?? 0) missed")
                        }
                    }
                }
            }
        }.frame(maxWidth:.infinity)
    }
    func cap(_ key: String) -> some View {
        let hot = errors[key] ?? 0
        let selected = selection.contains(key)
        let weight = Double(hot)/Double(errors.values.max() ?? 1)
        let shape = RoundedRectangle(cornerRadius:7,style:.continuous)
        return Text(key.uppercased())
            .font(.system(size:15,weight:.semibold,design:.rounded))
            .foregroundStyle(selected || weight>0.48 ? Color.ink : .white)
            .frame(width:41,height:32)
            .background {
                shape.fill(Color(0x182e49))
                shape.fill(selected ? Color.pool : Color.coral.opacity(hot == 0 ? 0 : 0.26+0.74*weight))
                shape.strokeBorder(hot>0 ? Color.coral : .white.opacity(0.12))
            }.contentShape(shape)
    }
}

struct Setup: View {
    var book: Logbook
    var results: ()->Void
    var change: (Logbook)->Void
    var start: ()->Void
    var body: some View {
        VStack(spacing:0) {
            ZStack {
                WindowGlass()
                WaterMark(size:136).offset(y:-1)
                VStack {
                    HStack {
                        Text("Type Drops").font(.system(size:25,weight:.bold,design:.rounded))
                        Spacer()
                        Button(action:results) { Label("Results",systemImage:"chart.xyaxis.line") }.buttonStyle(ActionStyle())
                    }
                    Spacer()
                    Text("Type each word before it reaches the sill.")
                        .font(.system(size:16,weight:.medium,design:.rounded))
                }.padding(.horizontal,24).padding(.top,18).padding(.bottom,9)
            }.frame(height:202)
            VStack(alignment:.leading,spacing:0) {
                HStack {
                    Text("Rain speed")
                    Spacer()
                    Label("60 seconds",systemImage:"stopwatch").font(.system(size:13,weight:.medium)).foregroundStyle(Color.mist)
                }.frame(height:22).padding(.bottom,9)
                HStack(spacing:8) {
                    ForEach(Rain.allCases,id:\.self) { level in
                        Button {
                            var b = book
                            b.rain = level
                            change(b)
                        } label: {
                            Label(level.rawValue,systemImage:level.icon)
                        }.buttonStyle(ActionStyle(selected:book.rain==level,height:41,expand:true))
                    }
                }
                HStack {
                    Text("Focus letters")
                    Spacer()
                    if book.keys.isEmpty {
                        Text("Pick keys or practise all").font(.system(size:13,weight:.medium)).foregroundStyle(Color.mist)
                    } else {
                        Button("Clear selection") {
                            var b = book
                            b.keys = []
                            change(b)
                        }.buttonStyle(.plain).foregroundStyle(Color.pool).font(.system(size:14,weight:.medium))
                    }
                }.frame(height:24).padding(.top,17).padding(.bottom,9)
                Keys(selection:book.keys) { key in
                    var b = book
                    if !b.keys.insert(key).inserted { b.keys.remove(key) }
                    change(b)
                }
                Spacer(minLength:10)
                Button(action:start) {
                    Label("Start practice",systemImage:"play.fill")
                }.buttonStyle(ActionStyle(primary:true,height:45,expand:true)).keyboardShortcut(.defaultAction)
            }.font(.system(size:15,weight:.semibold)).padding(.horizontal,24).padding(.top,16).padding(.bottom,22)
        }
    }
}

struct History: View {
    let scores: [Score]
    @State var offset = 0
    var body: some View {
        let end = max(1,scores.count-offset)
        let start = max(0,end-12)
        let slice = Array(scores[start..<end])
        let speeds = slice.map(\.wpm)
        let top = max(10,Int(ceil(Double(speeds.max() ?? 0)/10))*10)
        VStack(spacing:7) {
            HStack(spacing:6) {
                Text("Speed history").font(.system(size:16,weight:.semibold))
                Text("WPM").foregroundStyle(Color.mist)
                Spacer()
                if scores.count > 12 {
                    Button { offset = min(scores.count-12,offset+11) } label: { Image(systemName:"chevron.left").frame(width:24,height:24) }
                        .disabled(start==0).accessibilityLabel("Earlier rounds")
                }
                Text(start+1 == end ? "Round \(end)" : "Rounds \(start+1)–\(end)").foregroundStyle(Color.mist)
                if scores.count > 12 {
                    Button { offset = max(0,offset-11) } label: { Image(systemName:"chevron.right").frame(width:24,height:24) }
                        .disabled(offset==0).accessibilityLabel("Later rounds")
                }
            }.buttonStyle(.plain).frame(height:25)
            HStack(spacing:9) {
                VStack(alignment:.trailing) {
                    Text("\(top)")
                    Spacer()
                    Text("\(top/2)")
                    Spacer()
                    Text("0")
                }.foregroundStyle(Color.mist).monospacedDigit()
                Canvas { g,size in
                    let w = size.width-10, h = size.height-10
                    g.translateBy(x:5,y:5)
                    for f in [0.0,0.5,1.0] {
                        var line = Path()
                        line.move(to:.init(x:0,y:h*f))
                        line.addLine(to:.init(x:w,y:h*f))
                        g.stroke(line,with:.color(.mist.opacity(0.2)),style:StrokeStyle(lineWidth:1,dash:[3,4]))
                    }
                    let points = speeds.enumerated().map { i,n in
                        CGPoint(x:w*CGFloat(i)/CGFloat(max(1,speeds.count-1)),y:h*(1-CGFloat(n)/CGFloat(top)))
                    }
                    var path = Path()
                    path.addLines(points)
                    var fill = path
                    fill.addLine(to:.init(x:points.last?.x ?? 0,y:h))
                    fill.addLine(to:.init(x:0,y:h))
                    fill.closeSubpath()
                    g.fill(fill,with:.linearGradient(Gradient(colors:[.pool.opacity(0.32),.pool.opacity(0.02)]),startPoint:.zero,endPoint:.init(x:0,y:h)))
                    g.stroke(path,with:.color(.pool),style:StrokeStyle(lineWidth:2.4,lineJoin:.round))
                    for p in points {
                        let dot = Path(ellipseIn:CGRect(x:p.x-3,y:p.y-3,width:6,height:6))
                        g.fill(dot,with:.color(.ink))
                        g.stroke(dot,with:.color(.pool),lineWidth:2)
                    }
                }.padding(.vertical,3)
            }.frame(height:85)
                .accessibilityLabel("Words per minute by round, " + speeds.map(String.init).joined(separator:", "))
        }.font(.system(size:13,weight:.medium))
    }
}

struct Results: View {
    let book: Logbook
    var back: ()->Void
    var repeatRound: ()->Void
    var focus: (Set<String>)->Void
    func stat(_ title: String,_ value: String,_ accent: Color = .white) -> some View {
        VStack(alignment:.leading,spacing:2) {
            Text(value).font(.system(size:32,weight:.bold,design:.rounded)).monospacedDigit().foregroundStyle(accent)
            Text(title).foregroundStyle(Color.mist).font(.system(size:13,weight:.medium))
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Button(action:back) { Label("Practice",systemImage:"chevron.left") }.buttonStyle(ActionStyle())
                Spacer()
                if let s = book.scores.last {
                    Text("Last round · \(s.stamp)").foregroundStyle(Color.mist)
                }
            }
            if let s = book.scores.last {
                Spacer()
                HStack(spacing:0) {
                    stat("WPM", "\(s.wpm)", .pool)
                    stat("Accuracy",s.accuracy.map { "\($0)%" } ?? "—")
                    stat("Caught","\(s.caught)")
                    stat("At sill","\(s.lost)")
                }.padding(.vertical,12).padding(.leading,18)
                    .background(RoundedRectangle(cornerRadius:13).fill(Color(0x102845)))
                Spacer()
                HStack {
                    Text("Missed keys").font(.system(size:16,weight:.semibold))
                    Spacer()
                    if s.errors.isEmpty {
                        Text(s.accuracy == nil ? "No letters typed" : "No mistakes").foregroundStyle(Color.mist)
                    } else {
                        Text("Fewer").foregroundStyle(Color.mist)
                        ForEach(1...4,id:\.self) { n in
                            RoundedRectangle(cornerRadius:3).fill(Color.coral.opacity(Double(n)/4)).frame(width:13,height:13)
                        }
                        Text("More").foregroundStyle(Color.mist)
                    }
                }.padding(.bottom,10)
                Keys(errors:s.errors)
                Spacer()
                History(scores:book.scores)
                Spacer()
                HStack(spacing:10) {
                    if !s.errors.isEmpty {
                        Button("Practise missed keys") { focus(Set(s.errors.keys)) }.buttonStyle(ActionStyle(height:44,expand:true))
                    }
                    Button(action:repeatRound) { Label("Play again",systemImage:"arrow.clockwise") }
                        .buttonStyle(ActionStyle(primary:true,height:44,expand:true)).keyboardShortcut(.defaultAction)
                }
            } else {
                Spacer()
                WaterMark(size:152)
                Text("Your first round awaits").font(.system(size:24,weight:.bold,design:.rounded)).padding(.top,24)
                Text("Finish a minute to see your speed, accuracy,\nmissed keys and progress here.")
                    .font(.system(size:15)).foregroundStyle(Color.mist).multilineTextAlignment(.center).padding(.top,8)
                Spacer()
                Button("Start practice",action:repeatRound).buttonStyle(ActionStyle(primary:true,height:45,expand:true))
            }
        }.padding(.horizontal,24).padding(.vertical,22).font(.system(size:14,weight:.medium))
    }
}
