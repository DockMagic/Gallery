import DockMagicKit
import SwiftUI
import Combine

struct Kalends: DockWidget {
    let id="kalends"
    let name="Kalends"
    let symbol="calendar"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool {true}
    let size=CGSize(width:434,height:566)
    var popupSizing:PopupSizing { PopupSizing(preferred:size,min:size,max:size) }
    var previewExamples:[String] {["Quiz","Leap year","Smoothing","Writing"]}
    func tile(_ c:TileContext)->some View {
        LocalDay { today in
            let day=c.isPreview ? (c.previewExample=="Leap year" ? Day(2028,2,24):Day(2026,12,22)):today
            return Face(c:c,day:day)
        }
    }
    func popup(_ c:PopupContext)->some View {
        LocalDay { today in
            Lesson(c:c,today:c.isPreview ? (c.previewExample=="Leap year" ? Day(2028,2,24):Day(2026,12,22)):today)
        }
    }
}
struct LocalDay<Content: View>: View {
    @State private var today = Day.today()
    let content: (Day) -> Content

    var body: some View {
        content(today)
            .onAppear { today = Day.today() }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in today = Day.today() }
            .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in today = Day.today() }
            .onReceive(NotificationCenter.default.publisher(for: .NSSystemClockDidChange)) { _ in today = Day.today() }
    }
}

struct Face:View{
    let c:TileContext
    let day:Day
    var body:some View{
        let w=c.size.width,h=c.size.height
        let rim=min(10,max(2,min(w,h)*0.085))
        let full=c.tier == .full
        let wide=w>h*1.8
        let tiny=w<46 || h<29
        let label=full && wide
        let words=tiny ? day.glyphLines : wide && w>130 ? [day.short] : [day.prefix,day.suffix].filter{!$0.isEmpty}
        ZStack {
            Tablet(rim:rim)
            VStack(spacing:0){
                if label {
                    Text("ROMAN DATE  ·  "+String(day.d)+" "+day.month.prefix(3).uppercased()).tracking(0.45).font(.system(size:max(10,h*0.15),weight:.bold)).foregroundStyle(Color.honey).minimumScaleFactor(0.8)
                }
                Inscription(context:.tile(c),lines:words,font:tiny ? 11 : wide ? h*0.39:max(11,h*0.26),trigger:day.title)
            }.padding(.horizontal,rim+(full ? 5:1.5)).padding(.vertical,tiny ? rim : rim+1)
        }
        .overlay(RoundedRectangle(cornerRadius:rim).strokeBorder(Color.honey.opacity(c.isPopupOpen ? 1:0),lineWidth:2))
        .brightness(c.isPressed ? -0.14:c.isHovered ? 0.11:0)
        .tileValue("Roman date today, "+day.short)
    }
}

