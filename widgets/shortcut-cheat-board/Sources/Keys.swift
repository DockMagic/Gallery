import SwiftUI
import AppKit
import DockMagicKit

struct Chord: Equatable {
    static let mods = ["⌃","⌥","⇧","⌘"]
    static let aliases = ["ctrl":"⌃","control":"⌃","option":"⌥","opt":"⌥","alt":"⌥","shift":"⇧","command":"⌘","cmd":"⌘","return":"↩","enter":"↩","tab":"⇥","space":"Space","spacebar":"Space","delete":"⌫","backspace":"⌫","left":"←","right":"→","up":"↑","down":"↓","escape":"Esc","esc":"Esc","plus":"+"]
    let keys: [String]
    init?(_ raw:String) {
        var s = raw.lowercased().trimmingCharacters(in:.whitespacesAndNewlines)
        if s.hasSuffix("+") { s.removeLast(); s += " plus" }
        for m in Self.mods { s = s.replacingOccurrences(of:m,with:" "+m+" ") }
        var flags = Set<String>()
        var last:String?
        for word in s.split(whereSeparator: { $0.isWhitespace || $0 == "+" }) {
            let k = Self.aliases[String(word)] ?? word.uppercased()
            guard last == nil else { return nil }
            if Self.mods.contains(k) {
                guard flags.insert(k).inserted else { return nil }
            } else {
                guard k.count == 1 || ["Space","Esc"].contains(k) || (1...20).contains(where:{k=="F\($0)"}) else {return nil}
                last = k
            }
        }
        guard let last else {return nil}
        keys = Self.mods.filter(flags.contains) + [last]
    }
    var label:String { keys.joined(separator:" ") }
    var small:String { keys.map{$0=="Space" ? "␣" : $0=="Esc" ? "⎋" : $0}.joined() }
    static func event(_ e:NSEvent)->Chord? {
        let named:[UInt16:String] = [36:"↩",76:"↩",48:"⇥",49:"Space",51:"⌫",53:"Esc",123:"←",124:"→",125:"↓",126:"↑"]
        var key = named[e.keyCode] ?? e.characters(byApplyingModifiers:[]) ?? ""
        if let u = key.unicodeScalars.first?.value, (0xf700...0xf8ff).contains(u) {
            guard (0xf704...0xf717).contains(u) else {return nil}
            key = "F\(u-0xf703)"
        }
        let flags:[NSEvent.ModifierFlags] = [.control,.option,.shift,.command]
        return Chord(zip(flags,mods).compactMap{e.modifierFlags.contains($0.0) ? $0.1:nil}.joined()+key)
    }
}

struct Listener:NSViewRepresentable {
    let receive:(Chord?)->Void
    final class Receiver:NSView {
        var send:(Chord?)->Void = {_ in}
        override var acceptsFirstResponder:Bool { true }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            Task { @MainActor [weak self] in
                guard let self else {return}
                self.window?.makeFirstResponder(self)
            }
        }
        override func performKeyEquivalent(with event:NSEvent)->Bool {
            guard window?.firstResponder === self, event.keyCode != 53 else {return false}
            keyDown(with:event)
            return true
        }
        override func keyDown(with event:NSEvent) {
            if !event.isARepeat { send(Chord.event(event)) }
        }
    }
    func makeNSView(context:Context)->Receiver { Receiver() }
    func updateNSView(_ view:Receiver,context:Context) { view.send = receive }
}

struct Card:Identifiable,Codable,Equatable {
    var id = UUID()
    var app = ""
    var action = ""
    var combo = ""
    var chord:Chord? { Chord(combo) }
    func matches(_ query:String)->Bool {
        [app,action,combo,chord?.small ?? ""].contains{$0.localizedCaseInsensitiveContains(query)} ||
        query.isEmpty || (chord != nil && chord == Chord(query))
    }
    static let sample = [
        Card(app:"Editor",action:"Reopen tab",combo:"⇧ ⌘ T"),
        Card(app:"Editor",action:"Find in files",combo:"⇧ ⌘ F"),
        Card(app:"Studio",action:"Group layers",combo:"⌘ G"),
        Card(app:"Browser",action:"New window",combo:"⌘ N"),
        Card(app:"Studio",action:"Zoom to fit",combo:"⇧ 1")]
}
struct Deck:Codable {
    var cards:[Card] = []
    var draft:Card?
    var groups:[String] { Set(cards.map(\.app)).sorted() }
    func daily(_ date:Date, calendar:Calendar = .current)->Card? {
        guard !cards.isEmpty else {return nil}
        let anchor = calendar.startOfDay(for: Date(timeIntervalSince1970:0))
        let day = calendar.dateComponents([.day],from:anchor,to:calendar.startOfDay(for:date)).day ?? 0
        return cards[(day % cards.count + cards.count) % cards.count]
    }
    mutating func commit() {
        guard var d = draft, let chord = d.chord else {return}
        d.app = d.app.trimmingCharacters(in:.whitespacesAndNewlines)
        d.action = d.action.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !d.app.isEmpty && !d.action.isEmpty else {return}
        d.app = groups.first{$0.caseInsensitiveCompare(d.app) == .orderedSame} ?? d.app
        d.combo = chord.label
        if let i = cards.firstIndex(where:{$0.id == d.id}) {cards[i] = d}
        else {cards.insert(d,at:0)}
        draft = nil
    }
}
@MainActor final class Library:ObservableObject {
    static let shared = Library()
    @Published var deck = Deck() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var error = false
    private var saving = false
    private var dirty = false
    init() { Task {await load()} }
    func load() async {
        error = false
        do {
            if let s = try await DM.storageGet("key-cards") {
                deck = try JSONDecoder().decode(Deck.self,from:Data(s.utf8))
            }
            ready = true
        } catch {self.error = true}
    }
    func save() {
        dirty = true
        guard !saving else {return}
        saving = true
        Task {
            defer {saving = false}
            while dirty {
                dirty = false
                do {
                    let data = try JSONEncoder().encode(deck)
                    try await DM.storageSet("key-cards",String(decoding:data,as:UTF8.self))
                    error = false
                } catch {self.error = true}
            }
        }
    }
}
