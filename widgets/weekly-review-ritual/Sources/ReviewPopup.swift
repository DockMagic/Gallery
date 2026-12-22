import SwiftUI
import DockMagicKit

enum Screen: Equatable {
    case write, issues, read
}

struct Leaf: ViewModifier {
    let angle: Double
    let shift: CGFloat
    func body(content: Content) -> some View {
        content.rotation3DEffect(.degrees(angle), axis: (0,1,0), anchor: .leading, perspective: 0.35)
            .offset(x: shift).opacity(angle == 0 ? 1 : 0)
    }
}
extension AnyTransition {
    static func turn(_ forward: Bool) -> Self {
        let back = AnyTransition.modifier(active: Leaf(angle: -48, shift: -12), identity: Leaf(angle: 0, shift: 0))
        let front = AnyTransition.modifier(active: Leaf(angle: 15, shift: 38), identity: Leaf(angle: 0, shift: 0))
        return .asymmetric(insertion: forward ? front : back, removal: forward ? back : front)
    }
}

struct ReviewPopup: View {
    let c: PopupContext
    @ObservedObject var store = ReviewStore.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var screen: Screen?
    @State var selected: Int?
    @State private var forward = true
    @State var chartEnd: Int?
    @State var spread = 0
    @FocusState private var focus: Int?

    var sample: Bool { c.isPreview }
    var current: Int { sample ? 1327 : store.current }
    var key: Int { selected ?? current }
    var book: Journal {
        if !sample { return store.book }
        if c.previewState == .empty || c.previewExample == "Empty archive" { return Journal() }
        var result = Journal()
        let wins = ["Sent the first draft to the team.\nMade time for two long walks.",
                    "Found a better way to start the day", "Finished the field guide",
                    "Held our first open studio", "Built a reading habit", "Planted a window garden",
                    "Taught a workshop", "Made the deadline"]
        for (i, score) in [4,3,5,4,2,3,3,2].enumerated() {
            result.entries[current-i] = Entry(wins: wins[i], problems: "Too many meetings in the mornings.",
                lesson: "Protect the first hour of the day.", energy: score,
                goals: ["Ship draft", "Plan the workshop", "Book a day off"], page: 0, finished: i > 0)
        }
        return result
    }
    var entry: Entry { book.entries[key] ?? Entry() }
    var page: Int {
        if sample && c.previewExample == "Problems" { return 1 }
        if sample && c.previewExample == "Lessons" { return 2 }
        if sample && c.previewExample == "Energy" { return 3 }
        if sample && c.previewExample == "Priorities" { return 4 }
        return entry.page
    }
    var view: Screen {
        if sample && ["Issues","Empty archive"].contains(c.previewExample ?? "") { return .issues }
        if sample && c.previewExample == "Reader" { return .read }
        return screen ?? (entry.finished ? .read : .write)
    }
    var s: CGFloat { min(c.size.width/524, c.size.height/492) }
    var failed: Bool { sample ? c.previewState == .failed : store.loadError }
    var loading: Bool { sample ? c.previewState == .loading : !store.ready }
    var bell: Bool { sample || store.bell }
    var transition: AnyTransition { reduce ? .opacity : .turn(forward) }

