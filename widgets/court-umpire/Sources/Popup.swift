import SwiftUI
import DockMagicKit

struct KeyStyle: ButtonStyle {
    var gold = false
    var danger = false
    var height: CGFloat = 34
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let down = configuration.isPressed
        let palette: [Color] = gold ? [.sun, .brass] : danger ? [Color(red: 0.68, green: 0.25, blue: 0.14), Color(red: 0.48, green: 0.12, blue: 0.09)] : [.leaf, .timber]
        return configuration.label.font(.system(size: 13, weight: .bold))
            .foregroundStyle(gold ? Color.well : Color.parchment)
            .padding(.horizontal, 12).frame(height: height)
            .background {
                shape.fill(LinearGradient(colors: palette, startPoint: .top, endPoint: .bottom))
                    .overlay { shape.strokeBorder(Color.parchment.opacity(0.4), lineWidth: 1) }
                    .shadow(color: .black.opacity(0.6), radius: down ? 0 : 1, y: down ? 0 : 2)
            }.contentShape(shape).offset(y: down ? 1 : 0)
    }
}

extension View {
    func engraving(_ size: CGFloat = 11) -> some View {
        font(.system(size: size, weight: .bold, design: .rounded)).tracking(1.0).foregroundStyle(Color.mintInk)
    }
    func recess() -> some View {
        background {
            RoundedRectangle(cornerRadius: 9).fill(Color.well.opacity(0.79))
                .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.white.opacity(0.16)) }
        }
    }
}

struct PopupBoard: View {
    let match: Match
    let give: (Side) -> Void
    var body: some View {
        let score = match.score
        let done = score.winner != nil
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("TEAM").padding(.leading, done ? 0 : 32)
                Spacer(minLength: 0)
                Text("SETS").frame(width: 44)
                Text(done ? "LAST SET" : "GAMES").frame(width: done ? 68 : 58)
                if !done { Text("POINTS").frame(width: 78) }
                Color.clear.frame(width: 44, height: 1)
            }.engraving().frame(height: 24)
            HStack(spacing: 10) {
                if !done { ServeRail(side: score.server, span: 88, diameter: 20).frame(width: 22) }
                VStack(spacing: 0) {
                    ForEach(Side.allCases, id: \.self) { side in
                        let name = match.setup.name(side)
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(name).font(.system(size: 21, weight: .bold, design: .serif))
                                    .lineLimit(2).minimumScaleFactor(0.66).help(name)
                                Text(done ? (score.winner == side ? "Winner" : "Runner-up") :
                                        (score.server == side ? "Serving" : "Receiving"))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle((done ? score.winner : score.server) == side ? Color.sun : Color.mintInk)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            FlipCard(value: String(score.sets[side]), font: 30, gold: true).frame(width: 44, height: 58)
                            FlipCard(value: String(done ? (score.completed.last?.games[side] ?? 0) : score.games[side]), font: 35)
                                .frame(width: 58, height: 64)
                            if !done {
                                FlipCard(value: score.card(side), font: 44).frame(width: 78, height: 74)
                                Button { give(side) } label: {
                                    Image(systemName: "plus").font(.system(size: 21, weight: .bold))
                                        .frame(width: 20, height: 20)
                                }.buttonStyle(KeyStyle(gold: true, height: 46))
                                    .accessibilityLabel("Point for " + name).help("Point for " + name)
                            } else {
                                Group {
                                    if score.winner == side { Image(systemName: "trophy.fill").font(.title).foregroundStyle(Color.sun) }
                                    else { Color.clear }
                                }.frame(width: 44, height: 44)
                            }
                        }.frame(height: 88)
                    }
                }
            }
        }.padding(10).recess()
    }
}

struct CourtUmpirePopup: View {
    let c: PopupContext
    @ObservedObject private var model = CourtStore.shared
    @State private var history = false
    @State private var deleting: UUID?
    @State private var warning: String?
    @State private var editing = false
    @State private var clearing = false

