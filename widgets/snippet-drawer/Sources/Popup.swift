import SwiftUI
import DockMagicKit

struct GoldButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 14).frame(height: 33)
            .background(wash(0xffe1a0,0xe6b66e), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.cream.opacity(0.55)))
            .brightness(configuration.isPressed ? -0.14 : 0)
    }
}

struct CabinetPopup: View {
    let c: PopupContext
    @ObservedObject private var store = DrawerStore.shared
    @State private var session = UUID()
    @State private var query = ""
    @State private var selection: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduce
    var display: Presentation { Presentation(store, c.isPreview, c.previewState, c.previewExample) }
    var body: some View {
        let book = display.book
        let event = store.copied
        let closeID = event?.source == .popup(session) ? event?.id : nil
        let empty = book.items.isEmpty
        let writing = book.draft != nil
        let title = writing ? (book.items.contains { $0.id == book.draft?.id } ? "Edit drawer" : "New drawer") : "Snippet Drawers"
        VStack(spacing: 12) {
            HStack(spacing: 9) {
                Sprig().frame(width: 30, height: 30)
                Text(title).font(.custom("Baskerville-SemiBold", size: c.size.width < 460 ? 22 : 26)).lineLimit(1)
                Spacer(minLength: 2)
                if !empty && !writing {
                    Button { store.update { $0.draft = Drawer() } } label: {
                        Label(c.size.width < 460 ? "New" : "New drawer", systemImage: "plus")
                    }.buttonStyle(GoldButton()).keyboardShortcut("n")
                }
            }.frame(height: 34)
            if store.saveFailed && !c.isPreview {
                HStack {
                    Text("Changes aren’t saved. Check storage space.")
                    Spacer()
                    Button("Retry") { store.save() }
                }.font(.system(size: 12)).foregroundStyle(Color.gold)
            }
            if let d = book.draft {
                DrawerEditor(book: book, initial: d, store: store) {
                    query = ""
                    selection = d.id
                }.id(d.id)
            } else if empty {
                welcome
            } else {
                browser(book)
            }
        }
        .foregroundStyle(Color.cream)
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Walnut(seed: 24, dark: true))
        .task(id: closeID) {
            guard closeID != nil, !c.isPreview else { return }
            if !reduce {
                do { try await Task.sleep(for: .seconds(CopyPose.duration + 0.04)) }
                catch { return }
            }
            if !Task.isCancelled && store.book.draft == nil { DM.closePopup() }
        }
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.gold.opacity(0.42)).padding(6).allowsHitTesting(false))
    }

    var welcome: some View {
        let state = display.phase
        return VStack(spacing: 14) {
            LittleCabinet()
            Text(state == .loading ? "Opening your cabinet" : state == .failed ? "Couldn’t open your cabinet" : "Your first drawer")
                .font(.custom("Baskerville-SemiBold", size: 25))
            if state == .ready {
                Text("Save a reply, a link or a few lines.\nYour first drawer becomes your Dock favourite.")
                    .multilineTextAlignment(.center).font(.system(size: 14))
                Button { store.update { $0.draft = Drawer() } } label: {
                    Label("Add a drawer", systemImage: "plus")
                }.buttonStyle(GoldButton()).keyboardShortcut("n")
            } else if state == .failed {
                Text("Your saved drawers are untouched.").font(.system(size: 14))
                Button("Try again") { Task { await store.load() } }.buttonStyle(GoldButton())
            } else {
                Text("Reading the drawers saved on this Mac.").font(.system(size: 14))
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    func browser(_ book: Cabinet) -> some View {
        let q = c.isPreview && c.previewExample == "No matches" ? "Directions" : query
        let grid = DrawerGrid(shelves: book.shelves(q), columns: c.size.width >= 524 ? 3 : 2)
        let current = grid.shelves.lazy.compactMap { $0.drawers.first { $0.id == selection } }.first
            ?? grid.shelves.first?.drawers.first
        return VStack(spacing: 10) {
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass").foregroundStyle(Color.gold)
                ZStack(alignment: .leading) {
                    if c.isPreview || query.isEmpty {
                        Text(q.isEmpty ? "Search titles, groups or text" : q)
                            .foregroundStyle(Color.cream.opacity(0.75))
                            .padding(.leading, 5).allowsHitTesting(false)
                    }
                    if !c.isPreview {
                        CabinetSearch(query: $query, active: c.isKey) { x, y in
                            selection = grid.move(current?.id, dx: x, dy: y)
                        } submit: {
                            if let current { store.copy(current, from: .popup(session)) }
                        }.frame(height: 22)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !q.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").frame(width: 24, height: 24)
                    }.buttonStyle(.plain).accessibilityLabel("Clear search")
                }
            }
            .font(.system(size: 14))
            .padding(.horizontal, 11).frame(height: 36)
            .background(Color.recess, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.gold.opacity(0.42)))
            .onChange(of: query) { _, _ in selection = nil }
            if let current {
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(spacing: 12) {
                            ForEach(grid.shelves) { shelf in
                                shelfView(shelf, grid.columns, current.id, book.favourite?.id)
                            }
                        }.padding(.horizontal, 3).padding(.vertical, 4)
                    }
                    .onChange(of: current.id, initial: true) { _, id in
                        withAnimation(reduce ? nil : .easeOut(duration: 0.16)) {
                            reader.scrollTo(id)
                        }
                    }
                }
                HStack(spacing: 10) {
                    Image(systemName: "doc.on.doc").foregroundStyle(Color.gold)
                    Text(verbatim: !c.isPreview && store.feedback == "Copy failed" ? "Couldn’t copy. Try again." : current.text)
                        .font(.system(size: 13)).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                    Text("↑ ↓ ← →  Move\n↩  Copy").font(.system(size: 12, weight: .medium))
                        .multilineTextAlignment(.trailing).foregroundStyle(Color.gold)
                }
                .padding(.horizontal, 12).frame(height: 50)
                .background(Color.recess.opacity(0.85), in: RoundedRectangle(cornerRadius: 8))
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "magnifyingglass").font(.system(size: 32)).foregroundStyle(Color.gold)
                    Text("No matching drawers").font(.custom("Baskerville-SemiBold", size: 24))
                    Button("Clear search") { query = "" }.buttonStyle(GoldButton())
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    func shelfView(_ shelf: Shelf, _ columns: Int, _ current: UUID, _ star: UUID?) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Text(verbatim: shelf.id.uppercased()).tracking(1.65)
                    .font(.system(size: 12, weight: .semibold, design: .serif)).lineLimit(1)
                    .layoutPriority(1)
                Rectangle().fill(Color.gold.opacity(0.36)).frame(height: 1)
                Image(systemName: "diamond.fill").font(.system(size: 10))
            }.foregroundStyle(Color.gold).frame(height: 18)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 6) {
                ForEach(shelf.drawers) { d in
                    DrawerButton(drawer: d, favourite: star == d.id, selected: current == d.id,
                                 height: columns == 3 ? (c.size.height - 262) / 2 : (c.size.height - 234) / 2,
                                 trigger: store.copied?.trigger(.popup(session), drawer: d.id),
                                 preview: c.isPreview && c.previewExample == "Copying" && current == d.id,
                                 copy: {
                                     selection = d.id
                                     store.copy(d, from: .popup(session))
                                 },
                                 edit: { store.update { $0.draft = d } },
                                 choose: { store.update { $0.star = d.id } })
                        .id(d.id)
                }
            }
        }
    }
}

