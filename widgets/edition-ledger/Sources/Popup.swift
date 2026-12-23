import SwiftUI
import DockMagicKit

struct PressButton: ButtonStyle {
    var solid = false
    var danger = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        let ink = danger ? cinnabar : midnightInk
        configuration.label.font(.system(size:12,weight:.semibold))
            .foregroundStyle(solid ? cotton : ink)
            .padding(.horizontal,10).frame(minHeight:29)
            .background {
                RoundedRectangle(cornerRadius:3)
                    .fill(solid ? ink : cotton.opacity(0.72))
                    .shadow(color:.brown.opacity(0.24),radius:0.8,y:1)
                    .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(ink.opacity(0.35)))
            }
            .opacity(enabled ? configuration.isPressed ? 0.63 : 1 : 0.44)
    }
}

struct Ruling: View {
    var body: some View {
        Rectangle().fill(midnightInk.opacity(0.25)).frame(height:1)
    }
}

struct Legend: View {
    let value: String
    init(_ value: String) { self.value = value }
    var body: some View {
        Text(value.uppercased()).tracking(1.1).font(.system(size:10,weight:.bold))
            .foregroundStyle(fadedInk)
    }
}

struct Seal: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius:3).fill(cinnabar)
            ForEach(0..<8,id:\.self) { i in
                Capsule().fill(cotton).frame(width:2,height:8).offset(y:-6.5)
                    .rotationEffect(.degrees(Double(i)*45))
            }
            Circle().fill(cotton).frame(width:4)
        }.frame(width:26,height:26).rotationEffect(.degrees(-5))
    }
}

enum Shelf: String, CaseIterable {
    case records = "Recorded", run = "Numbered", ap = "Proofs", gallery = "At gallery"
}

struct EditionBookPopup: View {
    let c: PopupContext
    @ObservedObject var model = Studio.shared
    @State private var indexing = false
    @State private var shelf = Shelf.records
    @State private var page = 0
    @State private var note = ""
    @State private var confirm = false
    @State private var choosing = false

    var preview: String { c.previewExample ?? "" }
    var phase: Studio.Phase {
        if !c.isPreview { return model.phase }
        return c.previewState == .failed ? .failed : c.previewState == .loading ? .loading : .ready
    }
    var book: Ledger {
        if !c.isPreview { return model.book }
        return c.previewState == .empty || phase != .ready ? Ledger() : Ledger.example(preview)
    }
    var tab: Shelf { preview == "Consignments" ? .gallery : preview == "Proofs" ? .ap : shelf }
    func reset() {
        choosing = false
        confirm = false
        page = 0
        shelf = .records
        indexing = false
        note = ""
    }
    func edit(_ draft: Draft?) {
        guard !c.isPreview else { return }
        reset()
        var next = book
        next.draft = draft
        model.update(next)
    }
    func finish(delete: Bool = false) {
        guard !c.isPreview else { return }
        var next = book
        let movement = next.draft?.kind == .impression && !delete
        do {
            if delete { next.deleteDraftTarget() } else { try next.commit() }
            reset()
            model.update(next,moved:movement)
        } catch { note = error.localizedDescription }
    }
    func binding(_ draft: Draft) -> Binding<Draft> {
        Binding(get:{ model.book.draft ?? draft },set:{ d in
            guard !c.isPreview, model.book.draft != nil else { return }
            var next = model.book
            next.draft = d
            model.update(next)
            note = ""
        })
    }
    var body: some View {
        let ledger = book
        VStack(spacing:12) {
            HStack(spacing:10) {
                Seal()
                Text("Edition Book").font(.custom("Georgia-Bold",size:24))
                Spacer()
                if phase == .ready && ledger.draft == nil && !ledger.editions.isEmpty {
                    Button(indexing ? "Back to print" : "All editions") { indexing.toggle(); note = "" }
                    Button("New edition") { edit(Draft()) }.buttonStyle(PressButton(solid:true))
                }
            }.frame(height:34)
            Ruling()
            if let draft = ledger.draft {
                if confirm {
                    confirmation(draft)
                } else if choosing || preview == "Calendar" {
                    PickerPage(selection:binding(draft).date) { choosing = false }
                } else {
                    Editor(d:binding(draft),edition:ledger.selected,calendar:{ choosing = true },
                           cancel:{ edit(nil) },save:{ finish() },remove:{ confirm = true; note = "" })
                }
            } else if indexing || preview == "All editions" {
                index(ledger)
            } else if let e = ledger.selected {
                summary(e)
                Ruling()
                register(e)
            } else { front }
            if !note.isEmpty {
                Text(note).font(.system(size:13,weight:.semibold)).foregroundStyle(cinnabar).lineLimit(2)
            }
            if !model.warning.isEmpty && !c.isPreview {
                HStack {
                    Text(model.warning).foregroundStyle(cinnabar)
                    Button("Retry save") { model.flush() }
                }
            }
        }
        .padding(.horizontal,28).padding(.vertical,23)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background { CottonSheet().padding(5).background(midnightInk) }
        .buttonStyle(PressButton())
        .font(.system(size:13)).foregroundStyle(midnightInk)
        .environment(\.colorScheme,.light).tint(cinnabar)
        .task { if !c.isPreview { await model.load() } }
    }

