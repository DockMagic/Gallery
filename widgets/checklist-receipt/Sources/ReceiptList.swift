import Combine
import AppKit
import DockMagicKit
import SwiftUI

struct ReceiptList: DockWidget {
    let id = "receipt-list"
    let name = "Receipt List"
    let symbol = "list.bullet.rectangle"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["All done", "Long list"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 374, height: 468)
        return PopupSizing(preferred: s, min: s, max: s)
    }
    func tile(_ c: TileContext) -> some View { SlipTile(c: c) }
    func popup(_ c: PopupContext) -> some View { Printer(c: c) }
}

struct Entry: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var done = false
}

struct Slip: Codable, Equatable {
    var rows: [Entry] = []
    var draft = ""
    var remaining: Int { rows.filter { !$0.done }.count }
    var top: String? { rows.first { !$0.done }?.title }
    var plain: String {
        rows.map { ($0.done ? "[x] " : "[ ] ") + $0.title }.joined(separator: "\n")
    }
    mutating func feed() {
        let lines = draft.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        rows += lines.map { Entry(title: $0) }
        draft = ""
    }
    mutating func stamp(_ id: UUID) {
        if let index = rows.firstIndex(where: { $0.id == id }) { rows[index].done.toggle() }
    }
    mutating func tear() { rows.removeAll(where: \.done) }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func decode(_ raw: String?) throws -> Slip {
        guard let raw else { return Slip() }
        return try JSONDecoder().decode(Slip.self, from: Data(raw.utf8))
    }
}

final class Roll: ObservableObject {
    static let shared = Roll()
    @Published var slip = Slip()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    private var pending: Task<Void, Never>?
    private let key = "receipt.list.v1"
    init() { Task { await load() } }
    @MainActor func load() async {
        failed = false
        do {
            slip = try Slip.decode(try await DM.storageGet(key))
            ready = true
        } catch { failed = true }
    }
    @MainActor func change(_ edit: (inout Slip) -> Void) {
        guard ready else { return }
        var next = slip
        edit(&next)
        slip = next
        pending?.cancel()
        let previous = pending
        pending = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            do {
                try await DM.storageSet(key, next.encoded())
                unsaved = false
            } catch { unsaved = true }
        }
    }
    func face(_ preview: Bool, _ state: PreviewState?, _ example: String?) -> Face {
        if !preview { return Face(list: slip, status: ready ? nil : failed ? "Retry" : "Loading") }
        if state == .loading { return Face(status: "Loading") }
        if state == .failed { return Face(status: "Retry") }
        if state == .empty { return Face() }
        var sample = Slip(rows: [Entry(title: "Buy milk"), Entry(title: "Water plants", done: true),
                                 Entry(title: "Return library books"), Entry(title: "Pick up film"),
                                 Entry(title: "Post cards", done: true)])
        if example == "All done" { for i in sample.rows.indices { sample.rows[i].done = true } }
        if example == "Long list" {
            sample.rows = (1...106).map { Entry(title: "Check the packing list for parcel number \($0)") }
        }
        return Face(list: sample)
    }
}
struct Face {
    var list = Slip()
    var status: String?
    var label: String { status ?? list.top ?? (list.rows.isEmpty ? "Add a task" : "All done") }
}

let ink = Color(white: 0.19)
let seal = Color(red: 0.69, green: 0.21, blue: 0.14)
let paper = LinearGradient(colors: [Color(white: 0.74), Color(white: 0.95), Color(white: 0.91), Color(white: 0.96), Color(white: 0.78)], startPoint: .top, endPoint: .bottom)
func mono(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
    .system(size: size, weight: weight, design: .monospaced)
}

struct Cut: Shape {
    var depth: CGFloat = 4
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: .zero)
        p.addLine(to: CGPoint(x: r.width, y: 0))
        let n = max(1, Int(r.width / (depth * 2)))
        let step = r.width / CGFloat(n)
        for i in (1...n).reversed() {
            p.addLine(to: CGPoint(x: CGFloat(i)*step, y: r.height))
            p.addLine(to: CGPoint(x: (CGFloat(i)-0.5)*step, y: r.height-depth))
        }
        p.addLine(to: CGPoint(x: 0, y: r.height))
        p.closeSubpath()
        return p
    }
}

