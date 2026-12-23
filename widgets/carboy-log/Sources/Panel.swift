import SwiftUI
import DockMagicKit

struct CellarButton:ButtonStyle {
 var primary=false
 func makeBody(configuration c:Configuration)->some View {
  c.label.font(.system(size:12,weight:.semibold)).padding(.horizontal,10).frame(minHeight:28)
   .foregroundStyle(primary ? ink : frost).background((primary ? honey : pine).opacity(c.isPressed ? 0.52:1),in:RoundedRectangle(cornerRadius:8))
   .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(frost.opacity(0.2)))
 }
}
struct Panel:View {
 let c:PopupContext
 @ObservedObject var m=Cellar.shared
 @State var selected:UUID?
 @State var list=false
 @State var deleting:UUID?
 @State var calendar=false
 @State var month=Day.today
 var book:Book {
  if !c.isPreview {return m.book}
  if c.previewState == .empty || c.previewState == .failed || c.previewState == .loading {return Book()}
  var v=Book.sample
  if c.previewExample=="Active",let b=Book.fast {v.batches=[b]}
  if c.previewExample=="Reading" || c.previewExample=="Calendar" {v.draft=Draft(v.active)}
  return v
 }
 var batch:Batch? {let v=book;return v.batches.first{$0.id==selected} ?? v.active}
 var body:some View {
  let failed=c.isPreview ? c.previewState == .failed : m.failed
  let loading=c.isPreview ? c.previewState == .loading : m.loading
  VStack(spacing:12){
   HStack{
    Text("Carboy Log").font(.system(size:19,weight:.bold,design:.serif)).foregroundStyle(honey)
    Spacer()
    if book.draft==nil && !failed && !loading {
     if !book.batches.isEmpty {Button(list ? "Back" : "Batches"){list.toggle();deleting=nil}}
     if batch != nil || list {Button("New batch"){m.book.draft=Draft()}.buttonStyle(CellarButton(primary:true))}
    }
   }
   if m.unsaved && !c.isPreview {Button("Changes unsaved · Retry saving"){m.save()}.foregroundStyle(honey)}
   if failed || loading {
    welcome(failed ? "Couldn’t read the log" : "Opening the log",failed ? "Your saved file has been left untouched." : "Reading batches from this Mac.")
    if failed { Button("Retry"){Task{await m.load()}} }
   } else if let d=book.draft {editor(d)}
   else if list || c.previewExample=="Batches" {history}
   else if let b=batch {detail(b).id(b.id)}
   else {
    welcome("An empty carboy","Start with a batch name, original gravity, date and temperature.")
    Button("Start a batch"){m.book.draft=Draft()}.buttonStyle(CellarButton(primary:true))
    Spacer()
   }
  }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
   .foregroundStyle(.white).font(.system(size:13)).monospacedDigit().buttonStyle(CellarButton())
   .background(RadialGradient(colors:[pine,ink],center:.topLeading,startRadius:10,endRadius:510))
   .task{if !c.isPreview {await m.load()}}
 }
 func welcome(_ title:String,_ subtitle:String)->some View {
  VStack(spacing:14){
   Spacer()
   Glass(batch:nil).frame(height:218)
   Text(title).font(.system(size:23,weight:.bold,design:.serif))
   Text(subtitle).foregroundStyle(frost).multilineTextAlignment(.center).frame(width:280)
   Spacer().frame(height:8)
  }
 }
 var history:some View {
  ScrollView{
   VStack(spacing:10){
    ForEach(book.batches){b in
     HStack {
      Glass(batch:b).frame(height:68)
      VStack(alignment:.leading){
       Text(b.name).bold()
       Text("\(Day.label(b.original.day)) · \(b.abv)").foregroundStyle(frost)
       Text(b.finished != nil ? "Finished" : book.active?.id==b.id ? "On the Dock" : "In progress").foregroundStyle(honey)
      }
      Spacer()
      Button("Open"){selected=b.id;list=false}
     }.padding(10).background(ink.opacity(0.6),in:RoundedRectangle(cornerRadius:12))
    }
   }
  }
 }
 func detail(_ b:Batch)->some View {
  ScrollView {
   VStack(alignment:.leading,spacing:12){
    HStack(spacing:16){
     Glass(batch:b,popup:c).frame(height:150)
     VStack(alignment:.leading,spacing:5){
      Text(b.name).font(.system(size:21,weight:.bold,design:.serif))
      Text(b.age(m.today) + (b.finished != nil ? " · Finished" : book.active?.id==b.id ? " · On the Dock" : " · In progress")).foregroundStyle(frost)
      HStack(alignment:.firstTextBaseline){
       Text(b.abv).font(.system(size:32,weight:.bold)).foregroundStyle(honey)
       Text("ABV").bold()
      }
      Text("\(b.attenuation) apparent attenuation").font(.system(size:12))
      Text("Original \(b.original.sg)  ·  Latest \(b.last.sg)").foregroundStyle(frost)
     }
    }
    if b.readings.contains(where: {$0.gravity>b.original.gravity}) {
     Text("Check gravity. A reading exceeds the original.").foregroundStyle(honey)
    }
    GravityChart(batch:b)
    VStack(alignment:.leading,spacing:4){
     Label(b.stable ? "Looks stable · May be stalled" : b.readings.isEmpty ? "Awaiting readings" : "Stability unconfirmed",systemImage:"exclamationmark.triangle.fill").foregroundStyle(honey).bold()
     Text("A change of 0.001 or less over at least two days can also mean a stalled ferment. It never proves bottling is safe. Sealed bottles can burst.").font(.system(size:12)).fixedSize(horizontal:false,vertical:true)
    }.padding(10).frame(maxWidth:.infinity,alignment:.leading).background(honey.opacity(0.10),in:RoundedRectangle(cornerRadius:10))
    HStack{
     Text("Gravity & tasting notes").font(.headline)
     Spacer()
     if b.finished==nil {Button("Add reading"){deleting=nil;m.book.draft=Draft(b)}.buttonStyle(CellarButton(primary:true))}
    }
    ForEach(b.all.reversed()){r in
     VStack(alignment:.leading,spacing:5){
      HStack{
       Text(r.sg).bold().foregroundStyle(honey)
       Text(Day.label(r.day))
       Text("\(r.temp.formatted(.number.locale(Locale(identifier:"en_US")).precision(.fractionLength(0...2)))) °C").foregroundStyle(frost)
       Spacer()
       Button("Edit"){deleting=nil;m.book.draft=Draft(b,r)}
       if r.id != b.original.id {Button("Delete"){deleting=r.id}}
       else {Text("Original").foregroundStyle(frost)}
      }
      if let note=r.note,!note.isEmpty {Text(note).fixedSize(horizontal:false,vertical:true)}
      if deleting==r.id {confirm(b,r)}
     }.padding(9).background(pine.opacity(0.56),in:RoundedRectangle(cornerRadius:10))
    }
    HStack {
     Button(b.finished==nil ? "Finish batch" : "Reopen batch"){
      change(b){$0.finished=b.finished==nil ? max(Day.today,b.last.day) : nil}
      selected=b.id
     }
     if b.finished==nil && b.id != book.active?.id {
      Button("Show on Dock"){var items=m.book.batches;items.removeAll{$0.id==b.id};items.insert(b,at:0);m.book.batches=items}
     }
     Spacer()
     Button("Delete batch"){deleting=b.id}
    }
    if deleting==b.id {confirm(b,nil)}
   }.frame(maxWidth:.infinity,alignment:.leading)
  }
 }
 func change(_ b:Batch,_ action:(inout Batch)->Void){
  if let i=m.book.batches.firstIndex(where:{$0.id==b.id}) {action(&m.book.batches[i])}
 }
 func confirm(_ b:Batch,_ r:Reading?)->some View {
  HStack{
   Text(r==nil ? "Delete batch and all notes?" : "Delete reading and note?").foregroundStyle(honey)
   Spacer()
   Button("Cancel"){deleting=nil}
   Button("Delete"){
    if let r {change(b){$0.readings.removeAll{$0.id==r.id}}}
    else {m.book.batches.removeAll{$0.id==b.id};selected=nil}
    deleting=nil
   }.buttonStyle(CellarButton(primary:true))
  }
 }
 func field(_ k:WritableKeyPath<Draft,String>)->Binding<String>{
  Binding(get:{book.draft?[keyPath:k] ?? ""},set:{m.book.draft?[keyPath:k]=$0})
 }
 func editor(_ d:Draft)->some View {
  let problem=d.issue(book.batches.first{$0.id==d.batch})
  return VStack(alignment:.leading,spacing:12){
   HStack{
    Glass(batch:batch,popup:c).frame(height:76)
    Text(d.initial ? (d.batch==nil ? "New batch" : "Edit batch") : (d.reading==nil ? "New reading" : "Edit reading")).font(.system(size:22,weight:.bold,design:.serif))
   }
   if calendar || c.previewExample=="Calendar" {picker}
   else {
    if d.initial { Text("Batch name");TextField("Name",text:field(\.name)).well() }
    HStack {
     VStack(alignment:.leading){Text(d.initial ? "Original gravity" : "Specific gravity");TextField("Gravity",text:field(\.gravity)).well()}
     VStack(alignment:.leading){Text("Temperature (°C)");TextField("Temperature",text:field(\.temp)).well()}
    }
    Button {month=d.day;calendar=true} label:{Label(Day.label(d.day),systemImage:"calendar")}
    Text("Tasting notes")
    TextEditor(text:field(\.note)).scrollContentBackground(.hidden).well()
    if let problem {Text(problem).foregroundStyle(honey)}
    HStack{
     Button("Discard draft"){m.book.draft=nil}
     Spacer()
     Button("Save"){selected=m.book.commit();list=false}.buttonStyle(CellarButton(primary:true)).disabled(problem != nil).opacity(problem==nil ? 1:0.45)
    }
   }
  }.frame(maxHeight:.infinity,alignment:.top)
 }
 var picker:some View {
  let date=Day.date(month)
  let first=month-Day.cal.component(.day,from:date)+1
  let offset=Day.cal.component(.weekday,from:Day.date(first))-1
  let count=Day.cal.range(of:.day,in:.month,for:date)?.count ?? 28
  return VStack(spacing:10){
   HStack{
    Button("Previous"){month=first-1}.disabled(first <= -25567)
    Spacer();Text(Day.label(month,"MMMM yyyy")).bold();Spacer()
    Button("Next"){month=first+count}.disabled(first+count>Day.today)
   }
   LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7)){
    ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self){Text($0).foregroundStyle(frost)}
    ForEach(0..<(count+offset),id:\.self){i in
     let day=first+i-offset
     if i<offset {Color.clear}
     else {Button(String(i-offset+1)){m.book.draft?.day=day;calendar=false}.buttonStyle(CellarButton(primary:day==book.draft?.day)).disabled(day>Day.today).opacity(day>Day.today ? 0.35:1)}
    }
   }
   HStack{Button("Cancel"){calendar=false};Spacer();Button("Today"){m.book.draft?.day=Day.today;calendar=false}}
  }
 }
}
extension View {
 func well()->some View {
  textFieldStyle(.plain).padding(9).background(ink,in:RoundedRectangle(cornerRadius:8)).overlay(RoundedRectangle(cornerRadius:8).strokeBorder(frost.opacity(0.35)))
 }
}