    var front: some View {
        VStack(spacing:16) {
            Spacer(minLength:0)
            ProofArt(edition:nil,strip:40).frame(width:350,height:224)
                .padding(14).background { CottonSheet().shadow(color:.brown.opacity(0.35),radius:4,y:3) }
                .rotationEffect(.degrees(-2)).padding(.bottom,6)
            Text(phase == .failed ? "Couldn’t open this book" : phase == .loading ? "Opening your book" : "Your first edition")
                .font(.custom("Georgia",size:27))
            Text(phase == .failed ? "Your saved book is untouched. Try reading it again." : phase == .loading ? "Reading editions and impressions on this Mac." : "Start with the print, its edition size and any artist’s proofs.")
                .foregroundStyle(fadedInk)
            if phase == .ready {
                Button("Add an edition") { edit(Draft()) }.buttonStyle(PressButton(solid:true))
            } else if phase == .failed {
                Button("Read again") { Task { await model.load(retry:true) } }
            }
            Spacer(minLength:0)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }

    func confirmation(_ draft: Draft) -> some View {
        VStack(spacing:20) {
            ProofArt(edition:book.selected,strip:35).frame(width:245,height:168)
            Text(draft.kind == .edition ? "Delete this edition?" : "Delete this record?")
                .font(.custom("Georgia",size:26))
            Text(draft.kind == .edition ? "All impressions and sales for this edition will be removed." : "Its number will return to the drawer with no recorded details.")
            HStack {
                Button("Keep editing") { confirm = false }
                Button("Delete permanently") { finish(delete:true) }.buttonStyle(PressButton(solid:true,danger:true))
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }

    func index(_ ledger: Ledger) -> some View {
        VStack(alignment:.leading,spacing:12) {
            Text("All editions").font(.custom("Georgia",size:24))
            Text("Choose a print to show it on the Dock.").foregroundStyle(fadedInk)
            ScrollView {
                LazyVStack(spacing:8) {
                    ForEach(ledger.editions) { e in
                        Button {
                            var next = ledger
                            next.chosen = e.id
                            reset()
                            model.update(next)
                        } label: {
                            HStack(spacing:15) {
                                ProofArt(edition:e,strip:14).frame(width:88,height:62)
                                VStack(alignment:.leading,spacing:5) {
                                    Text(e.title).font(.custom("Georgia-Bold",size:17))
                                    Text("\(e.technique) · \(e.paper)").foregroundStyle(fadedInk)
                                    Text("\(e.left()) left   ·   \(e.gallery.count) at gallery   ·   \(e.unit) \(Amount.text(e.taken)) taken")
                                        .fontWeight(.medium).foregroundStyle(cinnabar)
                                }
                                Spacer()
                                Image(systemName:e.id == ledger.selected?.id ? "checkmark" : "chevron.right")
                            }.padding(9).background(.brown.opacity(0.06)).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }

    func summary(_ e: Edition) -> some View {
        let details = "\(e.drawer) in drawer   ·   \(e.left()-e.drawer) at gallery   ·   \(e.left(proofs:true))/\(e.proofs) proofs left"
        return HStack(spacing:20) {
            ProofArt(edition:e,event:c.isPreview ? 0 : model.event,strip:35,midway:preview == "Pencilling")
                .padding(11).frame(width:208,height:171)
                .background { CottonSheet().shadow(color:.brown.opacity(0.4),radius:2.5,y:3) }
                .rotationEffect(.degrees(-1.8))
            VStack(alignment:.leading,spacing:7) {
                HStack {
                    Text(e.title).font(.custom("Georgia-Bold",size:e.title.count > 16 ? 17 : 25))
                        .lineLimit(2).minimumScaleFactor(0.82).help(e.title)
                    Spacer()
                    Button("Edit edition") { edit(.details(e)) }
                }
                ScrollView(.horizontal, showsIndicators:false) {
                    Text(e.technique+"   ·   "+e.paper).foregroundStyle(fadedInk)
                        .font(.custom("Georgia-Italic",size:15)).fixedSize().help(e.technique+" · "+e.paper)
                }.frame(height:19)
                HStack(alignment:.firstTextBaseline,spacing:6) {
                    Text(String(e.left())+" left").font(.custom("Georgia-Bold",size:28)).foregroundStyle(cinnabar)
                    Text("of "+String(e.size)+" numbered").fontWeight(.medium)
                }.lineLimit(1).minimumScaleFactor(0.55)
                Text(details)
                    .font(.system(size:12)).lineLimit(2).minimumScaleFactor(0.84)
                Ruling()
                Legend("Sales including proofs")
                Text(e.unit+" "+Amount.text(e.taken)).font(.custom("Georgia-Bold",size:20))
                    .lineLimit(1).minimumScaleFactor(0.55)
            }
        }.frame(height:181)
    }

    func register(_ e: Edition) -> some View {
        let rows = tab == .gallery ? e.gallery : e.entries
        let count = tab == .ap ? e.proofs : tab == .run ? e.size : rows.count
        let start = min(page*5,max(0,count-1))
        let end = min(count,start+5)
        return VStack(spacing:7) {
            HStack(spacing:5) {
                ForEach(Shelf.allCases,id:\.self) { s in
                    Button(s == .gallery ? "At gallery (\(e.gallery.count))" : s.rawValue) { shelf = s; page = 0; note = "" }
                        .buttonStyle(PressButton(solid:tab == s))
                }
                Spacer()
                Button("Record move") { edit(.movement(e,nil)) }.buttonStyle(PressButton(solid:true,danger:true))
            }
            if count == 0 {
                Spacer()
                Text(tab == .ap ? "No artist’s proofs" : tab == .gallery ? "Nothing on consignment" : "All impressions are in the drawer.")
                    .font(.custom("Georgia-Italic",size:19))
                Text(tab == .ap ? "Edit the edition to add proofs." : "Choose Numbered to open an impression or copy its certificate.")
                    .foregroundStyle(fadedInk)
                Spacer()
            } else {
                HStack(spacing:6) {
                    Legend("Number").frame(width:88,alignment:.leading)
                    Legend("Status").frame(width:75,alignment:.leading)
                    Legend("Holder").frame(maxWidth:.infinity,alignment:.leading)
                    Legend("Price").frame(width:106,alignment:.trailing)
                    Legend("Date").frame(width:85,alignment:.trailing)
                    Legend("Copy").frame(width:48)
                }.padding(.top,4)
                ScrollView {
                    VStack(spacing:0) {
                        ForEach(start..<end,id:\.self) { i in
                            let slot = tab == .run || tab == .ap ? Slot(number:i+1,proof:tab == .ap) : rows[i].slot
                            line(e,slot)
                        }
                    }
                }
                HStack(spacing:10) {
                    Text("Open a row to edit").foregroundStyle(fadedInk)
                    Spacer()
                    Button("Previous") { page = max(0,page-1) }.disabled(start == 0)
                    Text("\(start+1)–\(end) of \(count)").monospacedDigit()
                    Button("Next") { if end < count { page += 1 } }.disabled(end == count)
                }.font(.system(size:12))
            }
        }.frame(maxHeight:.infinity)
    }

    func line(_ e: Edition, _ s: Slot) -> some View {
        let row = e.record(s)
        let place = row?.place ?? .drawer
        let holder = row?.who ?? ""
        let money = row?.cents.map { Amount.text(Decimal($0)) } ?? "—"
        return VStack(spacing:0) {
            Ruling()
            HStack(spacing:6) {
                Button { edit(.movement(e,s)) } label: {
                    HStack(spacing:6) {
                        Text(s.label(e).count > 12 ? s.label(e).replacingOccurrences(of:"/",with:"/\n") : s.label(e))
                            .font(.custom("Georgia-BoldItalic",size:s.label(e).count > 10 ? 11 : 14))
                            .lineLimit(2).frame(width:88,alignment:.leading)
                        Text(place.rawValue).foregroundStyle(place == .sold ? cinnabar : midnightInk)
                            .fontWeight(.semibold).frame(width:75,alignment:.leading)
                        Text(holder.isEmpty ? "—" : holder).frame(maxWidth:.infinity,alignment:.leading).help(holder)
                        Text(money).font(.system(size:money.count > 14 ? 10 : 12)).monospacedDigit().frame(width:106,alignment:.trailing).help(money)
                        Text(row?.date.label ?? "—").frame(width:85,alignment:.trailing)
                    }.frame(minHeight:30).contentShape(Rectangle())
                }.buttonStyle(.plain)
                if let cert = e.certificate(s) {
                    Button {
                        Task {
                            do { try await DM.copy(cert); note = "Certificate copied for "+s.label(e) }
                            catch { note = "Couldn’t copy the certificate. Try again." }
                        }
                    } label: {
                        Image(systemName:"doc.on.doc").font(.system(size:14,weight:.medium))
                            .foregroundStyle(cinnabar).frame(width:48,height:28).contentShape(Rectangle())
                    }.buttonStyle(.plain).help("Copy certificate for "+s.label(e)).accessibilityLabel("Copy certificate for "+s.label(e))
                } else { Text("—").frame(width:48) }
            }.font(.system(size:12)).lineLimit(1).minimumScaleFactor(0.82)
        }
    }
}