struct SlipTile: View {
    func fit(_ title: String, _ width: CGFloat, _ size: CGFloat) -> String {
        let font = NSFont.monospacedSystemFont(ofSize: size, weight: .semibold)
        var part = String(title.prefix(40))
        while !part.isEmpty {
            let candidate = part + (part == title ? "" : "…")
            if (candidate as NSString).size(withAttributes: [.font: font]).width <= width { return candidate }
            part.removeLast()
        }
        return "Task"
    }
    let c: TileContext
    @ObservedObject var roll = Roll.shared
    var body: some View {
        let f = roll.face(c.isPreview, c.previewState, c.previewExample)
        let w = c.size.width
        let h = c.size.height
        let tiny = h < 36
        let showTask = h >= 48 && w >= 55
        let caption = max(10.5,min(14,h*0.185,w*0.138))
        let empty = f.list.rows.isEmpty
        let prompt = c.edge == .bottom && w >= 100 ? "Add a task" : "Add"
        let count = f.list.remaining
        let size = min(h * (showTask ? 0.39 : 0.53), w * 0.47)
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: h * 0.1)
                .fill(LinearGradient(colors: [Color(white: 0.48), Color(white: 0.13)], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .topTrailing) {
                    Capsule().fill(c.isPopupOpen ? Color.orange : Color.mint)
                        .frame(width: w*0.12, height: max(1.5,h*0.035)).offset(x: -w*0.09,y: h*0.045)
                }.frame(height: h*0.36)
            Capsule().fill(.black).frame(width: w*0.91,height: h*0.12).offset(y:h*0.11)
            VStack(spacing: 0) {
                if let state = f.status {
                    if w >= 70 { Text(state).font(mono(min(16,w*0.16),.bold)) }
                    else { Image(systemName: state == "Retry" ? "arrow.clockwise" : "hourglass").font(.system(size: size)) }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(count > 999 ? "999+" : String(count)).font(mono(size,.heavy)).minimumScaleFactor(0.62)
                        if empty && !showTask && c.tier != .glyph && w >= 49 && h >= 30 {
                            Text("Add").font(mono(10.5,.bold))
                        } else if !tiny && w >= 51 && (count < 100 || w > 110) {
                            Text("left").font(mono(max(10,min(15,size*0.5)),.bold))
                        }
                    }
                    if showTask { Text(empty ? prompt : fit(f.label,w*0.83-9,caption)).font(mono(caption,.semibold)).minimumScaleFactor(1) }
                }
            }
            .lineLimit(1).foregroundStyle(ink)
            .padding(.horizontal, 3).padding(.bottom, 2)
            .frame(width:w*0.83,height:h*0.81)
            .background(paper)
            .overlay(alignment:.bottom) {
                LinearGradient(colors:[.clear,.black.opacity(0.12),.white.opacity(0.85)], startPoint:.top,endPoint:.bottom)
                    .frame(height:h*0.09)
            }.clipShape(Cut(depth: min(3,h*0.05)))
            .offset(y: h*0.145)
        }
        .frame(width:w,height:h,alignment:.top)
        .brightness(c.isPressed ? -0.16 : c.isHovered ? 0.08 : 0)
        .scaleEffect(c.isPressed ? 0.91 : c.isHovered ? 1 : 0.96)
        .animation(.easeOut(duration:0.14), value:c.isHovered)
        .tileValue(f.status ?? "\(count) left. \(f.label)")
    }
}

struct Rip: ViewModifier {
    let progress: CGFloat
    func body(content: Content) -> some View {
        content.background(Color(white: 0.93)).clipShape(Cut(depth: 2))
            .rotationEffect(.degrees(9 * progress), anchor: .leading)
            .offset(x: 275 * progress, y: 26 * progress)
            .opacity(1-progress)
    }
}

struct PrintedRow: View {
    let entry: Entry
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: entry.done ? "checkmark.square.fill" : "square")
                .font(.system(size: 16)).foregroundStyle(entry.done ? seal : ink)
            Text(entry.title).strikethrough(entry.done, color: seal)
                .opacity(entry.done ? 0.72 : 1)
                .multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                .frame(maxWidth:.infinity,alignment:.leading)
            if entry.done {
                Text("DONE").font(mono(12,.heavy)).tracking(1)
                    .padding(.horizontal,5).padding(.vertical,2)
                    .overlay(RoundedRectangle(cornerRadius:3).stroke(lineWidth:1.5))
                    .foregroundStyle(seal).rotationEffect(.degrees(-6))
                    .transition(.scale(scale:1.45).combined(with:.opacity))
            }
        }.padding(.horizontal, 9).padding(.vertical, 8).frame(minHeight: 37).contentShape(Rectangle())
    }
}

