import DockMagicKit
import SwiftUI
import CryptoKit

struct HashPrints: DockWidget {
    let id = "hash-prints"
    let name = "Hash Prints"
    let symbol = "touchid"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 456, height: 564)
        return PopupSizing(preferred: s, min: s, max: s)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Mismatch"] }
    func tile(_ c: TileContext) -> some View { PrintTile(c: c) }
    func popup(_ c: PopupContext) -> some View { PrintPanel(c: c) }
}

struct Record: Codable, Equatable, Sendable {
    static let names = ["MD5","SHA-1","SHA-256"]
    let hashes: [String]
    let file: Bool
    let bytes: Int
    var index = 2
    var matched: Bool?
    init(_ data: Data, file: Bool = false) {
        self.file = file
        bytes = data.count
        func hex<D: Digest>(_ d: D) -> String { d.map { String(format:"%02x",$0) }.joined() }
        hashes = [hex(Insecure.MD5.hash(data:data)), hex(Insecure.SHA1.hash(data:data)), hex(SHA256.hash(data:data))]
    }
    static func clean(_ input: String) -> String {
        input.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
    }
    static func algorithm(_ input: String) -> Int? {
        let s = clean(input)
        guard s.allSatisfy({ $0.isHexDigit && $0.isASCII }) else { return nil }
        return [32,40,64].firstIndex(of:s.count)
    }
    mutating func compare(_ input: String) {
        index = Self.algorithm(input) ?? 2
        matched = Self.algorithm(input) == nil ? nil : Self.clean(input) == hashes[index]
    }
    static func read(_ s: String) -> Self? {
        guard let r = try? JSONDecoder().decode(Self.self, from:Data(s.utf8)),
              r.hashes.count == 3, r.hashes.indices.contains(r.index),
              r.hashes.enumerated().allSatisfy({ algorithm($0.element) == $0.offset }) else { return nil }
        return r
    }
    var encoded: String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
}

@MainActor final class Ledger: ObservableObject {
    static let shared = Ledger()
    @Published var result: Record?
    @Published var source = ""
    @Published var expected = ""
    var scanStart = Date()
    @Published var busy = false
    @Published var notice = ""
    private var save: Task<Void,Never>?
    private var edited = false
    private let key = "prints.v1"
    init() {
        Task {
            let s = try? await DM.storageGet(key)
            if !edited { result = Record.read(s ?? "") }
        }
    }
    func persist() {
        edited = true
        let value = result?.encoded ?? ""
        let previous = save
        save = Task {
            await previous?.value
            do { try await DM.storageSet(key,value) }
            catch { notice = "Could not save this result." }
        }
    }
    func compare(_ s: String) {
        expected = s
        let old = result
        result?.compare(s)
        if old != result { persist() }
    }
    func clear() {
        expected = ""
        source = ""
        notice = ""
        result = nil
        persist()
    }
    func run(file: Bool) {
        guard !busy else { return }
        scanStart = Date()
        busy = true
        notice = ""
        Task {
            defer { busy = false }
            do {
                let data = file ? try await DM.pickFile().data : Data(source.utf8)
                scanStart = Date()
                async let sweep: Void = Task.sleep(for:.milliseconds(720))
                var record = await Task.detached(priority:.userInitiated) { Record(data,file:file) }.value
                try await sweep
                record.compare(expected)
                result = record
                persist()
            } catch { notice = "No file read. Check access or choose again." }
        }
    }
}

private let paper = Color(red:0.94,green:0.84,blue:0.64)
private let ink = Color(red:0.12,green:0.10,blue:0.075)
private let rust = Color(red:0.62,green:0.16,blue:0.08)
private let greenInk = Color(red:0.02,green:0.33,blue:0.23)
private func type(_ size: CGFloat) -> Font { .custom("Courier-Bold",size:size) }

private struct Face {
    var record: Record?
    var busy: Bool
    var failed: Bool
    var expected: String
    @MainActor init(_ m: Ledger, _ preview: Bool, _ state: PreviewState?, _ example: String?) {
        record = m.result
        busy = m.busy
        failed = !m.notice.isEmpty
        expected = m.expected
        if preview {
            busy = state == .loading
            failed = state == .failed
            record = nil
            expected = ""
            if state != .empty && !busy && !failed {
                var r = Record(Data("Evidence".utf8))
                expected = example == "Mismatch" ? String(repeating:"a",count:40) : r.hashes[2]
                r.compare(expected)
                record = r
            }
        }
    }
    var invalid: Bool { !Record.clean(expected).isEmpty && Record.algorithm(expected) == nil }
    var verdict: String {
        if busy { return "Scanning" }
        if invalid { return "Invalid checksum" }
        if let v = record?.matched { return v ? "Match" : "Mismatch" }
        return record == nil ? "Ready" : "Unchecked"
    }
    var color: Color {
        switch verdict {
        case "Match": greenInk
        case "Mismatch", "Invalid checksum": rust
        default: ink
        }
    }
    var icon: String {
        switch verdict {
        case "Match": "checkmark.circle.fill"
        case "Mismatch": "xmark.circle.fill"
        case "Invalid checksum": "exclamationmark.triangle.fill"
        case "Scanning": "viewfinder"
        case "Ready": "touchid"
        default: "questionmark.circle"
        }
    }
}

