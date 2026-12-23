import SwiftUI

struct PrintButton: ButtonStyle {
    var color:Color = ink
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.bold))
            .foregroundStyle(color == sun ? ink:Color.white)
            .padding(.horizontal,13).frame(minHeight:31)
            .background(RoundedRectangle(cornerRadius:5).fill(color.gradient).shadow(color:ink.opacity(0.7),radius:0,y:configuration.isPressed ? 0:2))
            .offset(y:configuration.isPressed ? 2:0)
    }
}
struct Wall:View {
    @ObservedObject var store:Library
    var index:Bool
    @State var choosing:Int?
    @State var query = ""
    @State var confirm = false
    @State var replay = 0
    var book:Book { store.book }
    var body:some View {
        VStack(spacing:0) {
            Rail()
            VStack(spacing:14) {
                HStack(spacing:10) {
                    ZStack {
                        ForEach(0..<12) { n in
                            Rectangle().fill(rust).frame(width:3,height:39).rotationEffect(.degrees(Double(n)*15))
                        }
                        Circle().fill(sun).frame(width:26,height:26)
                    }.frame(width:42,height:42)
                    Text("Lifespans").font(poster(34))
                    Spacer()
                    if !store.failed && !store.loading {
                        if book.draft != nil {
                            Button("Cancel") { confirm = false; store.change{$0.draft = nil} }
                        } else if book.round != nil {
                            Button("End quiz") { store.change{$0.round = nil} }
                        } else {
                            Button("Add person") { store.change{$0.draft = Draft()} }
                            if choosing == nil {
                                Button("Class quiz") { store.change{$0.round = Round.make(Life.roster)} }.buttonStyle(PrintButton(color:rust))
                            } else { Button("Back") { choosing = nil } }
                        }
                    }
                }
                Rectangle().fill(ink).frame(height:2)
                Group {
                    if store.loading || store.failed {
                        VStack(spacing:18) {
                            Text(store.loading ? "Opening the chart":"Couldn’t read the saved chart").font(poster(23))
                            Chart(match:nil,big:true).frame(height:115)
                            if store.failed {
                                Text("Your saved copy has been left untouched.")
                                Button("Try again") { store.reload() }
                            }
                        }
                    } else if book.draft != nil { editor }
                    else if let r = book.round { quiz(r) }
                    else if let slot = choosing { directory(slot) }
                    else { comparison(book.match) }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            }.padding(.horizontal,24).padding(.vertical,16)
            Rail()
        }.foregroundStyle(ink).font(.system(size:14,weight:.medium))
        .buttonStyle(PrintButton()).background(Cloth())
        .environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en_US"))
        .overlay(alignment:.bottom) {
            if store.writeError || store.full {
                HStack {
                    Text(store.full ? "Storage full. Shorten the entry or remove a person.":"Changes are in memory only.").foregroundStyle(.white)
                    Button(store.full ? "OK":"Retry") { store.full = false; store.flush() }.buttonStyle(PrintButton(color:sun))
                }.padding(8).background(ink)
            }
        }
        .onAppear { if index { choosing = 0 } }
    }
    func row(_ i:Int,_ person:Life?,_ locked:Bool) -> some View {
        let color = i == 0 ? sea:rust
        return Button {
            query = ""
            choosing = i
        } label:{
            HStack(spacing:10) {
                Circle().fill(color.gradient).frame(width:15,height:15)
                Text(person?.name ?? (i == 0 ? "Choose first person":"Choose second person")).font(poster(19)).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength:4)
                if let person { Text(person.dates).monospacedDigit().fixedSize() }
                if !locked { Image(systemName:"chevron.down").font(.system(size:13,weight:.bold)) }
            }.padding(.horizontal,12).frame(height:43)
            .background(Color.white.opacity(0.32))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(color,lineWidth:1.6))
        }.buttonStyle(.plain).allowsHitTesting(!locked).focusable(!locked).help(person?.name ?? "Choose a person")
    }
    func comparison(_ m:Match?,locked:Bool = false) -> some View {
        VStack(spacing:9) {
            row(0,m?.a ?? book.find(book.first),locked)
            Chart(match:m,big:true,preview:store.preview).frame(minHeight:75)
                .id((m?.a.id ?? "")+"/"+(m?.b.id ?? "")+String(replay))
            row(1,m?.b ?? book.find(book.second),locked)
            if let m {
                HStack {
                    Text(m.years < 0 ? m.value:m.years == 0 ? "Same year · uncertain":m.value+" together")
                        .font(poster(21)).minimumScaleFactor(0.68).lineLimit(1)
                    Spacer(minLength:6)
                    Text(m.years < 0 ? "No overlap":m.range).bold().fixedSize()
                }.padding(.horizontal,12).frame(height:41).background((m.years < 0 ? Color.white.opacity(0.38):sun))
                if m.years >= 0 {
                    HStack {
                        age(m,m.a,sea)
                        age(m,m.b,rust)
                    }
                }
                if !locked {
                    HStack {
                        Text(m.years == 0 ? "Year alone can’t establish overlap.":"Elapsed years • Ages are approximate • c. means circa").font(.system(size:12))
                        Spacer()
                        Button("Replay") { replay += 1 }
                    }
                }
            } else {
                Text("Could they have met?").font(poster(24)).padding(.top,8)
                Text("Choose two people above to find their shared years.\nSearch the collection or add someone from your lesson.")
                    .multilineTextAlignment(.center).lineSpacing(4)
            }
        }
    }
    func age(_ m:Match,_ p:Life,_ color:Color) -> some View {
        HStack(spacing:6) {
            Circle().fill(color).frame(width:10,height:10)
            Text(p.short).lineLimit(1)
            Text("· Age "+m.ages(p)).bold().fixedSize()
        }.frame(maxWidth:.infinity)
    }
    func directory(_ slot:Int) -> some View {
        let other = slot == 0 ? book.second:book.first
        let list = book.people.filter{query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)}
        return VStack(spacing:10) {
            HStack {
                TextField("Find a person",text:$query).textFieldStyle(.plain).padding(9).background(.white.opacity(0.5)).border(ink)
                Text("\(list.count) found").bold()
            }
            ScrollView {
                LazyVStack(spacing:2) {
                    if list.isEmpty {
                        Text("No matching names").font(poster(22)).padding(.top,32)
                        Chart(match:nil,big:true).frame(height:85)
                        Text("Try a shorter name or add a person.")
                    }
                    ForEach(list) { p in
                        HStack {
                            Button {
                                store.change { if slot == 0 { $0.first = p.id } else { $0.second = p.id } }
                                choosing = nil
                            } label:{
                                HStack {
                                    Text(p.name).font(poster(15)).multilineTextAlignment(.leading)
                                    Spacer()
                                    Text(p.id == other ? "Already selected":p.dates).fixedSize()
                                }.padding(9).background(.white.opacity(0.34))
                            }.buttonStyle(.plain).disabled(p.id == other)
                            if book.custom.contains(where:{$0.id == p.id}) {
                                Button("Edit") { store.change{$0.draft = Draft(p)} }
                            }
                        }
                    }
                }
            }
        }
    }
    func binding<T>(_ key:WritableKeyPath<Draft,T>,_ fallback:T) -> Binding<T> {
        Binding(get:{book.draft?[keyPath:key] ?? fallback},set:{ value in store.change{$0.draft?[keyPath:key] = value} })
    }
    func adjust(_ year:Binding<String>,_ bc:Binding<Bool>,_ delta:Int) {
        let current = Int(year.wrappedValue) ?? 0
        let signed = (1...9999).contains(current) ? (bc.wrappedValue ? -current:current):0
        let next = Life.shift(signed,delta)
        year.wrappedValue = String(next.magnitude)
        bc.wrappedValue = next < 0
    }
    func dateRow(_ title:String,_ year:Binding<String>,_ bc:Binding<Bool>,_ approx:Binding<Bool>) -> some View {
        HStack {
            Text(title).font(poster(16)).frame(width:60,alignment:.leading)
            Button("−") { adjust(year,bc,-1) }.accessibilityLabel("Earlier year")
            TextField("Year",text:year).textFieldStyle(.plain).padding(9).background(.white.opacity(0.5)).border(ink)
            Button("+") { adjust(year,bc,1) }.accessibilityLabel("Later year")
            ForEach([true,false],id:\.self) { flag in
                Button(flag ? "BC":"AD") { bc.wrappedValue = flag }.buttonStyle(PrintButton(color:bc.wrappedValue == flag ? sun:ink))
            }
            Button(approx.wrappedValue ? "c. Approximate":"Exact year") { approx.wrappedValue.toggle() }.buttonStyle(PrintButton(color:approx.wrappedValue ? rust:sea)).frame(width:131)
        }
    }
    var editor:some View {
        let editing = book.find(book.draft?.id) != nil
        return VStack(alignment:.leading,spacing:17) {
            Text(editing ? "Edit person":"New person").font(poster(24))
            TextField("Full name",text:binding(\.name,"")).textFieldStyle(.plain).padding(10).background(.white.opacity(0.5)).border(ink)
            dateRow("Born",binding(\.birth,""),binding(\.bc,false),binding(\.early,false))
            dateRow("Died",binding(\.death,""),binding(\.diedBC,false),binding(\.late,false))
            Text("Enter years from 1 to 9999. Death must follow or match birth.\nClick Exact year to mark an estimate. AD 1 follows 1 BC.").lineSpacing(4)
            HStack {
                if confirm {
                    Text("Delete this person?").bold()
                    Button("Keep") { confirm = false }
                    Button("Yes, delete") {
                        if let id = book.draft?.id { store.change{$0.remove(id)} }
                        confirm = false
                        choosing = nil
                    }.buttonStyle(PrintButton(color:rust))
                } else {
                    if editing { Button("Delete") { confirm = true }.buttonStyle(PrintButton(color:rust)) }
                    Spacer()
                    if book.draft?.person == nil { Text("Check name and years").font(.caption) }
                    Button(editing ? "Save changes":"Add to chart") {
                        let slot = choosing
                        store.change { b in
                            let id = b.draft?.person?.id
                            let old = b
                            b.save()
                            if !editing && slot != nil {
                                b.first = slot == 0 ? id:old.first
                                b.second = slot == 1 ? id:old.second
                            }
                        }
                        choosing = nil
                    }.buttonStyle(PrintButton(color:sea)).disabled(book.draft?.person == nil).opacity(book.draft?.person == nil ? 0.5:1)
                }
            }
        }
    }
    @ViewBuilder func quiz(_ r:Round) -> some View {
        if let m = r.question(r.step) {
            VStack(spacing:12) {
                HStack {
                    Text("QUESTION \(r.step+1) OF 5").tracking(2).bold()
                    Spacer()
                    Text("\(r.score) correct").bold()
                }
                if r.answers.indices.contains(r.step) {
                    comparison(m,locked:true)
                    HStack {
                        Text((r.answers[r.step] == (m.years > 0) ? "Correct! ":"Try again next time. ") + (m.years > 0 ? "They overlapped.":"They lived apart.")).bold()
                        Spacer()
                        Button(r.step == 4 ? "See score":"Next pair") { store.change{$0.round?.step += 1} }
                    }
                } else {
                    Spacer()
                    Text("Could they have met?").font(poster(29))
                    Text("Consider only whether their lives overlapped.")
                    Text(m.a.name).font(poster(22)).foregroundStyle(sea)
                    Text("?").font(poster(35)).frame(width:46,height:46).background(Circle().fill(sun.gradient)).accessibilityHidden(true)
                    Text(m.b.name).font(poster(22)).foregroundStyle(rust)
                    Spacer()
                    HStack(spacing:16) {
                        ForEach([true,false],id:\.self) { yes in
                            Button(yes ? "Yes, they could":"No, they couldn’t") {
                                store.change { if $0.round?.answers.count == r.step { $0.round?.answers.append(yes) } }
                            }.buttonStyle(PrintButton(color:yes ? sea:rust))
                        }
                    }
                }
            }
        } else {
            VStack(spacing:20) {
                Text("Round complete").font(poster(25))
                Text("\(r.score) of 5 correct").font(poster(36)).padding().background(sun)
                Button("Another round") { store.change{$0.round = Round.make(Life.roster)} }
            }
        }
    }
}