struct Printer: View {
    let c: PopupContext
    @ObservedObject var roll = Roll.shared
    @FocusState var typing: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var copied = false
    @State private var copyFailed = false
    @State private var feed = false
    var face: Face { roll.face(c.isPreview,c.previewState,c.previewExample) }
    var rule: some View {
        Path { p in p.move(to:.zero); p.addLine(to:CGPoint(x:296,y:0)) }
            .stroke(ink.opacity(0.55),style:StrokeStyle(lineWidth:1,dash:[4,3])).frame(width:296,height:1)
    }
    func update(_ edit: (inout Slip)->Void) {
        copied = false
        copyFailed = false
        roll.change(edit)
    }
    var body: some View {
        let f = face
        let list = f.list
        let done = list.rows.count - list.remaining
        VStack(spacing: -9) {
            VStack(spacing: 10) {
                HStack(spacing: 9) {
                    Circle().fill(f.status == nil ? Color.mint : Color.orange).frame(width:7,height:7)
                    TextField("",text:Binding(get:{ face.list.draft },set:{ value in update { $0.draft = value } }),
                              prompt:Text("Type a task").foregroundColor(.white.opacity(0.72)))
                        .textFieldStyle(.plain).focused($typing).disabled(f.status != nil)
                        .onSubmit {
                            withAnimation(reduce ? nil : .easeOut(duration:0.29)) {
                                update { $0.feed() }
                                feed.toggle()
                            }
                            typing = true
                        }
                    Text("Return ↵").font(mono(11,.bold)).foregroundStyle(.white.opacity(0.8))
                }
                .foregroundStyle(.white).padding(.horizontal,12).frame(height:36)
                .background(.black.opacity(0.56),in:RoundedRectangle(cornerRadius:7))
                Capsule().fill(.black).frame(height:12)
            }.padding(12).padding(.bottom,-6)
                .background(LinearGradient(colors:[Color(white:0.4),Color(white:0.17)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:14))
                .overlay(RoundedRectangle(cornerRadius:14).stroke(.white.opacity(0.24)))
            VStack(spacing: 9) {
                HStack {
                    Text("RECEIPT LIST").tracking(1).font(mono(19,.heavy))
                    Spacer()
                    HStack(spacing:1.5) {
                        ForEach(0..<27,id:\.self) { i in
                            Rectangle().frame(width:[1,3,1,2,1,1,2,4,1][i%9])
                        }
                    }.frame(height:22).accessibilityHidden(true)
                }
                rule
                if let state = f.status {
                    VStack(spacing:12) {
                        Image(systemName: state == "Retry" ? "exclamationmark.triangle" : "hourglass").font(.title).foregroundStyle(ink)
                        Text(state == "Retry" ? "Couldn’t load your list" : "Loading your list")
                        if state == "Retry" { Button("Retry") { Task { await roll.load() } }.buttonStyle(.plain) }
                    }.frame(maxHeight:.infinity)
                } else {
                    ZStack {
                    if list.rows.isEmpty {
                    VStack(spacing:10) {
                        Image(systemName:"text.badge.plus").foregroundStyle(ink).font(.system(size:32))
                        Text("Ready to print").font(mono(17,.bold))
                        Text("Type a task above and press\nReturn to print your first line.").font(mono(13)).multilineTextAlignment(.center)
                    }.frame(maxHeight:.infinity)
                }
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing:0) {
                                ForEach(list.rows) { row in
                                    Button {
                                        withAnimation(reduce ? nil : .spring(duration:0.24,bounce:0.22)) {
                                            update { $0.stamp(row.id) }
                                        }
                                    } label: { PrintedRow(entry:row) }
                                    .buttonStyle(.plain).id(row.id)
                                    .transition(.asymmetric(insertion:.offset(y:-24).combined(with:.opacity),
                                        removal:.modifier(active:Rip(progress:1),identity:Rip(progress:0))))
                                }
                            }
                        }.onChange(of:feed) { _,_ in
                            if let id = face.list.rows.last?.id {
                                withAnimation(reduce ? nil : .easeOut(duration:0.22)) { proxy.scrollTo(id,anchor:.bottom) }
                            }
                        }
                    }
                }
                }
                rule
                if f.status == nil {
                    HStack {
                        Text("Done \(done)")
                        Spacer()
                        Text("Remaining \(list.remaining)")
                    }.font(mono(16,.bold))
                }
                if roll.unsaved && !c.isPreview {
                    Button("Not saved · Retry") { roll.change { _ in } }.buttonStyle(.plain).foregroundStyle(seal)
                }
                HStack(spacing:10) {
                    Button {
                        Task {
                            do { try await DM.copy(list.plain); copied = true; copyFailed = false }
                            catch { copyFailed = true }
                        }
                    } label: {
                        Label(copyFailed ? "Try again" : copied ? "Copied" : "Copy list",systemImage:copied ? "checkmark" : "doc.on.doc")
                            .frame(maxWidth:.infinity,minHeight:34).contentShape(Rectangle())
                            .overlay(RoundedRectangle(cornerRadius:6).stroke(ink))
                    }.disabled(list.rows.isEmpty).opacity(list.rows.isEmpty ? 0.62 : 1)
                    Button {
                        withAnimation(reduce ? nil : .easeInOut(duration:0.42)) { update { $0.tear() } }
                    } label: {
                        Label("Tear done",systemImage:"scissors").foregroundStyle(.white)
                            .frame(maxWidth:.infinity,minHeight:34).background(done > 0 ? seal : Color(white:0.41),in:RoundedRectangle(cornerRadius:6))
                    }.disabled(done == 0)
                }.buttonStyle(.plain).font(mono(13,.bold))
            }
            .foregroundStyle(ink).padding(.horizontal,10).padding(.top,22).padding(.bottom,21)
            .frame(width:316).background(paper).clipShape(Cut())
        }.font(mono(14)).padding(12)
        .onAppear { typing = true }
        .onChange(of:roll.ready) { _,ready in typing = ready }
    }
}