private struct PrintMark: View {
    let hash: String?
    var body: some View {
        if let hash {
            Canvas { ctx, s in
                let bits = Array(SHA256.hash(data:Data(hash.utf8)))
                let u = min(s.width,s.height)/9
                for y in 0..<9 {
                    for x in 0..<9 {
                        let i = y*5 + min(x,8-x)
                        let n = (bits[i/2] >> ((i%2)*4)) & 15
                        if n < 6 { continue }
                        let r = CGRect(x:CGFloat(x)*u,y:CGFloat(y)*u,width:u,height:u)
                        ctx.fill(n == 6 ? Path(ellipseIn:r) : Path(r),with:.color(ink))
                    }
                }
            }
        } else {
            Image(systemName:"touchid").resizable().scaledToFit()
        }
    }
}

private struct Light: View {
    let time: Double
    var body: some View {
        GeometryReader { g in
            let phase = time.truncatingRemainder(dividingBy:0.72)/0.72
            LinearGradient(colors:[.clear,.orange.opacity(0.5),.white,.orange.opacity(0.5),.clear],startPoint:.top,endPoint:.bottom)
                .frame(height:8).offset(y:(g.size.height-8)*(0.5-0.5*cos(phase*Double.pi)))
        }.allowsHitTesting(false)
    }
}

private struct PrintTile: View {
    let c: TileContext
    @ObservedObject var m = Ledger.shared
    var body: some View {
        let f = Face(m,c.isPreview,c.previewState,c.previewExample)
        let w = c.size.width, h = c.size.height
        let tiny = c.tier == .glyph
        let wide = w > h*1.65 && h >= 36
        let label = f.busy ? "Scan" : f.invalid ? "Check" : f.record?.matched.map { $0 ? "Match" : "Differ" } ?? (f.failed && f.record == nil ? "Retry" : f.record == nil ? "Hash" : "Done")
        let font = min((wide ? w-h : w-10)/(CGFloat(label.count)*0.61),h*0.33)
        let side = tiny ? min(h-10,(w-14)*0.55) : wide ? h-17 : min((w-14)*0.55,h-font*1.2-10)
        let mark = PrintMark(hash:f.record.map { $0.hashes[$0.index] })
            .frame(width:side,height:side)
            .overlay { if f.busy { DMAnimation(c,fps:20) { t in Light(time:c.isPreview ? 0.36 : Date().timeIntervalSince(m.scanStart)) } } }
        let word = Text(label).font(font < 13 ? .system(size:max(10,font),weight:.bold,design:.rounded) : type(font)).foregroundStyle(f.color)
        let badge = Image(systemName:f.icon).font(.system(size:max(10,side*(wide ? 0.42 : 0.65)),weight:.bold)).foregroundStyle(f.color)
        Group {
            if tiny {
                HStack(spacing:2) {
                    mark
                    if f.record != nil || f.busy || f.invalid { badge }
                }
            } else if wide {
                HStack(spacing:4) {
                    mark
                    VStack(spacing:0) { if f.record != nil || f.busy || f.invalid { badge }; word }
                }
            } else {
                VStack(spacing:1) {
                    HStack(spacing:3) { mark; if f.record != nil || f.busy || f.invalid { badge } }
                    word
                }
            }
        }
        .foregroundStyle(ink)
        .frame(width:w-4,height:h-4)
        .background(c.isPressed ? paper.opacity(0.7) : c.isHovered ? Color(red:1,green:0.92,blue:0.75) : paper,in:RoundedRectangle(cornerRadius:6))
        .overlay { RoundedRectangle(cornerRadius:6).strokeBorder(c.isPopupOpen ? rust : ink.opacity(0.5),lineWidth:c.isPopupOpen ? 2 : 1) }
        .scaleEffect(c.isPressed ? 0.91 : 1)
        .tileValue(f.verdict)
    }
}

