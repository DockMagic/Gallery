import SwiftUI
import DockMagicKit

struct LabButton: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 13,weight: .semibold))
            .padding(.horizontal,13).frame(height: 34)
            .foregroundStyle(primary ? Color.white : Ink.black)
            .background {
                let shape = RoundedRectangle(cornerRadius: 7,style: .continuous)
                shape.fill(primary ? (configuration.isPressed ? Ink.dark : Ink.teal) :
                            (configuration.isPressed ? Ink.teal.opacity(0.12) : Ink.paper))
                    .shadow(color: .black.opacity(0.08),radius: 0.6,y: 1)
                shape.strokeBorder(primary ? Ink.dark.opacity(0.55) : Ink.black.opacity(0.28),lineWidth: 1)
            }.opacity(enabled ? 1 : 0.55)
    }
}

struct LabPopup: View {
    let c: PopupContext
    @ObservedObject private var lab = Lab.shared
    @State private var confirming = false
    @State private var copyStatus = ""
    @FocusState private var focus: Field?
    enum Field { case name, raw }
    private var page: LabPage { LabPage(lab,c.isPreview,c.previewState,c.previewExample) }

    var body: some View {
        let p = page
        VStack(spacing: 0) {
            HStack(alignment: .center,spacing: 0) {
                Text("Replicate ").font(.system(size: 28,weight: .bold,design: .serif))
                Text("Lab").italic().font(.system(size: 28,weight: .bold,design: .serif)).foregroundStyle(Ink.teal)
                Spacer()
                if !p.series.isEmpty {
                    Button { copy(p.series) } label: {
                        Label(copyStatus.isEmpty ? "Copy table" : copyStatus,systemImage: copyStatus == "Copied" ? "checkmark" : "doc.on.doc")
                    }.buttonStyle(LabButton())
                }
            }.frame(height: 66)
            Rectangle().fill(Ink.black).frame(height: 1.6)
            if p.state != .ready {
                idle(p)
            } else {
                if p.series.isEmpty {
                    idle(p)
                } else {
                    legend(p)
                    Plot(rows: p.series,bars: p.bars,tiny: false,still: c.isPreview)
                        .id(p.series.map { $0.group.raw + $0.id.uuidString }.joined() + p.bars.rawValue)
                        .padding(.bottom,13)
                    summary(p)
                }
                editor(p)
            }
        }
        .padding(.horizontal,24).padding(.bottom,18)
        .frame(width: c.size.width,height: c.size.height)
        .foregroundStyle(Ink.black).background(Ink.paper)
        .tint(Ink.teal)
        .environment(\.colorScheme,.light)
        .task { if !c.isPreview { await lab.load() } }
        .onChange(of: lab.book.groups) { _,_ in copyStatus = "" }
    }

    private func copy(_ series: [Series]) {
        Task {
            do {
                try await DM.copy(Series.table(series))
                copyStatus = "Copied"
            } catch { copyStatus = "Retry copy" }
            try? await Task.sleep(for: .seconds(1.8))
            copyStatus = ""
        }
    }

    private func idle(_ p: LabPage) -> some View {
        let waiting = p.state == .waiting
        let failed = p.state == .failed
        let title = waiting ? "Reading your groups" : failed ? "Couldn’t open your groups" : "Plot your first group"
        let hint = waiting ? "Opening the measurements saved on this Mac." :
            failed ? "Your saved measurements are untouched. Try reading them again." :
            "Name a group below and paste its measurements.\nCompare up to six groups on the same scale."
        return VStack(spacing: 14) {
            ZStack {
                Canvas { ctx,size in
                    var axes = Path()
                    axes.move(to: CGPoint(x: 12,y: 0))
                    axes.addLine(to: CGPoint(x: 12,y: size.height-10))
                    axes.addLine(to: CGPoint(x: size.width,y: size.height-10))
                    for i in 0..<7 {
                        let y = 9+CGFloat(i)*(size.height-30)/7
                        axes.move(to: CGPoint(x: 6,y: y))
                        axes.addLine(to: CGPoint(x: 12,y: y))
                        var rule = Path()
                        rule.move(to: CGPoint(x: 13,y: y))
                        rule.addLine(to: CGPoint(x: size.width,y: y))
                        ctx.stroke(rule,with: .color(Ink.rule),style: StrokeStyle(lineWidth: 0.8,dash: [3,5]))
                    }
                    ctx.stroke(axes,with: .color(Ink.black),lineWidth: 1.6)
                }
                VStack(spacing: 12) {
                    BlankFigure().frame(width: 65,height: 63)
                    Text(title).font(.system(size: 23,weight: .semibold,design: .serif))
                    Text(hint).font(.system(size: 14)).foregroundStyle(Ink.secondary)
                        .lineSpacing(3).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    if failed {
                        Button("Try again") { Task { await lab.load() } }.buttonStyle(LabButton(primary: true))
                    }
                }.padding(.horizontal,24).padding(.vertical,20).background(Ink.paper)
            }.padding(.top,26)
            Text("Sample SD uses n − 1     ·     SEM = SD / √n     ·     95% CI uses Student’s t")
                .font(.system(size: 12,weight: .medium)).foregroundStyle(Ink.secondary)
                .padding(.bottom,18)
        }.frame(maxWidth: .infinity,maxHeight: .infinity)
    }

