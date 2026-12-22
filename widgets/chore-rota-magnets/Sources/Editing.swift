import SwiftUI

extension RotaPopup {
    func field(_ placeholder: String, _ key: WritableKeyPath<Rota,String>, limit: Int, submit: @escaping () -> Void) -> some View {
        TextField("",text:Binding(get:{ (c.isPreview ? snap.rota : model.rota)[keyPath:key] },set:{ input in
            model.edit { $0[keyPath:key] = String(input.prefix(limit)) }
        }),prompt:Text(placeholder).foregroundColor(Color.faded))
            .accessibilityLabel(placeholder).textFieldStyle(.plain)
            .font(.hand(16)).foregroundStyle(Color.cream).tint(.butter)
            .onSubmit(submit)
            .padding(.horizontal,10).frame(height:34)
            .background(.black.opacity(0.17),in:RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(Color.faded.opacity(0.5)))
    }
    func editor(_ r: Rota,_ today: Int) -> some View {
        let first = r.members.isEmpty
        let start = max(today,r.starts ?? today)
        let membersTab = showPeople || c.previewExample == "People"
        let pageSize = membersTab ? 7 : 4
        let total = membersTab ? r.members.count : r.active.count
        let last = max(0,(total-1)/pageSize)
        let page = min(editPage,last)
        let people = r.needsSetup ? r.members : Array(r.members.dropFirst(page*pageSize).prefix(pageSize))
        let chores = Array(r.active.dropFirst(page*pageSize).prefix(pageSize))
        let addPerson = {
            if r.validName { editPage = r.members.count/7 }
            model.edit { $0.addPerson(today) }
        }
        let addChore = {
            if r.validTitle { editPage = r.active.count/4; showPeople = false }
            model.edit { $0.addChore(today) }
        }
        return ScrollView {
            VStack(alignment:.leading,spacing:12) {
                if first {
                    VStack(spacing:12) {
                        HStack(alignment:.bottom,spacing:14) {
                            Doodle(kind:.plate,size:63).rotationEffect(.degrees(-9))
                            Doodle(kind:.house,size:94)
                            Doodle(kind:.plant,size:63).rotationEffect(.degrees(9))
                        }
                        Text("Whose turn is it?").font(.chalk(24)).foregroundStyle(Color.butter)
                        Text("Add everyone at home, then choose a chore.\nEach time it comes up, the next person takes a turn.")
                            .multilineTextAlignment(.center).foregroundStyle(Color.cream)
                    }.frame(maxWidth:.infinity).padding(.top,23).padding(.bottom,17)
                    Scribble(color:.faded.opacity(0.5))
                }
                if !r.needsSetup {
                    HStack(spacing:14) {
                        ForEach([false,true],id:\.self) { persons in
                            Button {
                                showPeople = persons
                                removing = nil
                                editPage = 0
                            } label: {
                                VStack(spacing:3) {
                                    Text(persons ? "People" : "Chores").font(.chalk(18))
                                        .foregroundStyle(membersTab == persons ? Color.butter:.faded)
                                    Scribble(color:membersTab == persons ? .butter:.clear).frame(width:74)
                                }.frame(height:32)
                            }
                        }
                        Spacer()
                        if last > 0 {
                            arrow(false,label:"Previous page") { editPage = page-1 }.disabled(page == 0)
                            Text("\(page+1) of \(last+1)")
                            arrow(true,label:"Next page") { editPage = page+1 }.disabled(page == last)
                        }
                    }
                }
                if membersTab || r.needsSetup {
                if r.needsSetup { Text("People").font(.chalk(19)).foregroundStyle(Color.sea) }
                HStack {
                    field("Name or nickname",\.name,limit:18,submit:addPerson)
                    action("Add person","plus",primary:true,addPerson).disabled(!r.validName)
                }
                if !r.name.isEmpty && !r.validName {
                    hint("Use a different name for each person.")
                } else if first {
                    hint("Start with yourself. You can change whose turn the tile shows later.")
                } else {
                    hint("Changing the household resets upcoming swaps. Completed turns stay on the board.")
                }
                ForEach(people) { p in
                    HStack {
                        magnet(p)
                        if removing != p.id {
                            Button(r.me == p.id ? "On my tile":"Show on tile") { model.edit { $0.me = p.id } }
                                .foregroundStyle(r.me == p.id ? Color.sea:.cream)
                        }
                        Spacer()
                        remove(p.id,label:p.name) { model.edit { $0.removePerson(p.id,today) } }
                    }.frame(minHeight:30)
                }
                }
                if !first && (!membersTab || r.needsSetup) {
                    if r.needsSetup {
                    Scribble(color:.faded.opacity(0.5))
                    Text("Chores").font(.chalk(19)).foregroundStyle(Color.sea)
                    }
                    HStack {
                        field("Chore name",\.title,limit:36,submit:addChore)
                        action("Add chore","plus",primary:true,addChore).disabled(!r.validTitle)
                    }
                    HStack(spacing:6) {
                        Text("Every")
                        field("1",\.every,limit:5,submit:addChore).frame(width:60)
                        Text(Rota.parse(r.every) == 1 ? "day":"days")
                        Spacer()
                        Text("Starts").foregroundStyle(Color.faded)
                        arrow(false,label:"Start a day earlier") { model.edit { $0.starts = max(today,start-1) } }
                            .disabled(start <= today)
                        Text(start == today ? "Today":Day.label(start)).frame(width:62)
                        arrow(true,label:"Start a day later") { model.edit { $0.starts = start+1 } }
                            .disabled(start >= today+364)
                    }
                    if Rota.parse(r.every) == nil {
                        hint("Enter a whole number from 1 to 365.")
                    } else if !r.title.isEmpty && !r.validTitle {
                        hint("Give each chore a different name.")
                    } else {
                        hint("Use 1 for daily, 7 for weekly or 14 for every other week.")
                    }
                    ForEach(chores) { job in
                        HStack {
                            Doodle(kind:.forChore(job.title),size:30)
                            VStack(alignment:.leading,spacing:1) {
                                Text(job.title).font(.hand(16,bold:true)).lineLimit(2)
                                Text(job.frequency + " · From " + Day.label(job.start)).font(.hand(13)).foregroundStyle(Color.faded)
                            }
                            Spacer()
                            remove(job.id,label:job.title) { model.edit { $0.retire(job.id,today) } }
                        }
                    }
                }
            }.padding(.vertical,14).padding(.trailing,9)
        }.scrollBounceBehavior(.basedOnSize)
    }
    func hint(_ label: String) -> some View {
        Text(label).font(.hand(14)).foregroundStyle(Color.faded).fixedSize(horizontal:false,vertical:true)
    }
    @ViewBuilder func remove(_ id: Int,label: String,perform: @escaping () -> Void) -> some View {
        if removing == id {
            Button("Cancel") { removing = nil }.frame(height:28)
            Button("Remove") { perform(); removing = nil }.foregroundStyle(Color.rose).frame(height:28)
        } else {
            Button { removing = id } label: {
                Image(systemName:"minus.circle").foregroundStyle(Color.rose).frame(width:28,height:28)
            }.accessibilityLabel("Remove " + label).help("Remove " + label)
        }
    }