private struct PrintPanel: View {
    let c: PopupContext
    @ObservedObject var m = Ledger.shared
    @State private var copied = -1
    var body: some View {
        let f = Face(m,c.isPreview,c.previewState,c.previewExample)
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Image(systemName:"touchid").font(.system(size:30))
                Text("Hash Prints").font(type(28))
                Spacer()
                Text("EVIDENCE").tracking(2).padding(6)
                    .overlay(Rectangle().stroke(lineWidth:2)).rotationEffect(.degrees(-4)).foregroundStyle(rust)
            }
            Rectangle().frame(height:2)
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:5) {
                    Text("01   SOURCE TEXT  /  UTF-8")
                    TextEditor(text:c.isPreview ? .constant(f.record == nil ? "" : "Evidence") : $m.source)
                        .font(.system(size:14,design:.monospaced)).scrollContentBackground(.hidden)
                        .padding(5).frame(height:62).background(.white.opacity(0.46))
                        .overlay(alignment:.topLeading) {
                            if c.isPreview ? f.record == nil : m.source.isEmpty {
                                Text("Type or paste text").padding(10).opacity(0.65).allowsHitTesting(false)
                            }
                        }
                }
                VStack(spacing:6) {
                    Button { m.run(file:false) } label: {
                        Text("Hash text").frame(width:112,height:34).background(ink).foregroundStyle(paper)
                    }.keyboardShortcut(.return,modifiers:.command)
                    Button { m.run(file:true) } label: {
                        Text("Pick file…").frame(width:112,height:34).overlay(Rectangle().strokeBorder())
                    }
                }
            }
            HStack {
                Text("02   LAST PRINTS")
                Spacer()
                if let r = f.record { Text("\(r.file ? "File" : "Text") · \(r.bytes) bytes") }
                Button("Clear") { m.clear(); copied = -1 }.foregroundStyle(rust).frame(height:22)
            }
            VStack(spacing:0) {
                ForEach(0..<3,id:\.self) { i in
                    let hash = f.record?.hashes[i]
                    HStack(spacing:12) {
                        PrintMark(hash:hash).frame(width:45,height:45)
                            .opacity(hash == nil ? 0.4 : 1)
                            .overlay { if f.busy { DMAnimation(c,fps:20) { t in Light(time:c.isPreview ? 0.36 : Date().timeIntervalSince(m.scanStart)) } } }
                        VStack(alignment:.leading,spacing:3) {
                            Text(Record.names[i]).font(type(15))
                            if let hash {
                                Text(String(hash.prefix(32)) + (hash.count > 32 ? "\n" + hash.dropFirst(32) : ""))
                                    .font(type(14)).textSelection(.enabled).fixedSize()
                            } else {
                                Text(f.busy ? "Scanning…" : "Waiting for input").opacity(0.7)
                            }
                        }
                        Spacer(minLength:0)
                        if let hash {
                            Button {
                                Task {
                                    do { try await DM.copy(hash); copied = i
                                        try? await Task.sleep(for:.seconds(1))
                                        if copied == i { copied = -1 }
                                    } catch { m.notice = "Could not copy." }
                                }
                            } label: {
                                Image(systemName:copied == i ? "checkmark" : "doc.on.doc").font(.system(size:16)).frame(width:30,height:32)
                            }.accessibilityLabel("Copy " + Record.names[i])
                        }
                    }
                    .padding(.horizontal,9).frame(height:68)
                    .background(f.record?.matched != nil && f.record?.index == i ? f.color.opacity(0.11) : .clear)
                    .overlay(alignment:.top) { Rectangle().fill(ink.opacity(0.35)).frame(height:1) }
                }
            }.background(.white.opacity(0.2))
            Text("03   EXPECTED CHECKSUM")
            TextEditor(text:Binding(get:{ f.expected },set:{ m.compare($0) }))
                .font(.system(size:13,design:.monospaced))
                .scrollContentBackground(.hidden).padding(5).frame(height:48)
                .background(.white.opacity(0.5))
                .overlay(alignment:.topLeading) {
                    if f.expected.isEmpty {
                        Text("Paste a hexadecimal checksum").padding(10).opacity(0.65).allowsHitTesting(false)
                    }
                }
            HStack {
                Image(systemName:f.icon)
                Text(f.verdict)
                Spacer()
                Text(f.invalid ? "32, 40 or 64 hex digits" : f.record?.matched != nil ? Record.names[f.record?.index ?? 2] : f.busy ? "Reading input" : f.record == nil ? "Hash text or pick a file" : "Paste to compare")
                    .font(type(12))
            }.font(type(18)).foregroundStyle(f.color)
            Text(f.failed ? (c.isPreview ? "No file read. Check access or choose again." : m.notice) : "Patterns are visual hints. Checks use every digit.")
                .font(type(12)).foregroundStyle(f.failed ? rust : ink.opacity(0.75))
        }
        .disabled(f.busy).buttonStyle(.plain).font(type(13)).foregroundStyle(ink).tint(rust)
        .environment(\.colorScheme,.light)
        .padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(LinearGradient(colors:[Color(red:1,green:0.93,blue:0.78),paper],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}
