import SwiftUI

extension Kitchen {
    func startEdit(_ p:Potato) { go(.edit(p.id)) }
    func startPass(_ p:Potato) {
        recipient = book.recipients?[p.id] ?? ""
        go(.pass(p.id))
    }
    func draft(_ p:Potato?) -> Draft {
        if let p {
            return book.edits?[p.id] ?? Draft(meeting:p.meeting,lines:p.title,date:p.due,editID:p.id,owner:p.owner)
        }
        return book.draft ?? Draft()
    }
    func update(_ p:Potato?,_ mutate:(inout Draft)->Void) {
        var d = draft(p)
        mutate(&d)
        note = ""
        store.change { b in
            if let p {
                if b.edits == nil { b.edits = [:] }
                b.edits?[p.id] = d
            } else { b.draft = d }
        }
    }
    func bind(_ p:Potato?,_ key:WritableKeyPath<Draft,String>) -> Binding<String> {
        Binding(get:{ draft(p)[keyPath:key] },set:{ value in update(p) { $0[keyPath:key] = value } })
    }
    func form(_ p:Potato?) -> some View {
        let d = draft(p)
        let date = d.date ?? today
        return ScrollView {
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Portrait(heat:p?.heat(today) ?? .cool,active:false).frame(width:76,height:70)
                    VStack(alignment:.leading,spacing:4) {
                        Text(p == nil ? "Add meeting actions" : "Edit action").font(.system(size:22,weight:.bold,design:.serif))
                        Text(p == nil ? "One action per line. Dates in the text take priority." : "Your changes stay in a draft until you save.").caption()
                    }
                }
                Text("Meeting").caption()
                Field(hint:"Meeting name",value:bind(p,\.meeting))
                if let p {
                    HStack {
                        if p.finished == nil {
                            Text("Held by \(p.owner)")
                            Spacer()
                            Button("Pass") { startPass(p) }.buttonLook()
                        } else {
                            Text("Holder").caption()
                            Field(hint:"Holder",value:bind(p,\.owner))
                        }
                    }
                }
                HStack {
                    Text(p == nil ? "Actions" : "Action").caption()
                    Spacer()
                    if p == nil { Text("Use “by today”, “by Friday” or “by Jul 8”.").caption() }
                }
                ZStack(alignment:.topLeading) {
                    TextEditor(text:bind(p,\.lines))
                        .scrollContentBackground(.hidden).font(.system(size:15,design:.rounded))
                        .frame(height:p == nil ? 110 : 54).accessibilityLabel("Action text")
                    if d.lines.isEmpty {
                        Text(p == nil ? "Sam: send the quote by Friday" : "Describe the action")
                            .foregroundStyle(Color.dim).padding(.leading,6).allowsHitTesting(false)
                    }
                }.well()
                HStack {
                    Text(p == nil ? "Default due date" : "Original due date").caption()
                    Spacer()
                    Button { picking = true; note = "" } label:{ Label(date.label,systemImage:"calendar") }.buttonLook()
                }
                if let p, let follow = p.deferred {
                    HStack {
                        Text("Snoozed to \(follow.full)").caption()
                        Spacer()
                        Button("End snooze") {
                            store.change { b in
                                if let i = b.items.firstIndex(where:{ $0.id == p.id }) { b.items[i].deferred = nil }
                            }
                        }.buttonLook()
                    }
                }
                HStack {
                    if let p { Button("Delete") { go(.remove(p.id)) }.buttonLook(.danger) }
                    if p.map({ book.edits?[$0.id] != nil }) ?? (book.draft != nil) {
                        Button("Discard draft") {
                            if let p { store.change { $0.edits?[p.id] = nil } }
                            else { store.change { $0.draft = nil } }
                            note = ""
                        }.buttonLook(.quiet)
                    }
                    Spacer()
                    Button(p == nil ? "Add actions" : "Save changes") { submit(p) }
                        .buttonLook(.gold,true).keyboardShortcut(.return,modifiers:.command)
                }
                if let p { history(p) }
            }.padding(16).tray(.toast)
        }
    }
    func history(_ p:Potato) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Text("Pass history").font(.headline)
            if (p.trail ?? []).isEmpty { Text("Still with the first holder.").caption() }
            ForEach(Array((p.trail ?? []).enumerated()),id:\.offset) { _,h in
                Text("\(h.from) → \(h.to)  ·  \(h.day.full)").caption()
            }
        }
    }
    func submit(_ p:Potato?) {
        let d = draft(p)
        do {
            if let p {
                guard !d.lines.clean.isEmpty, !d.meeting.clean.isEmpty, !d.owner.clean.isEmpty else {
                    throw Issue("Keep a meeting, a holder and an action.")
                }
                guard let i = book.items.firstIndex(where:{ $0.id == p.id }) else { return }
                let ok = store.change { b in
                    b.items[i].title = d.lines.clean
                    b.items[i].meeting = d.meeting.clean
                    b.items[i].due = d.date ?? p.due
                    if p.finished != nil { b.items[i].owner = d.owner.clean }
                    if let snoozed = p.deferred, let due = d.date, due >= snoozed { b.items[i].deferred = nil }
                    b.edits?[p.id] = nil
                }
                guard ok else { return }
            } else {
                let items = try Capture.parse(d.lines,meeting:d.meeting,fallback:d.date ?? today,today:today)
                guard store.change({ b in b.items += items; b.draft = nil }) else { return }
                tab = 0
                person = nil
            }
            go(.home)
        } catch { note = (error as? Issue)?.message ?? "Check the action and try again." }
    }
    var picker:some View {
        VStack(alignment:.leading,spacing:14) {
            Text("Choose a due date").font(.title2.bold())
            DateShelf(today:today,selected:draft(current).date ?? today) { day in
                update(current) { $0.date = day }
                picking = false
            }
        }
    }
    func confirm(_ p:Potato) -> some View {
        ScrollView {
            VStack(spacing:16) {
                Portrait(heat:p.heat(today),active:false).frame(width:152,height:140)
                Text("Delete this action?").font(.title2.bold())
                Text(p.title).font(.headline)
                Text("\(p.owner)  ·  \(p.meeting)").caption()
                Text("This also removes its history and any credit for finishing it.").foregroundStyle(Color.dim)
                HStack {
                    Button("Keep action") { go(.edit(p.id)) }.buttonLook(.clay,true)
                    Button("Delete permanently") {
                        if store.change({ b in
                            b.items.removeAll { $0.id == p.id }
                            b.edits?[p.id] = nil
                            b.recipients?[p.id] = nil
                        }) {
                            if book.items.isEmpty { person = nil; tab = 0 }
                            go(.home)
                        }
                    }.buttonLook(.danger,true)
                }
            }.multilineTextAlignment(.center).frame(maxWidth:.infinity).padding(24).tray(.ember)
        }
    }
    func snoozePage(_ p:Potato) -> some View {
        let first = max(p.target,today).plus(1)
        return ScrollView {
            VStack(alignment:.leading,spacing:12) {
                Text("Snooze until").font(.title2.bold())
                Text(p.title).font(.headline)
                Text("Pick a date after \(max(p.target,today).full). On-time credit still uses \(p.due.full).").caption()
                DateShelf(today:today,selected:first,earliest:first) { day in
                    do {
                        var next = p
                        try next.snooze(to:day,today:today)
                        if store.change({ b in
                            if let i = b.items.firstIndex(where:{ $0.id == p.id }) { b.items[i] = next }
                        }) { go(.home) }
                    } catch { note = "Pick a later date." }
                }
            }
        }
    }
    func passPage(_ p:Potato) -> some View {
        let event = store.flight
        let sample = c.previewExample == "Passing" || c.previewExample == "Catch"
        let old = event?.potato ?? p
        let name = sample ? "Jo" : event?.to ?? recipient.clean
        return ScrollView {
            VStack(alignment:.leading,spacing:12) {
                Text("Pass the potato").font(.system(size:23,weight:.bold,design:.serif))
                Text(old.title).font(.headline)
                VStack(spacing:4) {
                    Group {
                        if event != nil || sample {
                            Toss(heat:old.heat(today),preview:c.previewExample).id(event?.id)
                        } else {
                            ThrowFrame(heat:old.heat(today),seconds:0)
                        }
                    }.frame(height:188)
                    HStack(spacing:40) {
                        Text(old.owner).frame(width:200)
                        Text(name.isEmpty ? "New holder" : name).frame(width:200)
                    }.font(.system(size:15,weight:.bold,design:.rounded))
                }.padding(12).tray(.toast)
                Field(hint:"New holder’s name",value:Binding(get:{ sample ? "Jo" : recipient },set:{ value in
                    recipient = value
                    note = ""
                    store.change { b in
                        if b.recipients == nil { b.recipients = [:] }
                        b.recipients?[p.id] = value
                    }
                }))
                .onSubmit { pass(p) }
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack {
                        ForEach(book.people.filter { $0.personKey != old.owner.personKey },id:\.self) { holder in
                            Button(holder) {
                                recipient = holder
                                store.change { b in
                                    if b.recipients == nil { b.recipients = [:] }
                                    b.recipients?[p.id] = holder
                                }
                            }.buttonLook()
                        }
                    }.padding(.bottom,3)
                }
                HStack {
                    Text("Keeps the due date and pass history.").caption()
                    Spacer()
                    Button("Pass potato") { pass(p) }.buttonLook(.gold,true)
                        .disabled(name.isEmpty || name.personKey == old.owner.personKey)
                }
            }.disabled(event != nil)
        }
    }
    func pass(_ p:Potato) {
        guard store.flight == nil else { return }
        do {
            var next = p
            try next.pass(to:recipient,on:today)
            guard store.change({ b in
                if let i = b.items.firstIndex(where:{ $0.id == p.id }) { b.items[i] = next }
                b.edits?[p.id]?.owner = next.owner
                b.recipients?[p.id] = nil
            }) else { return }
            store.toss(p,to:next.owner,reduce:reduce)
            if reduce { go(.home) }
        } catch { note = "Choose a different holder." }
    }
}
