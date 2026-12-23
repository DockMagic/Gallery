import SwiftUI
import DockMagicKit

struct StudioButton: ButtonStyle {
    var tint = Color.gold
    var filled = false
    var height: CGFloat = 38
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(filled ? Color(0x38220F) : tint)
            .frame(maxWidth: .infinity).frame(height: height)
            .background {
                if filled {
                    shape.fill(LinearGradient(colors: [Color(0xFFDB96), Color(0xE7A654)], startPoint: .top, endPoint: .bottom))
                } else { shape.fill(tint.opacity(0.12)) }
            }
            .overlay(shape.strokeBorder(tint.opacity(0.37)))
            .contentShape(shape)
            .opacity(!enabled ? 0.48 : configuration.isPressed ? 0.68 : 1)
    }
}

struct LadderPopup: View {
    let c: PopupContext
    @ObservedObject var studio = Studio.shared

    var body: some View {
        let (book, phase) = studio.shown(preview: c.isPreview, state: c.previewState, example: c.previewExample)
        let practice = book.current != nil && book.draft == nil
        VStack(spacing: 12) {
            if phase == .unsaved {
                HStack {
                    Label("Changes aren’t saved", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color.gold).font(.headline)
                    Spacer()
                    Button("Retry save") { studio.save() }
                        .buttonStyle(StudioButton(filled: true, height: 30)).frame(width: 108)
                }.frame(height: 30)
            } else {
                heading(practice: practice, book: book)
            }
            content(phase: phase, book: book, practice: practice)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RadialGradient(colors: [Color(0x52301E), Color(0x2C1D17), Color(0x1E1614)],
                           center: UnitPoint(x: 0.18, y: 0.32), startRadius: 0, endRadius: 328)
        }
        .foregroundStyle(Color.ivory)
        .tint(Color.gold)
        .environment(\.locale, Locale(identifier: "en_US"))
        .preferredColorScheme(.dark)
    }

    func heading(practice: Bool, book: Notebook) -> some View {
        HStack {
            Text("Tempo Ladder").font(.system(size: 23, weight: .bold, design: .serif))
            Spacer()
            if practice {
                Button { studio.form(Draft()) } label: { Label("New passage", systemImage: "plus") }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.gold).buttonStyle(.plain)
            } else if !book.passages.isEmpty {
                Button("Cancel") { studio.form(nil) }.buttonStyle(.plain)
                    .foregroundStyle(Color.gold).keyboardShortcut(.cancelAction)
            }
        }.frame(height: 30)
    }

    @ViewBuilder func content(phase: Phase, book: Notebook, practice: Bool) -> some View {
        if phase == .loading || phase == .unreadable {
            Spacer()
            Instrument(tempo: 60).frame(height: 174)
            Text(phase == .loading ? "Loading passages" : "Can’t read your passages")
                .font(.system(size: 20, weight: .semibold, design: .serif))
            if phase == .unreadable {
                Text("Your saved practice data is untouched.").foregroundStyle(Color.parchment)
                Button("Try again") { Task { await studio.load() } }
                    .buttonStyle(StudioButton(filled: true)).frame(width: 144)
            }
            Spacer()
        } else if let p = book.current, practice {
            PracticePanel(c: c, book: book, p: p, studio: studio).id(p.id)
        } else {
            PassageForm(studio: studio, passages: book.passages, draft: book.draft ?? Draft())
        }
    }
}

private struct PracticePanel: View {
    let c: PopupContext
    let book: Notebook
    let p: Passage
    @ObservedObject var studio: Studio
    var playing: Bool { c.isPreview ? c.previewExample == "Playing" : studio.playing }
    @State private var pages: [Date] = []

