import SwiftUI

struct CalendarPage: View {
    @Binding var month:Day
    let selected:Day?
    let today:Day
    let jobs:[Job]
    let pick:(Day)->Void
    var body:some View {
        VStack(spacing:6) {
            HStack {
                arrow(-1)
                Spacer()
                Text(month.title).font(.system(size:18,weight:.bold,design:.serif))
                Spacer()
                arrow(1)
            }
            Grid(horizontalSpacing:3,verticalSpacing:2) {
                GridRow {
                    ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self) { d in
                        Text(d).caption().frame(maxWidth:.infinity)
                    }
                }
                ForEach(0..<6,id:\.self) { row in
                    GridRow {
                        ForEach(0..<7,id:\.self) { col in
                            let day = row*7+col+1-month.offset
                            if day >= 1 && day <= month.length {
                                cell(Day(month.year,month.month,day))
                            } else { Color.clear.frame(height:32) }
                        }
                    }
                }
            }
        }
    }
    func cell(_ date:Day) -> some View {
        let count = jobs.filter{$0.due == date}.count
        let active = selected == date
        return Button { pick(date) } label: {
            VStack(spacing:0) {
                Text("\(date.day)").font(.system(size:14,weight:.semibold))
                if count>0 { Text("\(count) due").font(.system(size:10,weight:.bold)).lineLimit(1) }
            }.foregroundStyle(active ? Color.linen : count > 0 ? Color.rust : Color.ink)
                .frame(maxWidth:.infinity).frame(height:32)
                .background(RoundedRectangle(cornerRadius:5).fill(active ? Color.pine : count > 0 ? Color.rust.opacity(0.11) : Color.ink.opacity(0.04)))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(date == today ? Color(0xcf8a30) : .clear,lineWidth:2))
        }.buttonStyle(.plain)
    }
    func arrow(_ n:Int) -> some View {
        Button { month=month.shifting(n) } label: { Image(systemName:n<0 ? "chevron.left" : "chevron.right") }
            .buttonStyle(StudioButton()).accessibilityLabel(n<0 ? "Previous month" : "Next month")
            .disabled(month.shifting(n) == month)
    }
}
struct Editor: View {
    @ObservedObject var model:Studio
    @Binding var month:Day
    @Binding var draft:Draft
    var done:(Job)->Void
    @State private var warning=""
    func field(_ label:String,_ value:Binding<String>,_ placeholder:String = "") -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).caption()
            TextField("",text:value,prompt:Text(placeholder).foregroundColor(Color.ink.opacity(0.62)))
                .textFieldStyle(.plain).accessibilityLabel(label)
                .padding(.horizontal,8).frame(height:32).frame(maxWidth:.infinity)
                .background(RoundedRectangle(cornerRadius:5).fill(Color(0xfff9ec))
                    .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(Color.ink.opacity(0.26))))
        }
    }
    var body:some View {
        HStack(spacing:16) {
            VStack(alignment:.leading,spacing:11) {
                Text(model.book.jobs.contains{$0.id == draft.id} ? "Edit commission" : "New commission")
                    .font(.system(size:22,weight:.semibold,design:.serif))
                field("Client",$draft.client,"Client name")
                field("Description",$draft.details,"Subject, medium or notes")
                field("Canvas size",$draft.size,"18 × 24 in")
                HStack {
                    field("Price ($)",$draft.price,draft.stage == .enquiry ? "0" : "")
                    field("Deposit",$draft.deposit,draft.stage == .enquiry ? "0" : "")
                    field("Later paid",$draft.further)
                }
                HStack {
                    field("Rounds agreed",$draft.agreed)
                    field("Rounds used",$draft.used)
                }
                Text("Stage").caption()
                Grid(horizontalSpacing:6,verticalSpacing:6) {
                    ForEach(0..<2,id:\.self) { row in
                        GridRow {
                            ForEach(0..<3,id:\.self) { col in
                                let stage=Stage.allCases[3*row+col]
                                let active=stage == draft.stage
                                Button { draft.stage=stage } label: { Text(stage.name).frame(maxWidth:.infinity) }
                                    .buttonStyle(StudioButton(color:active ? Color.pine : Color(0xe1c69e),text:active ? Color.linen : Color.ink))
                            }
                        }
                    }
                }
            }.padding(18).frame(width:348,height:512).background(Paper())
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    Text("Deadline").caption()
                    Spacer()
                    Text(draft.due.label).bold()
                }
                CalendarPage(month:$month,selected:draft.due,today:model.today,jobs:[]) { draft.due=$0 }
                Button("Today") { draft.due=model.today; month=model.today.first }.buttonStyle(.plain).bold().foregroundStyle(Color.rust)
                Divider()
                if draft.stage != .done {
                    Button { draft.remind.toggle() } label: {
                        HStack {
                            Image(systemName:draft.remind ? "checkmark.square.fill" : "square").font(.system(size:18))
                            Text("Remind me 3 days before at 9 AM")
                        }
                    }.buttonStyle(.plain)
                }
                Text(warning.isEmpty ? "Draft saved locally as you type." : warning)
                    .foregroundStyle(warning.isEmpty ? Color.pine : Color.rust).font(.system(size:12,weight:.medium)).fixedSize(horizontal:false,vertical:true)
                Spacer(minLength:0)
                HStack {
                    Button("Discard") { model.change { $0.draft=nil } }.buttonStyle(StudioButton(color:Color(0xe1c69e),text:Color.ink))
                    Spacer()
                    Button("Save job") {
                        do {
                            let job = try draft.make()
                            var check = model.book
                            check.put(job)
                            check.draft=nil
                            _ = try check.encode()
                            model.change { $0=check }
                            done(job)
                        } catch { warning = error.localizedDescription }
                    }
                }
            }.padding(18).frame(width:316,height:512).background(Paper())
        }.foregroundStyle(Color.ink).tint(Color.pine).environment(\.colorScheme,.light)
    }
}
