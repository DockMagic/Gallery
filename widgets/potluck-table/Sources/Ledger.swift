import SwiftUI
import DockMagicKit

extension TablePopup {
    func binding(_ key: WritableKeyPath<Ticket,String>) -> Binding<String> {
        Binding(get:{ book.ticket?[keyPath:key] ?? "" }, set:{ text in
            warning = ""
            model.change { $0.ticket?[keyPath:key] = text }
        })
    }
    func targetField(_ course: Course?) -> Binding<String> {
        Binding(get:{
            let s = book.settings ?? Targets(plan)
            if let course { return s.shares[course.rawValue] ?? "" }
            return s.guests
        },set:{ text in
            warning = ""
            model.change { b in
                var s = b.settings ?? Targets(b.lunch)
                if let course { s.shares[course.rawValue] = text }
                else { s.guests = text }
                b.settings = s
            }
        })
    }
    var cancel: some View {
        Button("Cancel") {
            warning = ""
            deleting = false
            model.change { $0.ticket = nil; $0.settings = nil }
        }.buttonStyle(PaperButton())
    }
    func targets(_ s: Targets) -> some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {
                Text(plan.guests == 0 ? "How many people are coming?" : "Guest count").font(serif(20))
                Spacer()
                PaperField(label:"Guests",value:targetField(nil)).frame(width:108)
                Text("guests")
            }
            Text("Set each target as a share of guests. Portions round up. Mains and sides start at 100%.")
                .foregroundStyle(Color.umber)
            HStack(spacing:9) {
                ForEach(Course.allCases) { course in
                    VStack(alignment:.leading,spacing:5) {
                        Text(course.title).font(type(13,.bold))
                        PaperField(label:"Share",value:targetField(course),suffix:"%")
                        let n = (s.guests.whole(1...9999) ?? 0)
                        if let pct = s.percent(course), n > 0 {
                            Text(quantity((n*pct+99)/100,"portion")).font(type(11)).foregroundStyle(Color.umber)
                        }
                    }.frame(maxWidth:.infinity,alignment:.topLeading)
                }
            }
            Text(warning.isEmpty ? "For supplies, count how many people the plates, cups or other items will serve." : warning)
                .foregroundStyle(warning.isEmpty ? Color.umber : Color.redInk).font(type(12))
            Spacer(minLength:0)
            HStack {
                Button("Use suggested shares") {
                    warning = ""
                    model.change { b in
                        var fresh = Targets(Lunch())
                        fresh.guests = s.guests
                        b.settings = fresh
                    }
                }.buttonStyle(PaperButton())
                Spacer()
                if plan.guests > 0 { cancel }
                Button(plan.guests == 0 ? "Set the table" : "Save targets") {
                    if let problem = s.problem { warning = problem; return }
                    model.change { b in s.apply(to:&b.lunch); b.settings = nil }
                    warning = ""
                }.buttonStyle(PaperButton(fill:.basil,foreground:.paper)).keyboardShortcut(.defaultAction)
            }
        }
    }
    func ticketForm(_ ticket: Ticket) -> some View {
        VStack(alignment:.leading,spacing:10) {
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:4) {
                    Text("Dish or supply")
                    PaperField(label:"What’s coming?",value:binding(\.name))
                }
                VStack(alignment:.leading,spacing:4) {
                    Text("Brought by")
                    PaperField(label:"Name or nickname",value:binding(\.who))
                }.frame(width:195)
                VStack(alignment:.leading,spacing:4) {
                    Text("Portions")
                    PaperField(label:"How many?",value:binding(\.portions))
                }.frame(width:110)
            }
            HStack(spacing:6) {
                ForEach(Course.allCases) { course in
                    let on = ticket.course == course
                    Button {
                        model.change { $0.ticket?.course = course }
                    } label:{
                        Text(course.title).font(type(13,.bold)).frame(maxWidth:.infinity).frame(height:30)
                            .foregroundStyle(on ? Color.paper : Color.ink)
                            .background(on ? Color.basil : Color(0xF2E0BE),in:RoundedRectangle(cornerRadius:8))
                    }.buttonStyle(.plain)
                }
            }
            HStack {
                Text("Allergens")
                PaperField(label:"e.g. nuts, gluten, milk",value:binding(\.allergens))
            }
            Text(warning.isEmpty ? (ticket.course == .supplies ? "Count one portion per person served by these supplies." : "Leave blank if unknown. Always check ingredients with the person bringing the dish.") : warning)
                .font(type(12)).foregroundStyle(warning.isEmpty ? Color.umber : Color.redInk)
            Spacer(minLength:0)
            HStack {
                if let id = ticket.editing {
                    if deleting {
                        Text("Remove this dish?").font(type(14,.bold))
                        Button("Keep") { deleting = false }.buttonStyle(PaperButton())
                        Button("Delete dish") {
                            model.change { b in
                                b.lunch.dishes.removeAll { $0.id == id }
                                b.ticket = nil
                            }
                            deleting = false
                            filter = nil
                        }.buttonStyle(PaperButton(fill:.redInk,foreground:.paper))
                    } else {
                        Button("Delete…") { deleting = true }.buttonStyle(PaperButton(foreground:.redInk))
                    }
                }
                Spacer()
                if !deleting {
                    cancel
                    Button(ticket.editing == nil ? "Add to table" : "Save changes") {
                        guard let dish = ticket.dish else { warning = ticket.problem ?? "Check the fields."; return }
                        filter = nil
                        query = ""
                        model.place(dish,animate:ticket.editing == nil)
                    }.buttonStyle(PaperButton(fill:.basil,foreground:.paper)).keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    var ledger: some View {
        let rows = plan.dishes.filter { filter == nil || $0.course == filter }
        let searching = !searchTerm.isEmpty
        let matches = rows.filter { $0.result(for:searchTerm) == .matched }
        let unknown = rows.filter { $0.result(for:searchTerm) == .unknown }
        let shown = searching ? matches + unknown : rows
        return VStack(spacing:7) {
            HStack(spacing:8) {
                Text(filter?.title ?? "On the table").font(serif(19))
                Text("· \(quantity(rows.count,"dish"))").foregroundStyle(Color.umber)
                if filter != nil {
                    Button("Show all") { filter = nil }.buttonStyle(.plain).underline()
                }
                Spacer()
                HStack(spacing:0) {
                    Image(systemName:"magnifyingglass").foregroundStyle(Color.umber).padding(.trailing,7)
                    PaperField(label:"Search allergen tags",value:c.isPreview ? .constant(searchTerm) : $query)
                    if searching {
                        Button { query = "" } label:{
                            Image(systemName:"xmark.circle.fill").frame(width:24,height:24)
                        }.buttonStyle(.plain).accessibilityLabel("Clear search")
                    }
                }.frame(width:248)
            }
            Text(searching ? "\(matches.count) matched · \(unknown.count) unknown · \(rows.count - shown.count) other. Missing tags don’t rule out allergens." : "Portions shown against target. Drag dishes between courses or click to edit. Untagged means unknown.")
                .font(type(12)).foregroundStyle(searching ? Color.redInk : Color.umber)
                .frame(maxWidth:.infinity,alignment:.leading)
            if shown.isEmpty {
                Spacer()
                Text(searching ? "No matching tags or untagged dishes" : "There’s room at the table").font(serif(18))
                if !searching {
                    Button("Add a dish") { start(nil,filter ?? .main) }.buttonStyle(PaperButton())
                } else { Text("Ask the cook before choosing a dish.") }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(shown) { d in
                            row(d)
                            Divider().overlay(Color.umber.opacity(0.22))
                        }
                    }.padding(.trailing,8)
                }.id(searchTerm + (filter?.rawValue ?? "") + (plan.dishes.first?.id.uuidString ?? ""))
            }
            HStack {
                Text(copyNote.isEmpty ? summary : copyNote).font(type(13,.bold)).foregroundStyle(Color.basil)
                Spacer()
                Button {
                    let message = plan.message
                    Task {
                        do {
                            try await DM.copy(message)
                            copyNote = "Copied the full lunch update"
                        } catch { copyNote = "Couldn’t copy. Please try again." }
                    }
                } label:{
                    Label(plan.shortage == nil ? "Copy update" : "Copy what’s needed",systemImage:"doc.on.doc")
                }.buttonStyle(PaperButton(fill:.basil,foreground:.paper))
            }
        }
    }
    var summary: String {
        if let gap = plan.shortage { return "Biggest gap · \(gap.course.title) · \(gap.status)" }
        return "All targets covered for " + quantity(plan.guests,"guest")
    }
    func row(_ d: Dish) -> some View {
        HStack(spacing:8) {
            Setting(dish:d).frame(width:34,height:34)
            VStack(alignment:.leading,spacing:1) {
                Text(d.name).font(type(14,.bold))
                Text(d.who).font(type(12)).foregroundStyle(Color.umber)
            }.frame(width:188,alignment:.leading)
            Text(d.course.title).frame(width:78,alignment:.leading)
            Text(quantity(d.portions,"portion")).monospacedDigit().frame(width:103,alignment:.leading)
            Text(d.tags.isEmpty ? "Unknown" : d.tags)
                .foregroundStyle(d.tags.isEmpty ? Color.umber : Color.redInk).font(type(12))
            Spacer(minLength:0)
            Image(systemName:"pencil").foregroundStyle(Color.umber).frame(width:22,height:22)
        }
        .padding(.vertical,9).contentShape(Rectangle())
        .onTapGesture { start(d) }
        .simultaneousGesture(drag(d))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { start(d) }
    }
}