    private func legend(_ p: LabPage) -> some View {
        HStack(spacing: 7) {
            Circle().fill(Ink.black).frame(width: 9,height: 9)
            Text("Replicate")
            ZStack {
                Circle().strokeBorder(Ink.teal,lineWidth: 1.7).frame(width: 16,height: 16)
                Circle().fill(Ink.black).frame(width: 9,height: 9)
            }.padding(.leading,11)
            Text("> 2 SD")
            Spacer()
            HStack(spacing: 8) {
                ZStack {
                    Rectangle().frame(width: 2,height: 17)
                    VStack(spacing: 5.5) {
                        Rectangle().frame(width: 11,height: 2)
                        Rectangle().frame(width: 16,height: 3)
                        Rectangle().frame(width: 11,height: 2)
                    }
                }.foregroundStyle(Ink.teal)
                Text("Mean ±").fontWeight(.semibold).fixedSize()
                HStack(spacing: 2) {
                    ForEach(Bars.allCases,id: \.self) { mode in
                        Button {
                            if mode != p.bars { lab.change { $0.bars = mode } }
                        } label: {
                            Text(mode.rawValue).fontWeight(.semibold).frame(width: mode == .ci ? 68 : 50,height: 27)
                                .foregroundStyle(p.bars == mode ? .white : Ink.black)
                                .background(RoundedRectangle(cornerRadius: 5).fill(p.bars == mode ? Ink.teal : Color.clear))
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        .help(mode == .ci ? "Two-sided 95% confidence interval for the mean" :
                                mode == .sd ? "Sample standard deviation" : "Standard error of the mean")
                    }
                }.padding(3).background(Ink.black.opacity(0.065),in: RoundedRectangle(cornerRadius: 7))
            }
        }.font(.system(size: 13,weight: .medium)).frame(height: 50)
    }

    private func summary(_ p: LabPage) -> some View {
        let count = p.series.reduce(0) { $0 + $1.stats.flags.count }
        let singles = p.series.contains { $0.stats.n == 1 }
        return VStack(spacing: 0) {
            Rectangle().fill(Ink.black).frame(height: 1.4)
            columns(nil, p.bars).frame(height: 28).background(Ink.black.opacity(0.04))
            ForEach(p.series) { row in
                let editing = p.draft.id == row.id
                Button {
                    if p.draft.blank {
                        lab.change { $0.begin(row.group) }
                        focus = .raw
                    } else if editing { focus = .raw }
                    else { lab.warning = "Finish or cancel the current entry before editing another group." }
                } label: {
                    columns(row,p.bars)
                        .frame(height: 30)
                        .background(editing ? Ink.teal.opacity(0.09) : Color.clear)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(row.group.name+" · Edit measurements")
                Rectangle().fill(Ink.rule).frame(height: 0.8)
            }
            HStack {
                if count > 0 {
                    Text("\(count) flagged · included").foregroundStyle(Ink.teal).fontWeight(.semibold)
                } else { Text("No points flagged") }
                Spacer()
                Text(singles ? "SD, SEM and CI need at least two values." : "Sample SD (n − 1)   ·   SEM = SD / √n   ·   95% CI uses Student’s t")
            }.font(.system(size: 11.5)).foregroundStyle(Ink.secondary).frame(height: 30)
        }
    }

    private func columns(_ row: Series?, _ bars: Bars) -> some View {
        let s = row?.stats
        let flagged = s?.flags.isEmpty == false
        let header = row == nil
        let ci = s.flatMap { stats in stats.ci.map {
            Figures.number(stats.mean - $0) + " to " + Figures.number(stats.mean + $0)
        }}
        return HStack(spacing: 0) {
            HStack(spacing: 5) {
                if flagged {
                    Circle().strokeBorder(Ink.teal,lineWidth: 2).frame(width: 10,height: 10)
                        .help(s?.flags.sorted().map { index in
                            guard let stats = s else { return "" }
                            return "Replicate \(index+1) · \(stats.values[index])"
                        }.joined(separator: "\n") ?? "")
                }
                Text(row?.group.name ?? "Group").truncationMode(.middle)
            }.fontWeight(.semibold).frame(maxWidth: .infinity,alignment: .leading).padding(.leading,9)
            Text(s.map { String($0.n) } ?? "n").frame(width: 43)
            Text(s.map { Figures.number($0.mean) } ?? "Mean").frame(width: 70).fontWeight(.bold)
            Text(s.map { Figures.number($0.median) } ?? "Median").frame(width: 72)
            Text(header ? "SD" : s?.sd.map { Figures.number($0) } ?? "—")
                .frame(width: 65).foregroundStyle(bars == .sd ? Ink.teal : Ink.black)
            Text(header ? "SEM" : s?.sem.map { Figures.number($0) } ?? "—")
                .frame(width: 65).foregroundStyle(bars == .sem ? Ink.teal : Ink.black)
            Text(header ? "95% CI" : ci ?? "—").fontWidth((ci?.count ?? 0) > 18 ? .condensed : .standard).frame(width: 145).foregroundStyle(bars == .ci ? Ink.teal : Ink.black)
                .help(ci ?? "Two-sided 95% confidence interval")
            if !header {
                Image(systemName: "pencil").font(.system(size: 12,weight: .medium)).foregroundStyle(Ink.secondary).frame(width: 29)
            } else { Color.clear.frame(width: 29,height: 1) }
        }
        .font(.system(size: header ? 12 : 13,weight: header ? .semibold : .medium))
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
    }

    private func binding(_ path: WritableKeyPath<Draft,String>) -> Binding<String> {
        Binding(get: { page.draft[keyPath: path] }, set: { value in
            lab.change { $0.draft[keyPath: path] = value }
        })
    }

    private func submit() {
        lab.change { try $0.submit() }
        if lab.warning.isEmpty { focus = .name }
    }

    @ViewBuilder private func editor(_ p: LabPage) -> some View {
        let edit = p.draft.id != nil
        let full = !edit && p.series.count >= 6
        VStack(alignment: .leading,spacing: 8) {
            if p.unsaved {
                HStack {
                    Text("Changes are in memory only. Retry before quitting.").font(.system(size: 13,weight: .semibold))
                    Spacer()
                    Button("Retry save") { Task { await lab.flush() } }.buttonStyle(LabButton(primary: true))
                }
            } else if confirming {
                HStack {
                    Text("Delete “\(p.draft.name)” and all its values?").lineLimit(2).font(.system(size: 14,weight: .semibold))
                    Spacer()
                    Button("Keep") { confirming = false }.buttonStyle(LabButton())
                    Button("Delete group") {
                        lab.change { $0.deleteEdited() }
                        confirming = false
                    }.buttonStyle(LabButton(primary: true))
                }
            } else if full {
                Text("All six groups are plotted. Select a row to edit or delete it.").font(.system(size: 13,weight: .medium))
            } else {
                HStack(alignment: .bottom,spacing: 10) {
                    VStack(alignment: .leading,spacing: 6) {
                        Text("Group name")
                        TextField("",text: binding(\.name),prompt: Text("Name").foregroundColor(Ink.secondary))
                            .focused($focus,equals: .name).onSubmit { focus = .raw }
                            .labField(active: focus == .name)
                    }.frame(width: 138)
                    VStack(alignment: .leading,spacing: 6) {
                        Text("Replicates")
                        TextField("",text: binding(\.raw),prompt: Text("Type or paste numbers").foregroundColor(Ink.secondary),axis: .vertical)
                            .lineLimit(1...2).focused($focus,equals: .raw)
                            .labField(active: focus == .raw)
                    }
                    Button { submit() } label: {
                        Label(edit ? "Update" : "Add group", systemImage: edit ? "checkmark" : "plus")
                    }.buttonStyle(LabButton(primary: true)).keyboardShortcut(.return,modifiers: .command)
                }.font(.system(size: 12,weight: .semibold))
                HStack(spacing: 10) {
                    Text(!c.isPreview && !lab.warning.isEmpty ? lab.warning : "Use decimal points. Separate values with spaces, commas or new lines.")
                        .foregroundStyle(lab.warning.isEmpty ? Ink.secondary : Ink.dark)
                        .lineLimit(2).fixedSize(horizontal: false,vertical: true)
                    Spacer(minLength: 0)
                    if !p.draft.blank {
                        Button("Cancel") { lab.change { $0.draft = Draft() } }.buttonStyle(.plain)
                            .fontWeight(.semibold).frame(height: 20)
                        if edit {
                            Button("Delete") { confirming = true }.buttonStyle(.plain)
                                .fontWeight(.semibold).underline().frame(height: 20)
                        }
                    }
                }.font(.system(size: 12)).frame(minHeight: 20)
            }
        }
        .padding(.horizontal,14).padding(.vertical,11)
        .frame(maxWidth: .infinity,alignment: .leading)
        .background(Ink.teal.opacity(0.065),in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Ink.teal.opacity(0.22)))
    }
}

private extension View {
    func labField(active: Bool) -> some View {
        textFieldStyle(.plain).font(.system(size: 14,weight: .regular)).padding(.horizontal,9)
            .frame(minHeight: 34).padding(.vertical,0)
            .background(Color.white,in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(active ? Ink.teal : Ink.black.opacity(0.25),lineWidth: active ? 1.6 : 1))
    }
}