    private var showingHistory: Bool { history || (c.isPreview && (c.previewExample == "History" || c.previewExample == "No results")) }
    var body: some View {
        ZStack {
            Timber(large: true)
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    CourtMark().frame(width: 48, height: 27)
                    Text("Court Umpire").font(.system(size: 25, weight: .bold, design: .serif))
                    Spacer()
                    if case .board = CourtFace.face(model, preview: c.isPreview, state: c.previewState, example: c.previewExample) {
                        Button {
                            history.toggle()
                            warning = nil
                            clearing = false
                            deleting = nil
                            editing = false
                        } label: {
                            Label(showingHistory ? "Board" : "History", systemImage: showingHistory ? "arrow.left" : "clock.arrow.circlepath")
                        }.buttonStyle(KeyStyle())
                    }
                }
                switch CourtFace.face(model, preview: c.isPreview, state: c.previewState, example: c.previewExample) {
                case .loading: notice("Opening the scorebook", "Reading your matches on this Mac.")
                case .failed:
                    notice("Scorebook unavailable", "Your saved matches are untouched. Try reading them again.")
                    Button("Try again") { Task { await model.load() } }.buttonStyle(KeyStyle(gold: true))
                case .board(let book):
                    if clearing {
                        notice("Clear the new match?", "The team names and rule choices in this draft will be removed.")
                        HStack {
                            Button("Keep draft") { clearing = false }.buttonStyle(KeyStyle())
                            Button("Clear draft") {
                                model.update { $0.draft = nil }
                                warning = nil
                                clearing = false
                            }.buttonStyle(KeyStyle(danger: true))
                        }
                    } else if let id = deleting, let m = book.find(id) {
                        notice("Delete this match?", m.setup.a + " vs " + m.setup.b + "\nThe score and all its points will be removed.")
                        HStack {
                            Button("Keep match") { deleting = nil }.buttonStyle(KeyStyle())
                            Button("Delete match") {
                                model.update { $0.remove(id) }
                                deleting = nil
                            }.buttonStyle(KeyStyle(danger: true))
                        }
                    } else if showingHistory && !editing {
                        archive(book)
                    } else if let form = book.draft {
                        setup(form, book)
                    } else if let m = book.live ?? book.final {
                        board(m)
                    } else {
                        setup(Draft(), book)
                    }
                }
            }.padding(24)
            if !c.isPreview && (model.unsaved || model.full) {
                VStack(spacing: 10) {
                    Text(model.full ? "Scorebook full. This change didn’t fit." : "Changes are on screen but haven’t been saved.")
                        .font(.headline)
                    Button(model.full ? "Manage history" : "Retry save") {
                        if model.full { model.full = false; history = true; editing = false }
                        else { model.flush() }
                    }.buttonStyle(KeyStyle(gold: true))
                }.padding(16).background(Color.well, in: RoundedRectangle(cornerRadius: 9)).padding(20)
            }
        }.foregroundStyle(Color.parchment).frame(width: c.size.width, height: c.size.height)
    }

    func notice(_ title: String, _ detail: String) -> some View {
        VStack(spacing: 18) {
            CourtMark().frame(width: 140, height: 70)
            Text(title).font(.system(size: 21, weight: .bold, design: .serif))
            Text(detail).multilineTextAlignment(.center).lineLimit(4).font(.system(size: 14)).foregroundStyle(Color.mintInk)
        }.padding(20).frame(maxWidth: .infinity, maxHeight: .infinity).recess()
    }

    func begin(_ m: Match) {
        model.update { $0.draft = Draft(target: m.id, setup: m.setup) }
        editing = true
        warning = nil
    }
    func board(_ m: Match) -> some View {
        let score = m.score
        let done = score.winner != nil
        return VStack(spacing: 10) {
            HStack {
                Text(done ? "Final  ·  " + CourtDate.day(m.updated) : "Set \(score.completed.count + 1)  ·  " + score.situation)
                    .font(.system(size: 17, weight: .bold, design: .serif)).lineLimit(1)
                Spacer()
                Text(score.breaker ? "First to 7, win by 2" : score.deuce && score.golden ? "Next point wins" : score.golden ? "Golden point" : "Advantage rules").font(.system(size: 12, weight: .medium))
            }.foregroundStyle(Color.sun)
            PopupBoard(match: m) { side in model.update { $0.point(side) } }
            HStack {
                if score.completed.isEmpty {
                    Text(score.breaker ? "First to 7 points, win by 2" : "Best of 3 sets  ·  Tiebreak at 6–6")
                } else {
                    Text("Sets").engraving()
                    Text(m.results).monospacedDigit().lineLimit(2)
                }
                Spacer()
                Button("Edit") { begin(m) }.buttonStyle(KeyStyle(height: 28))
            }.font(.system(size: 14, weight: .semibold))
            Spacer(minLength: 0)
            HStack {
                Button { model.update { $0.undo(m.id) } } label: {
                    Label("Undo point", systemImage: "arrow.uturn.backward")
                }.buttonStyle(KeyStyle(gold: !done, height: 37)).keyboardShortcut("z", modifiers: .command)
                    .disabled(m.plays.isEmpty).opacity(m.plays.isEmpty ? 0.52 : 1)
                Spacer()
                if done {
                    Button("New match") { model.update { $0.prepareRematch() } }.buttonStyle(KeyStyle(gold: true, height: 37))
                } else {
                    Button("Discard match") { deleting = m.id }.buttonStyle(KeyStyle(height: 37))
                }
            }
        }
    }

    func revise(_ form: Draft, _ change: (inout Setup) -> Void) {
        var copy = model.book.draft ?? form
        change(&copy.setup)
        warning = nil
        model.update { $0.draft = copy }
    }
    func setup(_ form: Draft, _ book: Book) -> some View {
        let edit = form.target != nil
        let data = form.setup
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(edit ? "Edit match" : "New match").font(.system(size: 20, weight: .bold, design: .serif))
                if !edit && book.draft != nil {
                    Button("Clear") { clearing = true }.buttonStyle(KeyStyle(height: 24))
                }
                Spacer()
                Text("FIRST SERVE").engraving()
            }
            VStack(spacing: 10) {
                ForEach(Side.allCases, id: \.self) { side in
                    HStack(spacing: 10) {
                        Text("Team " + side.rawValue).font(.system(size: 14, weight: .bold))
                        TextField("", text: Binding(get: { data.name(side) }, set: { input in
                            revise(form) { if side == .left { $0.a = input } else { $0.b = input } }
                        }), prompt: Text("Team name").foregroundColor(Color.timber.opacity(0.65)))
                            .textFieldStyle(.plain).font(.system(size: 17, weight: .semibold, design: .serif))
                            .foregroundStyle(Color.well).tint(Color.timber).padding(.horizontal, 10)
                            .frame(height: 39).background(Color.parchment, in: RoundedRectangle(cornerRadius: 5))
                            .colorScheme(.light).accessibilityLabel("Team " + side.rawValue + " name")
                        Button { revise(form) { $0.first = side } } label: {
                            Color.clear.frame(width: 40, height: 25)
                        }.buttonStyle(KeyStyle(height: 39)).accessibilityLabel("Team " + side.rawValue + " serves first")
                            .accessibilityValue(data.first == side ? "Selected" : "Not selected")
                    }
                }
            }.overlay(alignment: .trailing) {
                ServeRail(side: data.first, span: 49, diameter: 23)
                    .frame(width: 64).allowsHitTesting(false)
            }.padding(12).recess()
            Text("AT DEUCE").engraving()
            HStack(spacing: 8) {
                ForEach([false, true], id: \.self) { golden in
                    Button { revise(form) { $0.golden = golden } } label: {
                        HStack {
                            if golden == data.golden { Image(systemName: "checkmark") }
                            Text(golden ? "Golden point" : "Advantage")
                        }.frame(maxWidth: .infinity)
                    }.buttonStyle(KeyStyle(gold: golden == data.golden, height: 37))
                }
            }
            Text(warning ?? (data.golden ? "One point decides the game at 40–40." : "Win two points in a row from 40–40."))
                .font(.system(size: 13, weight: .medium)).foregroundStyle(warning == nil ? Color.mintInk : Color.sun)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack {
                if edit {
                    Button("Cancel") { model.update { $0.draft = nil }; editing = false; warning = nil }.buttonStyle(KeyStyle())
                } else {
                    Text("Best of 3 sets\nTiebreak at 6–6").font(.system(size: 13, weight: .semibold))
                }
                Spacer()
                Button {
                    var reason: String?
                    let saved = model.update { reason = $0.commit(form) }
                    warning = reason
                    if saved && reason == nil { editing = false }
                } label: {
                    Text(edit ? "Save changes" : "Start match").frame(width: 140)
                }.buttonStyle(KeyStyle(gold: true, height: 42)).keyboardShortcut(.defaultAction)
            }
        }
    }

    @ViewBuilder func archive(_ book: Book) -> some View {
        if book.history.isEmpty {
            notice("No finished matches", "When a team wins two sets, the result will appear here.")
        } else {
            HStack {
                Text("Results").font(.system(size: 20, weight: .bold, design: .serif))
                Spacer()
                Text(CourtDate.count(book.history.count)).foregroundStyle(Color.sun)
            }
            if book.draft != nil {
                Text("Finish or clear your draft on the board to edit results.")
                    .font(.system(size: 12)).foregroundStyle(Color.mintInk)
            }
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(book.history) { m in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(CourtDate.day(m.updated)).engraving()
                                Spacer()
                                Text(m.setup.golden ? "Golden point" : "Advantage").font(.caption)
                            }
                            ForEach(Side.allCases, id: \.self) { side in
                                HStack {
                                    Text(m.setup.name(side)).font(.system(size: 17, weight: .bold, design: .serif)).fixedSize(horizontal: false, vertical: true)
                                    if m.score.winner == side { Image(systemName: "trophy.fill").foregroundStyle(Color.sun) }
                                    Spacer()
                                    ForEach(m.score.completed.indices, id: \.self) { i in
                                        let set = m.score.completed[i]
                                        FlipCard(value: String(set.games[side]), font: 19, gold: set.games[side] > set.games[side.other])
                                            .frame(width: 30, height: 30)
                                    }
                                }
                            }
                            if m.score.completed.contains(where: { $0.breaker != nil }) { Text(m.results).font(.caption) }
                            HStack {
                                if book.draft == nil { Button("Edit") { begin(m) }.buttonStyle(KeyStyle(height: 29)) }
                                if book.live == nil && book.draft == nil {
                                    Button("Undo last point") {
                                        model.update { $0.undo(m.id) }
                                        history = false
                                    }.buttonStyle(KeyStyle(height: 29))
                                }
                                Spacer()
                                Button("Delete") { deleting = m.id }.buttonStyle(KeyStyle(height: 29))
                            }
                        }.padding(14).recess()
                    }
                }.padding(.trailing, 6)
            }
        }
    }
}