    var body: some View {
        VStack(spacing: 0) {
            masthead
            Rectangle().fill(ink).frame(height: 2)
            Group {
                if failed || loading { waiting }
                else {
                    switch view {
                    case .write: editor
                    case .issues: archive
                    case .read: reader
                    }
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 28*s).padding(.bottom, 22*s).padding(.top, 4*s)
        .frame(width: c.size.width, height: c.size.height)
        .background(paper).foregroundStyle(ink).tint(tomato)
        .environment(\.colorScheme, .light).buttonStyle(.plain)
        .task { if !sample { await store.load() } }
    }

    var masthead: some View {
        HStack(spacing: 15*s) {
            HStack(spacing: 0) {
                Text("Week Review")
                Text(".").foregroundStyle(tomato)
            }.font(headline(27*s)).tracking(-1.45*s).fixedSize()
            Spacer(minLength: 4)
            if !failed && !loading {
                Button {
                    let home = view == .issues || key != current
                    selected = nil
                    screen = home ? nil : .issues
                    spread = 0
                    chartEnd = nil
                } label: {
                    let home = view == .issues || key != current
                    Label(home ? "This week" : "Issues", systemImage: home ? "calendar" : "books.vertical")
                        .frame(height: 32*s).contentShape(Rectangle())
                }.keyboardShortcut("i", modifiers: [.command, .shift])
                Rectangle().fill(ink.opacity(0.2)).frame(width: 1,height: 17*s)
                Button { store.setReminder(!bell) } label: {
                    HStack(spacing: 6*s) {
                        Image(systemName: bell ? "bell.fill" : "bell.slash")
                            .foregroundStyle(bell ? tomato : graphite)
                        Text(store.cancelError ? "Retry cancel" : bell ? "Friday 4 PM" : "Reminder off")
                    }.frame(height: 32*s).contentShape(Rectangle())
                }.disabled(store.adjusting)
                .help(bell ? "Turn off Friday reminders" : "Enable Friday reminders at 4 PM. Allow notifications first.")
            }
        }.font(.system(size: 12*s, weight: .semibold)).lineLimit(1).frame(height: 60*s)
    }
    var waiting: some View {
        VStack(spacing: 14*s) {
            Woodcut(seed: 1).frame(height: 136*s)
            Text(failed ? "Couldn’t open your reviews" : "Opening your journal").font(headline(25*s))
            if failed {
                Text("Your saved weeks have been left untouched.").foregroundStyle(graphite)
                action("Try again", "arrow.clockwise") { Task { await store.load() } }
            }
        }
    }
    func action(_ text: String, _ icon: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            HStack(spacing: 12*s) {
                Text(text)
                Image(systemName: icon)
            }.font(.system(size: 14*s,weight: .bold)).foregroundStyle(.white)
                .padding(.horizontal, 21*s).frame(height: 40*s)
                .background(tomato, in: RoundedRectangle(cornerRadius: 7*s))
        }
    }
    func kicker(_ text: String) -> some View {
        Text(text.uppercased()).tracking(1.45*s).font(.system(size: max(11,11*s), weight: .bold))
    }
    func binding(_ path: WritableKeyPath<Entry,String>) -> Binding<String> {
        let id = key
        return Binding(get: { book.entries[id]?[keyPath: path] ?? "" },
                       set: { value in store.edit(id) { $0[keyPath: path] = value } })
    }
    func flipIssues(to start: Int) {
        forward = start > spread
        withAnimation(reduce ? .easeOut(duration: 0.12) : .easeInOut(duration: 0.36)) {
            spread = start
        }
    }
    func move(_ delta: Int) {
        let next = page + delta
        forward = delta > 0
        focus = nil
        withAnimation(reduce ? .easeOut(duration: 0.12) : .easeInOut(duration: 0.36)) {
            if next > 4 {
                store.edit(key) { $0.finished = true }
                screen = .read
            } else if next >= 0 {
                store.edit(key) { $0.page = next }
            }
        }
    }
    var editor: some View {
        VStack(spacing: 0) {
            HStack {
                kicker(Week().stamp(key)).foregroundStyle(graphite)
                Spacer()
                Text("\(page+1) of 5").font(.system(size: 12*s,weight: .semibold)).monospacedDigit()
                HStack(spacing: 4*s) {
                    ForEach(0..<5) { i in
                        Capsule().fill(i <= page ? tomato : ink.opacity(0.15)).frame(width: 17*s, height: 3*s)
                    }
                }.padding(.leading, 5*s)
            }.frame(height: 44*s)
            ZStack {
                pageBody(page).id(page).transition(transition)
            }.clipped()
            HStack(spacing: 14*s) {
                if page > 0 || key != current {
                    Button {
                        if page == 0 { screen = .issues }
                        else { move(-1) }
                    } label: {
                        Label(page == 0 ? "Issues" : "Back", systemImage: "arrow.left")
                            .frame(height: 34*s).contentShape(Rectangle())
                    }.keyboardShortcut("[", modifiers: .command)
                }
                Spacer(minLength: 0)
                saveStatus
                action(page == 4 ? "Finish" : "Next",page == 4 ? "checkmark" : "arrow.right") { move(1) }
                    .keyboardShortcut(.return, modifiers: .command)
            }.font(.system(size: 14*s,weight: .medium)).padding(.top, 20*s)
        }
    }
    @ViewBuilder var saveStatus: some View {
        if store.saveError && !sample {
            Button("Unsaved · Retry") { store.save() }.foregroundStyle(tomato)
        } else {
            HStack(spacing: 5*s) {
                Image(systemName: entry.content ? "checkmark.circle" : "square.and.pencil")
                Text(entry.content ? (store.saving ? "Saving" : "Saved") : "Saves as you type")
            }.font(.system(size: 12*s)).foregroundStyle(graphite)
        }
    }
    func pageBody(_ p: Int) -> some View {
        let category = ["Wins", "Problems", "Lessons", "Energy", "Priorities"][p]
        let first = ["What went","What got in","What did","How was","What comes"][p]
        let second = ["well?", "the way?", "you learn?", "your energy?", "first next week?"][p]
        let fontSize = (p == 4 ? 32.0 : p == 3 ? 37.0 : 42.0)*s
        return VStack(spacing: 15*s) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 9*s) {
                    kicker(category).foregroundStyle(tomato)
                    VStack(alignment: .leading, spacing: -3*s) {
                        Text(first).font(headline(fontSize)).tracking(-1.5*s)
                        Text(second).font(.custom("Georgia-Italic",size: fontSize+2*s)).tracking(-1.1*s)
                    }.lineLimit(1).fixedSize()
                }
                Spacer(minLength: 6)
                Woodcut(seed: [1,19,27,11,4][p]).frame(width: 184*s, height: 132*s)
            }.frame(height: 146*s)
            if p < 3 {
                let path = [\Entry.wins, \.problems, \.lesson][p]
                let prompt = ["A win, big or small…", "A challenge or a sticking point…", "Something to remember…"][p]
                ZStack(alignment: .topLeading) {
                    TextEditor(text: binding(path)).scrollContentBackground(.hidden)
                        .focused($focus, equals: p)
                        .padding(.horizontal, 12*s).padding(.vertical, 15*s)
                        .accessibilityLabel(category)
                    if entry[keyPath: path].isEmpty {
                        Text(prompt).foregroundStyle(graphite).padding(.leading,12*s+5).padding(.top,15*s)
                            .allowsHitTesting(false)
                    }
                }.font(headline(18*s, bold: false)).lineSpacing(5*s)
                    .background(field(p))
            } else if p == 3 {
                energyChoices
            } else {
                VStack(spacing: 9*s) {
                    ForEach(0..<3) { i in
                        HStack(spacing: 12*s) {
                            Text("0\(i+1)").font(headline(17*s)).foregroundStyle(tomato)
                            TextField(["First priority · shown on the Dock","Second priority","Third priority"][i],
                                      text: binding(\Entry.goals[i]))
                                .textFieldStyle(.plain).font(headline(16*s,bold: false))
                                .focused($focus, equals: i+4)
                                .onSubmit { if i < 2 { focus = i+5 } else { move(1) } }
                            if i == 0 { Image(systemName: "flag.fill").foregroundStyle(tomato).help("Shown on the Dock") }
                        }.padding(.horizontal, 14*s).frame(maxHeight: .infinity).background(field(i+4))
                    }
                }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    func field(_ id: Int) -> some View {
        RoundedRectangle(cornerRadius: 7*s).fill(.white.opacity(0.72))
            .overlay(RoundedRectangle(cornerRadius: 7*s).strokeBorder(focus == id ? tomato : ink.opacity(0.2)))
    }
    var energyChoices: some View {
        VStack(spacing: 12*s) {
            HStack(spacing: 10*s) {
                ForEach(1...5, id: \.self) { i in
                    let chosen = entry.energy == i
                    Button {
                        withAnimation(reduce ? nil : .easeOut(duration: 0.18)) { store.edit(key) { $0.energy = i } }
                    } label: {
                        Text("\(i)").font(headline(30*s)).frame(maxWidth: .infinity).frame(height: 70*s)
                            .foregroundStyle(chosen ? .white : ink)
                            .background(chosen ? tomato : Color.white, in: RoundedRectangle(cornerRadius: 7*s))
                            .overlay(RoundedRectangle(cornerRadius: 7*s).strokeBorder(ink.opacity(0.14)))
                    }.accessibilityValue(chosen ? "Selected" : "")
                }
            }
            HStack { Text("Drained"); Spacer(); Text("Energized") }
                .foregroundStyle(graphite).font(.system(size: 14*s))
        }.frame(maxHeight: .infinity)
    }
}
