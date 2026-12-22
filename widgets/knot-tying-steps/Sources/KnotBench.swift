import DockMagicKit
import SwiftUI
import Combine

struct Record:Codable {
    var index=0
    var steps=lessons.map{_ in 0}
    var learned=Set<Int>()
    var step:Int { steps[index] }
    mutating func move(_ n:Int) {steps[index]=min(max(0,n),lessons[index].lines.count-1)}
    mutating func toggle() {
        if !learned.insert(index).inserted {learned.remove(index)}
    }
    var encoded:String { (try? JSONEncoder().encode(self).base64EncodedString()) ?? "" }
    static func read(_ string:String)->Record {
        guard let data=Data(base64Encoded:string), let r=try? JSONDecoder().decode(Self.self,from:data),
              lessons.indices.contains(r.index), r.steps.count==lessons.count,
              r.learned.allSatisfy({lessons.indices.contains($0)}),
              r.steps.indices.allSatisfy({lessons[$0].lines.indices.contains(r.steps[$0])}) else {return Record()}
        return r
    }
}
@MainActor final class Logbook:ObservableObject {
    static let shared=Logbook()
    @Published var record=Record()
    var changed=false
    var save:Task<Void,Never>?
    init(){
        Task {
            let raw=try? await DM.storageGet("bench")
            if !changed {record=Record.read(raw ?? "")}
        }
    }
    func edit(_ action:(inout Record)->Void) {
        changed=true
        action(&record)
        let value=record.encoded, preceding=save
        save=Task {
            await preceding?.value
            try? await DM.storageSet("bench",value)
        }
    }
}
struct KnotBench: DockWidget {
    let id="knot-bench"
    let name="Knot Bench"
    let symbol="infinity"
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var tileWidth:TileWidth {.wide}
    var popupSizing:PopupSizing {
        let s=CGSize(width:620,height:488)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewExamples:[String] {lessons.map{$0.name}}
    func tile(_ c:TileContext)->some View { Card(c:c) }
    func popup(_ c:PopupContext)->some View { Manual(c:c) }
}
func example(_ name:String?)->Record {
    var r=Record()
    if let i=lessons.firstIndex(where:{$0.name==name}) {
        r.index=i; r.move(99); r.learned=[1,2]
    }
    return r
}
struct Card:View {
    let c:TileContext
    @ObservedObject var book=Logbook.shared
    var body:some View {
        let i=c.isPreview ? example(c.previewExample).index:book.record.index
        let shape=RoundedRectangle(cornerRadius:min(10,c.size.height*0.2))
        let label=c.size.width>=98 && c.size.height>=53
        VStack(spacing:0) {
            Rope(index:i,progress:6,small:true)
            if label {
                Text(lessons[i].name).font(.system(size:min(16,c.size.width*0.111),weight:.heavy,design:.serif)).foregroundStyle(ink)
            }
        }.padding(4).frame(width:c.size.width,height:c.size.height)
        .background(shape.fill(c.isPressed ? paper.opacity(0.7):c.isHovered ? Color(red:1,green:0.95,blue:0.8):paper))
        .overlay(shape.strokeBorder(c.isPopupOpen ? rust:ink,lineWidth:c.isPopupOpen ? 3:1.5))
        .scaleEffect(c.isPressed ? 0.92:0.97)
        .tileValue(lessons[i].name)
    }
}
struct Manual:View {
    let c:PopupContext
    @ObservedObject var book=Logbook.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var playing=false
    @State private var reverse=false
    @State private var fraction:Double?
    @State private var run=UUID()
    var r:Record {c.isPreview ? example(c.previewExample):book.record}
    var knot:Lesson {lessons[r.index]}
    func jump(_ n:Int) {
        playing=false
        reverse=n==r.step-1 && fraction == Double(r.step+1) || (n==r.step-1 && fraction==nil)
        book.edit{$0.move(n)}
        fraction=Double(r.step)+(reverse ? 2:0)
        run=UUID()
    }
    func button(_ title:String,_ icon:String,_ w:CGFloat,_ primary:Bool=false,_ action:@escaping ()->Void)->some View {
        Button(action:action) {
            HStack(spacing:6) { Image(systemName:icon); Text(title) }
                .font(.system(size:13,weight:.semibold))
                .frame(width:w,height:34)
                .foregroundStyle(primary ? paper:ink)
                .background(RoundedRectangle(cornerRadius:6).fill(primary ? ink:ink.opacity(0.09)))
        }.buttonStyle(.plain)
    }
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Text("Knot Bench").font(.system(size:27,weight:.bold,design:.serif))
                Spacer()
                Text("\(r.learned.count) OF 5 LEARNED").tracking(1)
                HStack(spacing:4) {
                    ForEach(0..<5) { n in Circle().strokeBorder(paper,lineWidth:1).background(Circle().fill(n<r.learned.count ? paper:.clear)).frame(width:9,height:9) }
                }
            }.padding(.horizontal,20).frame(height:56).foregroundStyle(paper).background(ink)
            HStack(spacing:18) {
                VStack(alignment:.leading,spacing:7) {
                    Text("KNOT INDEX").tracking(1.6).padding(.bottom,5)
                    ForEach(lessons.indices,id:\.self) { n in
                        Button {
                            playing=false
                            reverse=false
                            book.edit{$0.index=n}
                            fraction=Double(r.step)
                            run=UUID()
                        } label:{
                            HStack(spacing:7) {
                                Text("0\(n+1)").font(.system(size:11,weight:.bold,design:.monospaced))
                                Text(lessons[n].name).font(.system(size:14,weight:.semibold))
                                Spacer(minLength:0)
                                if r.learned.contains(n) {Image(systemName:"checkmark")}
                            }.padding(.horizontal,8).frame(height:43)
                            .foregroundStyle(r.index==n ? paper:ink)
                            .background(RoundedRectangle(cornerRadius:5).fill(r.index==n ? ink:ink.opacity(0.06)))
                        }.buttonStyle(.plain)
                    }
                    Spacer()
                    Text("Practice only").foregroundStyle(rust)
                    Text("Never rely on these diagrams for safety-critical tasks.").font(.system(size:12)).fixedSize(horizontal:false,vertical:true)
                }.frame(width:172)
                Rectangle().fill(ink.opacity(0.25)).frame(width:1)
                VStack(alignment:.leading,spacing:0) {
                    HStack {
                        VStack(alignment:.leading,spacing:2) {
                            Text(knot.name).font(.system(size:24,weight:.bold,design:.serif))
                            Text(knot.use).font(.system(size:13))
                        }
                        Spacer()
                        button(r.learned.contains(r.index) ? "Learned":"Mark learned",r.learned.contains(r.index) ? "checkmark.circle.fill":"circle",132){book.edit{$0.toggle()}}
                    }.frame(height:51)
                    Rope(index:r.index,progress:fraction ?? Double(r.step+1))
                        .padding(10).frame(height:201)
                        .background(RoundedRectangle(cornerRadius:6).fill(Color.white.opacity(0.23)))
                        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(ink.opacity(0.3)))
                        .padding(.vertical,9)
                    HStack {
                        Text("STEP \(r.step+1) OF \(knot.lines.count)").tracking(1).foregroundStyle(rust)
                        Spacer()
                        ForEach(knot.lines.indices,id:\.self) { n in
                            Button { jump(n) } label:{
                                Capsule().fill(n<=r.step ? rust:ink.opacity(0.2)).frame(width:24,height:5).frame(height:20).contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityLabel("Step \(n+1)")
                        }
                    }
                    Text(knot.lines[r.step]).font(.system(size:15,weight:.medium)).fixedSize(horizontal:false,vertical:true).padding(.top,3)
                    Spacer()
                    HStack {
                        button("Back","chevron.left",83){jump(r.step-1)}.disabled(r.step==0).opacity(r.step==0 ? 0.46:1)
                        Spacer()
                        button(playing ? "Stop replay":"Slow replay",playing ? "stop.fill":"arrow.counterclockwise",127){
                            if playing {playing=false; fraction=nil; run=UUID()}
                            else {jump(0); reverse=false; fraction=0; playing=true}
                        }
                        Spacer()
                        if r.step==knot.lines.count-1 {
                            button("Restart","arrow.uturn.backward",107,true){jump(0)}
                        } else {
                            button("Next","chevron.right",107,true){jump(r.step+1)}
                        }
                    }
                }
            }.padding(18)
        }.font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(ink).background(paper)
        .task(id:run) {
            guard fraction != nil else {return}
            do {
                while true {
                    try await Task.sleep(for:.milliseconds(70))
                    let start=Double(r.step)
                    let frames=playing ? 40:16
                    if !reduced {
                        for frame in 1...frames {
                            try await Task.sleep(for:.milliseconds(50))
                            let t=Double(frame)/Double(frames)
                            let ease=t*t*(3-2*t)
                            fraction=start+(reverse ? 2-ease:ease)
                        }
                    }
                    fraction=start+1
                    if !playing {return}
                    try await Task.sleep(for:.seconds(reduced ? 4:2.3))
                    if r.step==knot.lines.count-1 {playing=false;return}
                    book.edit{$0.move($0.step+1)}
                }
            } catch {}
        }
    }
}