struct DrawerButton: View {
    let drawer: Drawer
    let favourite: Bool
    let selected: Bool
    let height: CGFloat
    let trigger: UUID?
    let preview: Bool
    let copy: () -> Void
    let edit: () -> Void
    let choose: () -> Void
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        GeometryReader { geo in
            let frontHeight = geo.size.height
            ZStack(alignment: .bottom) {
                Button(action: copy) {
                    VStack(spacing: 0) {
                        Tag(title: drawer.title, size: 21)
                            .frame(height: max(27, frontHeight * 0.41)).padding(.top, max(3, frontHeight * 0.24 - 11))
                        Spacer(minLength: 0)
                        Pull().frame(width: 66, height: 21)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 11)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(DrawerFront(seed: Int(drawer.id.uuid.0), selected: selected))
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Copy " + drawer.title)
                    .help(drawer.title + "\n" + drawer.text)
                HStack {
                    Button(action: choose) {
                        Image(systemName: favourite ? "star.fill" : "star")
                            .foregroundStyle(favourite ? Color(wood: 0xffd16c) : Color.cream.opacity(0.8))
                            .frame(width: 29, height: 29).contentShape(Rectangle())
                    }
                    .help(favourite ? "Dock favourite" : "Make Dock favourite")
                    .accessibilityLabel(favourite ? "Dock favourite" : "Make Dock favourite")
                    Spacer()
                    Button(action: edit) {
                        Image(systemName: "pencil").foregroundStyle(Color.cream.opacity(0.9))
                            .frame(width: 29, height: 29).contentShape(Rectangle())
                    }.help("Edit drawer").accessibilityLabel("Edit " + drawer.title)
                }
                .font(.system(size: 15, weight: .medium)).buttonStyle(.plain)
                .padding(.horizontal, 8).padding(.bottom, max(0, (frontHeight - 58) * 0.165))
            }
        }
        .modifier(CopyMotion(trigger: trigger, preview: preview))
        .frame(height: height)
        .brightness(hovered ? 0.065 : 0)
        .offset(y: hovered && !reduce ? -2 : 0)
        .shadow(color: .black.opacity(0.8), radius: hovered ? 2 : 1, y: hovered ? 3 : 1)
        .animation(reduce ? nil : .easeOut(duration: 0.16), value: hovered)
        .onHover { hovered = $0 }
    }
}

struct LittleCabinet: View {
    var body: some View {
        VStack(spacing: 0) {
            rail.frame(width: 192, height: 8)
            rail.frame(width: 182, height: 5)
            VStack(spacing: 2) {
                ForEach(0..<2) { row in
                    HStack(spacing: 2) {
                        ForEach(0..<3) { col in
                            DrawerFront(seed: row * 3 + col)
                                .overlay {
                                    VStack(spacing: 3) {
                                        RoundedRectangle(cornerRadius: 2).fill(brass)
                                            .frame(width: 36, height: 12)
                                            .overlay(Rectangle().fill(tagPaper).frame(width: 26, height: 8))
                                        Pull().frame(width: 25, height: 9)
                                    }
                                }
                        }
                    }
                }
            }.frame(width: 166, height: 80).padding(4).background(Color.recess)
            rail.frame(width: 184, height: 7)
            rail.frame(width: 192, height: 6)
            HStack {
                rail.frame(width: 20, height: 7)
                Spacer()
                rail.frame(width: 20, height: 7)
            }.frame(width: 166)
        }
        .padding(.bottom, 6).compositingGroup()
        .shadow(color: .black.opacity(0.65), radius: 6, y: 5)
    }
    var rail: some View { RoundedRectangle(cornerRadius: 2).fill(wash(0xca8149,0x814323,0x4b2310)) }
}
