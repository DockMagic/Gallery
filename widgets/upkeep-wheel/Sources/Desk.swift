import SwiftUI
import DockMagicKit

struct Desk:View {
    let c:PopupContext
    @ObservedObject var model=Ledger.shared
    @State var tab="Jobs"
    @State var month:Int?
    @State var picking=false
    @State var deleting=false
    @State var year:Int?
    var d:Display {Display(model,c.isPreview,c.previewState,c.previewExample)}
    var active:String {c.previewExample=="History" ? "History" : tab}
    var book:Book {d.book}
    var today:Day {d.today}
    func change(_ edit:(inout Book)->Void){
        guard !c.isPreview else{return}
        var b=model.book; edit(&b);model.update(b)
    }
    func open(_ draft:Draft?) {deleting=false;picking=false;change{$0.draft=draft}}
    func binding<T>(_ key:WritableKeyPath<Draft,T>,_ fallback:T)->Binding<T>{
        Binding(get:{model.book.draft?[keyPath:key] ?? fallback},set:{new in change{$0.draft?[keyPath:key]=new}})
    }
    var body:some View {
        HStack(spacing:16){
            painting
            Rectangle().fill(ink.opacity(0.2)).frame(width:1)
            panel
        }
        .padding(16).frame(width:680,height:454)
        .background(LinearGradient(colors:[Color(0xf6d89c),paper,Color(0xfff6dd)],startPoint:.bottomLeading,endPoint:.topTrailing))
        .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(ink.opacity(0.28),lineWidth:2))
        .foregroundStyle(ink).font(.system(size:14,design:.serif)).buttonStyle(Brush()).environment(\.colorScheme,.light)
    }
    var painting:some View {
            VStack(spacing:4){
                Text("Upkeep Wheel").font(.system(size:29,weight:.bold,design:.serif))
                Text(today.label.uppercased()).tracking(2).font(.system(size:11,weight:.bold)).foregroundStyle(rust)
                Wheel(entries:book.entries,today:today,turns:model.turns,large:true,selected:month,finishedMonth:d.finish?.month)
                    .frame(width:337,height:337)
                    .shadow(color:ink.opacity(0.2),radius:3,y:3)
                    .contentShape(Circle())
                    .onTapGesture { point in
                        guard book.draft==nil,!book.jobs.isEmpty else{return}
                        let x=point.x-168.5,y=point.y-168.5
                        let radians=atan2(Double(x),Double(-y))
                        let i=Int((radians*6.0/Double.pi).rounded())
                        let m=(i-model.turns%12+12*2)%12+1
                        month=hypot(x,y)<104 || month==m ? nil : m
                        tab="Jobs"
                    }
                if book.jobs.isEmpty {Text("A year of home care").italic()}
                else {HStack{
                    Circle().fill(rust).frame(width:10,height:10);Text("Overdue")
                    Circle().fill(gold).frame(width:10,height:10);Text("Upcoming")
                    if book.draft==nil {Text("·  Pick a month").italic()}
                }.font(.system(size:12,design:.serif))}
            }.frame(width:338)
    }
    var panel:some View {
            VStack(alignment:.leading,spacing:12){
                if model.failure && model.ready && !c.isPreview {
                    Text("Changes unsaved. Retry or shorten the entry.").foregroundStyle(rust)
                    Button("Retry save"){model.update(model.book)}
                }
                if let message=d.message {
                    Text(message=="Retry" ? "Couldn’t read your journal" : "Opening your journal").font(.title2).bold()
                    Text(message=="Retry" ? "Your saved copy is untouched." : "Gathering your home care schedule…")
                    if message=="Retry" {Button("Retry"){Task{await model.load()}}}
                } else if let draft=book.draft {editor(draft)}
                else {
                    HStack(spacing:6){
                        ForEach(["Jobs","History","Add job"],id:\.self){t in
                            Button(t){tab=t;month=nil}.buttonStyle(Brush(strong:active==t))
                        }
                    }
                    if active=="History"{history}
                    else if active=="Add job" || book.jobs.isEmpty {suggestions}
                    else {jobs}
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:d.message==nil ? .topLeading : .leading)
    }
    var suggestions:some View {
        VStack(alignment:.leading,spacing:11){
            Text(book.jobs.isEmpty ? "Plan your first job" : "Plan a job").font(.title2).bold()
            Text("Choose a starting point, then set the first due date and how often to repeat.").fixedSize(horizontal:false,vertical:true)
            ForEach(["Air filter","Gutters","Smoke alarms","Boiler service"],id:\.self){name in
                let seasonal=name=="Gutters" || name=="Boiler service"
                let n=seasonal ? 12 : name=="Air filter" ? 3 : 1
                Button {open(Draft(Job(name:name,first:today,interval:n,seasonal:seasonal)))} label:{
                    HStack{Text(name);Spacer();Text(seasonal ? "Seasonal" : n==1 ? "Monthly" : "Every 3 months").italic();Text("›")}.frame(height:34)
                }
            }
            Button("Create a custom job"){open(Draft(Job(name:"",first:today,interval:1)))}.buttonStyle(Brush(strong:true))
        }
    }
    var jobs:some View {
        let list=book.visibleJobs(month:month,finish:d.finish)
        return VStack(alignment:.leading,spacing:8){
            if let m=month {Button("Show all · \(months[m-1]) selected"){month=nil}}
            if list.isEmpty {Text("No jobs due this month.").italic()}
            ScrollView {
                VStack(alignment:.leading,spacing:10){
                    ForEach(list){entry in
                        if entry.id==d.finish?.entry.id && month==nil {
                            HStack(spacing:8){
                                Image(systemName:"checkmark.circle.fill").font(.system(size:24))
                                VStack(alignment:.leading,spacing:3){
                                    Text(entry.job.name).font(.system(size:17,weight:.bold,design:.serif)).lineLimit(2)
                                    Text("Done · "+entry.status(today)).font(.system(size:12,weight:.semibold))
                                }
                                Spacer(minLength:0)
                            }.padding(8).foregroundStyle(.white).background(leafGreen,in:RoundedRectangle(cornerRadius:10))
                        } else {
                        HStack{
                            VStack(alignment:.leading,spacing:3){
                                Text(entry.job.name).font(.system(size:17,weight:.bold,design:.serif)).fixedSize(horizontal:false,vertical:true)
                                Text(entry.status(today)).font(.system(size:12,weight:.semibold)).foregroundStyle(entry.due<today ? rust : ink)
                            }
                            Spacer()
                            Button("Edit"){open(Draft(entry.job))}
                            Button("Done"){open(Draft(entry.job,logging:true))}.buttonStyle(Brush(strong:true))
                        }.padding(.vertical,4)
                        }
                        Divider()
                    }
                }
            }
            Button("Spent in \(String(today.year))  ·  \(money(book.spend(today.year)))  ›"){year=today.year;tab="History"}.buttonStyle(.plain)
        }
    }
    var history:some View {
        let y=year ?? today.year
        let list=book.records.filter{$0.date.year==y}.sorted{$0.date>$1.date}
        return VStack(alignment:.leading,spacing:10){
            HStack {
                Button("‹"){year=y-1}.disabled(y<=1900).accessibilityLabel("Previous year")
                Text(String(y)).bold()
                Button("›"){year=y+1}.disabled(y>=today.year).accessibilityLabel("Next year")
                Spacer()
                Text(money(book.spend(y))).bold()
            }
            if list.isEmpty {Text("No work logged this year. Choose Done beside a job to record it here.").italic()}
            ScrollView {
                VStack(alignment:.leading,spacing:8){
                    ForEach(list){r in
                        HStack{
                            VStack(alignment:.leading){
                                Text(book.jobs.first{$0.id==r.job}?.name ?? r.name).bold()
                                Text(r.date.label+" · "+money(r.cents)).foregroundStyle(rust)
                                if !r.note.isEmpty {Text(r.note).italic()}
                            }.fixedSize(horizontal:false,vertical:true)
                            Spacer()
                            Button("Edit"){
                                let j=book.jobs.first{$0.id==r.job} ?? Job(id:r.job,name:r.name,first:r.date,interval:1)
                                open(Draft(j,logging:true,record:r))
                            }
                        }
                        Divider()
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        }
    }
    func field(_ title:String,_ key:WritableKeyPath<Draft,String>,_ value:String)->some View{
        TextField(title,text:binding(key,value),axis:.vertical).textFieldStyle(.plain).lineLimit(1...3)
            .padding(7).background(.white.opacity(0.55),in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(ink.opacity(0.36)))
    }
    @ViewBuilder func editor(_ draft:Draft)->some View{
        let log=draft.logging
        let editing=log ? draft.record != nil : book.jobs.contains{$0.id==draft.job.id}
        let when=log ? draft.when : draft.job.first
        let seasonal=draft.job.seasonal
        let valid=log ? cost(draft.amount) != nil && when<=today : draft.edited != nil
        if picking || c.previewExample=="Calendar" {
            Almanac(date:binding(log ? \.when : \.job.first,when),close:{picking=false},cursor:when,limit:log ? today : Day(9899,12,31))
        } else if deleting {
            Text(log ? "Delete this completion?" : "Delete this job?").font(.title2).bold()
            Text(log ? "This removes the cost and note and recalculates the schedule." : "Past work and costs will stay in History.")
            HStack{
                Button("Cancel"){deleting=false}
                Button("Delete permanently"){
                    change{b in
                        if log {b.records.removeAll{$0.id==draft.record?.id}}
                        else {b.jobs.removeAll{$0.id==draft.job.id}}
                        b.draft=nil
                    }
                    deleting=false;month=nil;tab=log ? "History" : "Jobs"
                }.buttonStyle(Brush(strong:true))
            }
        } else {
            ScrollView {
                VStack(alignment:.leading,spacing:11){
                    Text(log ? draft.job.name : editing ? "Edit job" : "New job").font(.title2).bold().fixedSize(horizontal:false,vertical:true)
                    if log {
                        Button("Completed · "+when.label){picking=true}
                        Text("Cost in dollars")
                        field("Optional",\.amount,draft.amount)
                        Text("Work notes")
                        field("What did you do?",\.note,draft.note)
                        if !valid {Text("Enter a positive cost or zero with up to two decimals, below one billion. Use a past date or today.").foregroundStyle(rust)}
                    } else {
                        field("Job name",\.job.name,draft.job.name)
                        Button("First due · "+when.label){picking=true}
                        Button(seasonal ? "✓ Keep the same month" : "Keep the same month"){
                            change{$0.draft?.job.seasonal.toggle();$0.draft?.every="1";$0.draft?.job.interval=seasonal ? 1 : 12}
                        }.buttonStyle(Brush(strong:seasonal))
                        HStack{
                            Text("Every")
                            field("Interval",\.every,draft.every).frame(width:85)
                            Text((seasonal ? "year" : "month") + (draft.every=="1" ? "" : "s"))
                        }
                        Text(seasonal ? "Returns in \(months[when.month-1]) on the original day, even after late work." : "Counts from the latest completion, or uses the first due date until then.").italic()
                        if !valid {Text(seasonal ? "Enter a name and 1–100 years." : "Enter a name and 1–1,200 months.").foregroundStyle(rust)}
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,5)
            }
            HStack{
                Button("Cancel"){open(nil)}
                if editing {Button("Delete"){deleting=true}}
                Spacer()
                Button(log && !editing ? "Mark done" : "Save"){
                    let completed=book.entries.first{$0.id==draft.job.id}
                    var b=book
                    if b.commit(today){
                        model.update(b)
                        if log && !editing,let completed {model.celebrate(completed)}
                        tab=log && editing ? "History" : "Jobs";year=draft.when.year;month=nil
                    }
                }.buttonStyle(Brush(strong:true)).disabled(!valid).opacity(valid ? 1 : 0.5)
            }
        }
    }
}
