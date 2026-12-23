import SwiftUI

extension VetScalePopup {
    private func entryText(_ key: WritableKeyPath<Note,String>) -> Binding<String> {
        Binding(get:{face.log.note?[keyPath:key] ?? ""},set:{ value in
            mutate { $0.note?[keyPath:key] = value }
        })
    }
    private func targetText(_ key: WritableKeyPath<RangeNote,String>) -> Binding<String> {
        Binding(get:{face.log.rangeNote?[keyPath:key] ?? ""},set:{ value in
            mutate { $0.rangeNote?[keyPath:key] = value }
        })
    }
    @ViewBuilder func editor(_ f:Face,_ note:Note) -> some View {
        HStack {
            Text(note.editing == nil ? "New weighing" : "Edit weighing").heading(21)
            Spacer()
            Button { calendar = true } label: { Label(note.day.label,systemImage:"calendar") }
        }
        HStack(spacing:20) {
            scene(f,weight:note.weight).frame(width:180,height:100)
            VStack(alignment:.leading,spacing:4) {
                Text(f.pet.rawValue + " weight").caption()
                Text(note.weight.map { Mass.kg($0) } ?? "Awaiting weight").heading(note.weight == nil ? 20 : 30)
                Text(note.holding ? "Combined minus yours" : "Direct reading").caption(.mint)
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
        VStack(spacing:9) {
            HStack(spacing:7) {
                ForEach([false,true],id:\.self) { holding in
                    Button {
                        mutate { $0.note?.holding = holding }
                    } label: {
                        Text(holding ? "Holding my \(f.pet.rawValue.lowercased())" : "\(f.pet.rawValue) alone").frame(maxWidth:.infinity)
                    }.buttonStyle(Cap(tint:note.holding == holding ? .mint : nil))
                }
            }
            if note.holding {
                HStack {
                    Kilograms(title:"You and your \(f.pet.rawValue.lowercased())",text:entryText(\.together))
                    Image(systemName:"minus").padding(.top,16)
                    Kilograms(title:"You alone",text:entryText(\.alone))
                }
            } else {
                Kilograms(title:"Scale reading",text:entryText(\.direct))
            }
            if note.day > f.today { Text("Choose today or an earlier date.").caption(.honey) }
            else if let error = note.error { Text(error).caption(.honey) }
            else { Text(note.holding ? "Only the difference goes in the record." : "Enter kilograms with up to two decimal places.").caption() }
        }.well()
        condition(f,note)
        Spacer(minLength:0)
        HStack {
            if note.editing != nil {
                Button("Delete") { confirm = true }.buttonStyle(Cap(height:36))
            }
            Spacer()
            Button("Cancel") { mutate { $0.note = nil } }.buttonStyle(Cap(height:36))
            Button("Save weighing") {
                store.checkDay()
                mutate { $0.commit(today:store.today) }
            }.buttonStyle(Cap(tint:.honey,height:36))
                .disabled(note.weight == nil || note.day > f.today)
                .keyboardShortcut(.defaultAction)
        }
    }
    func condition(_ f:Face,_ note:Note) -> some View {
        let cues = f.pet.cues(note.score ?? 0)
        return VStack(alignment:.leading,spacing:9) {
            HStack {
                Text("Body condition").heading()
                Spacer()
                if note.score != nil {
                    Button("Clear score") { mutate { $0.note?.score = nil } }.buttonStyle(Cap(height:24))
                } else { Text("Optional • your assessment").caption() }
            }.frame(height:24)
            HStack(spacing:6) {
                ForEach(1...9,id:\.self) { score in
                    Button { mutate { $0.note?.score = score } } label: {
                        Text("\(score)").frame(maxWidth:.infinity)
                    }.buttonStyle(Cap(tint:note.score == score ? .honey : nil,height:32))
                    .accessibilityLabel("Score \(score) of 9")
                }
            }
            if cues.count == 3 {
                ForEach(0..<3,id:\.self) { i in
                    HStack {
                        Text(["Ribs","Waist","Tummy"][i]).caption(.mint).frame(width:64,alignment:.leading)
                        Text(cues[i]).caption(.milk)
                    }
                }
            } else {
                Text("Choose a score to see its description. Feel the ribs gently, look down at the waist and view the tummy from the side.").caption()
                    .fixedSize(horizontal:false,vertical:true).frame(height:60,alignment:.top)
            }
        }.well()
    }
    @ViewBuilder func target(_ f:Face,_ draft:RangeNote) -> some View {
        HStack {
            Text("Vet target").heading(22)
            Spacer()
            Text(f.pet.rawValue + " weight").caption()
        }
        scene(f,weight:f.last?.weight).frame(height:142)
        VStack(alignment:.leading,spacing:12) {
            Text("Use the range your vet gave you.").heading()
            HStack {
                Kilograms(title:"Lower weight",text:targetText(\.low))
                Kilograms(title:"Upper weight",text:targetText(\.high))
            }
            if let band = draft.band {
                Text("Target  •  " + band.label).caption(.mint)
            } else {
                Text("Enter two weights in order, from 0.01 to 999.99 kg.").caption(.honey)
            }
        }.well()
        if f.last != nil {
            WeightTrace(log:Journal(entries:f.log.entries,target:draft.band)).frame(height:103).well()
        } else {
            Text("The target band will appear on your chart after the first weighing.").caption()
        }
        Spacer(minLength:0)
        HStack {
            if f.log.target != nil {
                Button("Remove target") { confirm = true }
            }
            Spacer()
            Button("Cancel") { mutate { $0.rangeNote = nil } }
            Button("Save target") {
                if let band = draft.band { mutate { $0.target = band; $0.rangeNote = nil } }
            }.buttonStyle(Cap(tint:.honey,height:36)).disabled(draft.band == nil)
                .keyboardShortcut(.defaultAction)
        }
    }
}

struct DayPanel: View {
    let selected: Day
    let today: Day
    var pick: (Day?) -> Void
    @State private var month: Day?
    var body: some View {
        let first = month ?? selected.first
        let skip = Day.calendar.component(.weekday,from:first.date)-1
        VStack(spacing:14) {
            HStack {
                step(-12,first)
                step(-1,first)
                Spacer()
                Text(first.monthName + " \(String(first.key/10000))").heading()
                Spacer()
                step(1,first)
                step(12,first)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:7),spacing:6) {
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self) { label in
                    Text(label).caption()
                }
                ForEach(0..<42,id:\.self) { index in
                    let day = first.adding(days:index-skip)
                    if day.month == first.month {
                        Button { pick(day) } label: {
                            Text(String(day.key%100)).frame(maxWidth:.infinity)
                        }.buttonStyle(Cap(tint:day == selected ? .honey : day == today ? .mint : nil))
                            .disabled(day > today)
                    } else {
                        Color.clear.frame(height:31)
                    }
                }
            }
            HStack {
                Button("Cancel") { pick(nil) }
                Spacer()
                Button("Today") { pick(today) }.buttonStyle(Cap(tint:.mint))
            }
        }
        .padding(16).frame(width:390)
        .background(enamel,in:RoundedRectangle(cornerRadius:16))
        .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(Color.muted.opacity(0.34)))
    }
    private func step(_ n:Int,_ first:Day) -> some View {
        let next = first.adding(months:n)
        return Button { month = next } label: {
            Image(systemName:"chevron." + (n < 0 ? "left" : "right") + (abs(n) == 12 ? ".2" : ""))
        }.disabled(next > today.first || !next.valid)
         .accessibilityLabel((n < 0 ? "Previous " : "Next ") + (abs(n)==12 ? "year" : "month"))
    }
}