    func swapPanel(_ r: Rota,_ job: Chore,_ day: Int,_ today: Int) -> some View {
        let owner = r.person(job.owner(day))
        return ScrollView {
            VStack(spacing:13) {
                Doodle(kind:.forChore(job.title),size:74)
                Text(job.title).font(.chalk(24)).multilineTextAlignment(.center)
                HStack(spacing:16) {
                    if let owner { magnet(owner) }
                    Text(Day.weekdays[day-Day.monday(day)] + ", " + Day.label(day)).font(.hand(18))
                }
                Text("Swap turns").font(.chalk(19)).foregroundStyle(Color.butter).padding(.top,12)
                Text("Choose who takes this turn. \(owner?.name ?? "You") will take their next turn in exchange.")
                    .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                    .padding(.horizontal,25)
                ForEach(r.members) { p in
                    if let otherDay = job.trade(on:day,with:p.id,today:today,count:r.members.count) {
                        Scribble(color:.faded.opacity(0.4))
                        HStack {
                            magnet(p)
                            Spacer()
                            Text(Day.label(otherDay) + ", " + String(Day.parts(otherDay).year!)).font(.hand(16))
                            Spacer()
                            action("Swap","arrow.left.arrow.right") {
                                model.edit { $0.swap(job.id,day:day,other:p.id,today:today) }
                                trading = nil
                            }
                        }
                    }
                }
            }.padding(.vertical,22).padding(.horizontal,16)
        }.scrollBounceBehavior(.basedOnSize)
    }
}