    var body: some View {
        HStack(spacing: 10) {
            Menu {
                ForEach(book.passages) { passage in
                    Button { studio.select(passage.id) } label: {
                        if passage.id == p.id { Label(passage.name, systemImage: "checkmark") }
                        else { Text(passage.name) }
                    }
                }
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "music.note.list").foregroundStyle(Color.gold)
                    Text(p.name).font(.system(size: 14, weight: .medium)).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12).frame(height: 34)
                .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Color.gold.opacity(0.22)))
            }.menuStyle(.borderlessButton).menuIndicator(.visible)
                .help(p.name)
            Button { studio.form(Draft(p)) } label: { Label("Edit", systemImage: "slider.horizontal.3") }
                .font(.system(size: 13, weight: .medium)).buttonStyle(.plain).foregroundStyle(Color.gold)
        }.frame(height: 34)

        HStack(spacing: 12) {
            Instrument(tempo: p.tempo, playing: playing && !c.isPreview, popup: c, previewSwing: c.isPreview ? -0.76 : 0)
                .frame(width: 150, height: 179)
                .shadow(color: .black.opacity(0.38), radius: 6, y: 5)
            VStack(spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(String(p.tempo))
                        .font(.system(size: 62, weight: .bold, design: .serif)).monospacedDigit()
                    Text("BPM").font(.system(size: 15, weight: .bold)).foregroundStyle(Color.parchment)
                }.frame(height: 62)
                Label(p.tempo == p.settings.goal ? "Goal reached" : "Goal \(p.settings.goal) BPM",
                      systemImage: p.tempo == p.settings.goal ? "flag.checkered" : "flag.fill")
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.gold)
                Text("Step \(p.settings.step)  ·  \(p.settings.beats) \(p.settings.beats == 1 ? "beat" : "beats") per bar")
                    .font(.system(size: 12, weight: .medium)).foregroundStyle(Color.parchment)
                Button { studio.toggle() } label: {
                    Label(playing ? "Stop" : "Start", systemImage: playing ? "stop.fill" : "play.fill")
                }
                .buttonStyle(StudioButton(filled: true, height: 39))
                .padding(.top, 5)
            }.frame(maxWidth: .infinity).padding(.trailing, 6)
        }.frame(height: 180)

        VStack(spacing: 9) {
            HStack(spacing: 7) {
                if let message = studio.message {
                    Text(message).font(.system(size: 12)).foregroundStyle(Color.gold)
                    Spacer()
                    Button { studio.message = nil } label: { Image(systemName: "xmark").frame(width: 24, height: 24) }
                        .accessibilityLabel("Dismiss").buttonStyle(.plain)
                } else {
                    ForEach(0..<3, id: \.self) { i in
                        Circle().fill(i < p.streak ? Color.gold : Color(0x584234))
                            .frame(width: 10, height: 10)
                            .overlay(Circle().strokeBorder(Color.gold.opacity(0.48)))
                    }
                    Text("\(p.streak) of 3 clean in a row").font(.system(size: 13, weight: .medium))
                    Spacer()
                    if studio.previous != nil {
                        Button { studio.undo(); pages = [] } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                            .buttonStyle(.plain).foregroundStyle(Color.gold).font(.system(size: 12, weight: .medium))
                    }
                }
            }.frame(height: 22)
            HStack(spacing: 12) {
                Button { studio.rate(true); pages = [] } label: { Label("Clean", systemImage: "checkmark.circle.fill") }
                    .buttonStyle(StudioButton(tint: Color(0xB7E6BB), height: 42))
                Button { studio.rate(false); pages = [] } label: { Label("Messy", systemImage: "arrow.down.circle.fill") }
                    .buttonStyle(StudioButton(tint: Color(0xFFB397), height: 42))
            }
        }
        DailyChart(p: p, today: studio.today, pages: $pages)
            .onChange(of: studio.today) { _, _ in pages = [] }
    }
}

private struct DailyChart: View {
    let p: Passage
    let today: Date
    @Binding var pages: [Date]

    var body: some View {
        let end = pages.last ?? today
        let first = PracticeDay.offset(end, -6)
        let earlier = p.earlier(than: first)
        let days = (0..<7).map { PracticeDay.offset(first, $0) }
        let values = days.map { p.history[PracticeDay.key($0)] ?? 0 }
        let peak = max(1, values.max() ?? 0)
        VStack(spacing: 6) {
            HStack {
                Text("Daily best").font(.system(size: 16, weight: .semibold, design: .serif))
                Spacer()
                if !p.history.isEmpty {
                    Label("Fastest \(p.best) BPM", systemImage: "trophy.fill")
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.gold)
                }
            }
            if p.history.isEmpty {
                Spacer()
                Image(systemName: "chart.bar.fill").font(.title2).foregroundStyle(Color.gold)
                Text("Start or rate a repetition to chart your tempo.")
                    .font(.system(size: 13)).foregroundStyle(Color.parchment)
                Spacer()
            } else {
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(0..<7, id: \.self) { i in
                        let value = values[i]
                        let color: Color = value == peak ? .gold : Color(0xC28052)
                        VStack(spacing: 4) {
                            Spacer(minLength: 0)
                            if value > 0 {
                                Text(String(value)).font(.system(size: 11, weight: .semibold)).monospacedDigit()
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(LinearGradient(colors: [color, color.opacity(0.55)], startPoint: .top, endPoint: .bottom))
                                    .frame(width: 23, height: max(3, 40 * CGFloat(value) / CGFloat(peak)))
                            } else {
                                Capsule().fill(Color.parchment.opacity(0.3)).frame(width: 18, height: 2)
                            }
                            Text(days[i] == today ? "Today" : PracticeDay.label(days[i]))
                                .font(.system(size: 10, weight: .medium)).foregroundStyle(Color.parchment)
                        }.frame(maxWidth: .infinity)
                    }
                }
                if earlier != nil || !pages.isEmpty {
                    HStack {
                        Button { if let earlier { pages.append(earlier) } } label: {
                            Label("Earlier", systemImage: "chevron.left").frame(height: 20)
                        }.disabled(earlier == nil)
                        Spacer()
                        Text(String(PracticeDay.calendar.component(.year, from: end)))
                        Spacer()
                        Button { _ = pages.popLast() } label: {
                            HStack { Text("Later"); Image(systemName: "chevron.right") }.frame(height: 20)
                        }.disabled(pages.isEmpty)
                    }.font(.system(size: 11, weight: .semibold)).buttonStyle(.plain).foregroundStyle(Color.gold)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(0x130E0D).opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.gold.opacity(0.20)))
    }
}