struct Brass:ButtonStyle {
    var selected=false
    func makeBody(configuration:Configuration)->some View{
        configuration.label.font(.system(size:14,weight:.semibold,design:.serif))
            .foregroundStyle(selected ? Color.wine:Color.parchment)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background {
                RoundedRectangle(cornerRadius:5).fill(selected ? LinearGradient(colors:[Color.parchment,.honey],startPoint:.top,endPoint:.bottom):LinearGradient(colors:[.black.opacity(0.08),.black.opacity(0.31)],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(Color.honey.opacity(0.45),lineWidth:0.8))
                    .shadow(color:.black.opacity(0.3),radius:1,y:1)
            }.contentShape(Rectangle()).brightness(configuration.isPressed ? -0.14:0)
    }
}
struct Lesson:View {
    let c:PopupContext
    let today:Day
    @State private var reset=false
    @State private var chosen:Day?
    @State private var round=[Question]()
    @State private var index=0
    @State private var score=0
    @State private var answer:String?
    @State private var record=Record(nil)
    @State private var issue=false
    @State private var loaded=false
    var quiz:Bool { !round.isEmpty || c.previewExample=="Quiz" }
    var question:Question? { round.indices.contains(index) ? round[index]:nil }
    var day:Day {question?.day ?? (quiz ? today:chosen ?? today)}
    func begin(){
        round=Question.round()
        index=0
        score=0
        answer=nil
    }
    func save(){
        guard !c.isPreview,loaded else{return}
        record.finish(score)
        let value=record.saved
        Task {
            do {try await DM.storageSet("kalends.best",value);issue=false}
            catch {issue=true}
        }
    }
    var body:some View{
        VStack(spacing:0){
          VStack(spacing:8){
            HStack {
                Text("Kalends").font(.custom("Baskerville-Bold",size:27))
                Spacer()
                Button("Today"){reset.toggle();round=[];chosen=nil;answer=nil}.frame(width:74)
                Button(quiz ? "Calendar":"Quiz"){ if quiz {round=[];answer=nil} else {begin()} }.buttonStyle(Brass(selected:true)).frame(width:88)
            }.frame(height:34)
            Divider().overlay(Color.honey.opacity(0.55))
            if quiz {practice} else {
                details(day)
            }
          }
          .padding(.horizontal,26).padding(.vertical,22)
          .frame(maxWidth:.infinity,maxHeight:quiz ? .infinity : nil)
          .background(Tablet(rim:13))
          if !quiz {
              PickerGrid(day:day,chosen:$chosen).id(reset)
                  .padding(.horizontal,24).padding(.vertical,23)
                  .frame(maxWidth:.infinity,maxHeight:.infinity)
                  .background(Tablet(rim:13))
                  .overlay(alignment:.top) {
                      HStack {
                          LeatherTie()
                          Spacer()
                          LeatherTie()
                      }.padding(.horizontal,76).offset(y:-12).allowsHitTesting(false)
                  }
          }
        }.buttonStyle(Brass()).foregroundStyle(Color.parchment)
            .background(Color.black)
            .task {
                guard !c.isPreview else{return}
                do {record=Record(try await DM.storageGet("kalends.best"));loaded=true}
                catch {issue=true}
            }
    }
    func details(_ value:Day)->some View{
        VStack(spacing:5){
            HStack {
                Text(value.title)
                Spacer()
                Text("\(String(value.auc)) AUC · from Rome’s founding").help("Years from the founding of Rome, AD year plus 753")
            }.foregroundStyle(Color.honey).font(.system(size:14,weight:.semibold))
            Inscription(context:.popup(c),lines:[value.short],font:33,trigger:value.title).frame(height:53)
            Text(value.full).font(.custom("Baskerville-Italic",size:20)).minimumScaleFactor(0.72).lineLimit(1)
            Text(value.explanation).font(.system(size:13)).lineLimit(4).fixedSize(horizontal:false,vertical:true).multilineTextAlignment(.center)
        }.frame(height:166,alignment:.top)
    }
    @ViewBuilder var practice:some View{
        let preview=c.previewExample=="Quiz"
        let options=question?.options ?? ["a.d. X Kal. Ian.","a.d. XI Kal. Ian.","a.d. XII Kal. Ian."]
        HStack{
            Text("Question \(index+1) of 5")
            Spacer()
            Text("Score \(score)/5")
        }.foregroundStyle(Color.honey)
        if answer == nil {
            Spacer()
            Text("How would you write this date?")
            Inscription(context:.popup(c),lines:[day.title],font:32,trigger:day.title).frame(height:72)
            Spacer()
            ForEach(options,id:\.self){ option in
                Button(option){
                    answer=option
                    if option==day.short {score+=1}
                    if index==4 {save()}
                }.frame(height:44)
            }
        } else {
            Text(answer==day.short ? "Correct!" : "You chose "+(answer ?? "")+". The answer is below.").font(.headline)
            details(day)
            Spacer()
            Button(index==4 ? "Play again":"Next question"){
                if index==4 {begin()} else {index+=1;answer=nil}
            }.buttonStyle(Brass(selected:true)).frame(height:42)
        }
        Text(issue ? "Best score unavailable" : "Best score  "+(preview ? "4/5":record.best.map{"\($0)/5"} ?? "·  Finish a round to set one")).font(.caption)
    }
}

struct PickerGrid:View{
    let day:Day
    @Binding var chosen:Day?
    @State private var level=0
    @State private var base=0
    var heading:String{
        if level==0 {return day.month+" "+String(day.y)}
        if level==1 {return String(day.y)}
        return "\(base+1) – \(min(9999,base+12))"
    }
    func arrow(_ dir:Int)->some View{
        let n=(day.y-1)*12+day.m-1+dir
        let valid=level==0 ? (0..<119988).contains(n):level==1 ? (1...9999).contains(day.y+dir):(0..<9999).contains(base+12*dir)
        return Button(dir<0 ? "‹":"›"){
            if level==0 {chosen=Day(n/12+1,n%12+1,day.d)}
            else if level==1 {chosen=Day(day.y+dir,day.m,day.d)}
            else {base+=12*dir}
        }.disabled(!valid).opacity(valid ? 1:0.35).frame(width:44).accessibilityLabel((dir<0 ? "Previous ":"Next ")+["month","year","years"][level])
    }
    var body:some View{
        VStack(spacing:4){
            HStack {
                arrow(-1)
                Button(heading + (level==2 ? "  ×":"  ▾")){
                    base=(day.y-1)/12*12
                    level=(level+1)%3
                }
                arrow(1)
            }.frame(height:30)
            if level==0 {
                HStack(spacing:3){
                    ForEach(["Mo","Tu","We","Th","Fr","Sa","Su"],id:\.self){s in Text(s).font(.caption.bold()).foregroundStyle(Color.honey).frame(maxWidth:.infinity)}
                }
            }
            ForEach(0..<(level==0 ? day.weeks:3),id:\.self){r in
                HStack(spacing:3){
                    ForEach(0..<(level==0 ? 7:4),id:\.self){ col in
                        cell(r*(level==0 ? 7:4)+col)
                    }
                }
            }
            if level==0 {
                HStack(spacing:20) {
                    Text("K · Kalends")
                    Text("N · Nones")
                    Text("Id · Ides")
                }.font(.system(size:12,weight:.semibold,design:.serif))
                    .foregroundStyle(Color.honey).padding(.top,3)
            }
            if level==2 {
                HStack {
                    ForEach([-1200,-120,120,1200],id:\.self){ step in
                        Button((step>0 ? "+":"")+String(step)){base=min(9996,max(0,base+step))}.disabled(!(0...9996).contains(base+step))
                    }
                }.frame(height:32)
            }
        }
    }
    @ViewBuilder func cell(_ i:Int)->some View{
        let v=level==0 ? i-day.start+1:level==1 ? i+1:base+i+1
        if v<1 || v>(level==0 ? Day.length(day.y,day.m):9999) {Color.clear}
        else {
            let selected=v == (level==0 ? day.d:level==1 ? day.m:day.y)
            if level==0 {
                Button { chosen=Day(day.y,day.m,v) } label: {
                    HStack(spacing:3) {
                        Text(String(v)).font(.custom("Baskerville-Bold",size:17))
                        if let mark=day.landmark(v) {
                            Text(mark).font(.system(size:10,weight:.heavy,design:.serif))
                                .foregroundStyle(selected ? Color.wine : Color.honey)
                        }
                    }
                    .foregroundStyle(selected ? Color.wine : Color.parchment)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background {
                        if selected {
                            Capsule().fill(LinearGradient(colors:[Color.parchment,.honey],startPoint:.top,endPoint:.bottom))
                        } else {
                            RoundedRectangle(cornerRadius:3).fill(.black.opacity(0.09))
                                .overlay(alignment:.bottom){ Rectangle().fill(Color.honey.opacity(0.23)).frame(height:0.75) }
                        }
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            } else {
            Button(level==1 ? String(Day.months[i].prefix(3)):String(v)){
                if level==1 {chosen=Day(day.y,v,day.d);level=0}
                else {chosen=Day(v,day.m,day.d);level=1}
            }.buttonStyle(Brass(selected:selected))
            }
        }
    }
}