struct GravityChart: View {
 let batch: Batch

 var body: some View {
  let readings = batch.all
  let highest = readings.map(\.gravity).max() ?? batch.original.gravity
  let lowest = readings.map(\.gravity).min() ?? highest
  let range = max(4, highest - lowest)
  let top = highest + (range - (highest - lowest)) / 2
  let ticks = [top, top - range / 2, top - range]
  let y: (Int) -> CGFloat = { 12 + 120 * CGFloat(top - $0) / CGFloat(range) }
  let dateFormat = Day.cal.component(.year,from:Day.date(batch.original.day)) == Day.cal.component(.year,from:Day.date(batch.last.day)) ? "MMM d" : "MMM d ’yy"
  let labelSpacing: CGFloat = dateFormat == "MMM d" ? 48 : 72

  VStack(alignment:.leading,spacing:3) {
   Text("Specific gravity").font(.system(size:13,weight:.semibold))
   HStack(spacing:6) {
    ZStack(alignment:.topLeading) {
     ForEach(ticks,id:\.self) { tick in
      Text(String(format:"%.3f",Double(tick)/1000)).position(x:19,y:y(tick))
     }
    }.frame(width:39,height:164)
    GeometryReader { proxy in
     let axis = GravityAxis(days: readings.map(\.day), viewport: proxy.size.width, labelSpacing: labelSpacing)
     ScrollView(.horizontal,showsIndicators:false) {
      Canvas { g,size in
       for tick in ticks {
        var rule = Path()
        rule.move(to:CGPoint(x:0,y:y(tick)))
        rule.addLine(to:CGPoint(x:size.width,y:y(tick)))
        g.stroke(rule,with:.color(frost.opacity(0.32)),lineWidth:1)
       }
       var curve = Path()
       var dots:[CGPoint] = []
       for (i,r) in readings.enumerated() {
        let pt = CGPoint(x:axis.positions[i],y:y(r.gravity))
        dots.append(pt)
        if i==0 {curve.move(to:pt)} else {curve.addLine(to:pt)}
       }
       for label in axis.labels {
        g.draw(Text(Day.label(label.day,dateFormat)).foregroundColor(frost), at:CGPoint(x:label.x,y:152))
       }
       g.stroke(curve,with:.color(honey),style:StrokeStyle(lineWidth:2.5,lineJoin:.round))
       for pt in dots {
        let circle = Path(ellipseIn:CGRect(x:pt.x-4,y:pt.y-4,width:8,height:8))
        g.fill(circle,with:.color(ink))
        g.stroke(circle,with:.color(honey),lineWidth:2.5)
       }
       if let pt=dots.last,let latest=readings.last {
        g.fill(Path(ellipseIn:CGRect(x:pt.x-4,y:pt.y-4,width:8,height:8)),with:.color(honey))
        let tag = CGRect(x:pt.x+9,y:pt.y-10,width:47,height:20)
        g.fill(Path(roundedRect:tag,cornerRadius:6),with:.color(honey))
        g.draw(Text(latest.sg).bold().foregroundColor(ink),at:CGPoint(x:tag.midX,y:tag.midY))
       }
      }.frame(width:axis.width,height:164)
     }.defaultScrollAnchor(.trailing)
    }.frame(height:164)
   }.font(.system(size:11,weight:.medium)).foregroundStyle(frost)
  }.padding(9).background(ink.opacity(0.72),in:RoundedRectangle(cornerRadius:12))
 }
}
