import Foundation
import SwiftUI
import DockMagicKit

enum FormKind:String,Codable,CaseIterable {
    case round = "Round", square = "Square", rectangle = "Rectangle"
}
struct Tin:Codable, Equatable {
    var kind = FormKind.round
    var a = ""
    var b = ""
    var inches = false
    func length(_ raw:String) -> Double? {
        guard let n = Double(raw.trimmingCharacters(in:.whitespaces).replacingOccurrences(of:",",with:".")) else { return nil }
        let cm = n * (inches ? 2.54 : 1)
        return (0.1...1000).contains(cm) ? cm : nil
    }
    var invalid:Bool {
        (!a.isEmpty && length(a) == nil) || (kind == .rectangle && !b.isEmpty && length(b) == nil)
    }
    var size:CGSize? {
        guard let x = length(a), let y = length(kind == .rectangle ? b : a) else { return nil }
        return CGSize(width:x,height:y)
    }
    var area:Double? { size.map { $0.width * $0.height * (kind == .round ? Double.pi/4 : 1) } }
}
struct Recipe:Codable, Equatable {
    var recipe = Tin()
    var mine = Tin()
    var lines = ""
    var version:Int? = 1
    var edited:Date?
    var factor:Double? {
        guard let x = recipe.area, let y = mine.area else { return nil }
        return y/x
    }
    var fits:Bool {
        lines.utf8.count <= 60000 && [recipe.a,recipe.b,mine.a,mine.b].allSatisfy{$0.utf8.count <= 40}
    }
    func serialized() throws -> String {
        guard fits else { throw CocoaError(.fileWriteOutOfSpace) }
        return String(decoding:try JSONEncoder().encode(self),as:UTF8.self)
    }
    static func read(_ s:String) throws -> Self {
        let result = try JSONDecoder().decode(Self.self,from:Data(s.utf8))
        guard (result.version ?? 0) <= 1 else { throw CocoaError(.fileReadUnknown) }
        return result
    }
    static func display(_ x:Double, digits:Int = 2)->String {
        if x > 0 && x < 0.01 { return String(format:"%.3g",x) }
        return x.formatted(.number.locale(Locale(identifier:"en_US")).grouping(.never).precision(.fractionLength(0...digits)))
    }
    static let fractions:[String:Double] = ["½":0.5,"¼":0.25,"¾":0.75,"⅓":1/3,"⅔":2/3,"⅕":0.2,"⅖":0.4,"⅗":0.6,"⅘":0.8,"⅙":1/6,"⅚":5/6,"⅛":0.125,"⅜":0.375,"⅝":0.625,"⅞":0.875,"⅐":1/7,"⅑":1/9,"⅒":0.1]
    static let pattern = try? NSRegularExpression(pattern:#"^(\s*+(?:[-•*]\s++)?)(?:([0-9]+)?\s*([¼½¾⅐-⅞])|(?:([0-9]+)(?:\s+|-))?([0-9]+)\s*[/⁄]\s*([0-9]+)|([0-9]{1,3}(?:,[0-9]{3})+(?:\.[0-9]+)?|[0-9]*[.,][0-9]+|[0-9]+))"#)
    static func quantity(_ line:String)->(prefix:String, amount:Double, tail:String)? {
        let source = line as NSString
        guard let m = pattern?.firstMatch(in:line,range:NSRange(location:0,length:source.length)) else { return nil }
        func part(_ i:Int)->String { m.range(at:i).location == NSNotFound ? "" : source.substring(with:m.range(at:i)) }
        let tail = source.substring(from:NSMaxRange(m.range))
        if tail.range(of:#"^(?:\s*[/⁄]|[.,0-9]|[eE][+-]?\d|\s+\d+\s*[/⁄])"#,options:.regularExpression) != nil { return nil }
        var n:Double?
        if let v = fractions[part(3)] {
            n = (Double(part(2)) ?? 0) + v
        } else if let p = Double(part(5)), let q = Double(part(6)), q > 0, q.isFinite {
            n = (Double(part(4)) ?? 0) + p/q
        } else {
            let s = part(7)
            let grouped = s.range(of:#"^[1-9]\d{0,2},\d{3}"#,options:.regularExpression) != nil
            n = Double(s.replacingOccurrences(of:",",with:grouped ? "" : "."))
        }
        guard let amount = n, amount <= 1e12 else { return nil }
        return (part(1),amount,tail)
    }

    static func scale(_ line:String,_ factor:Double)->String {
        let bad = "Check amount · " + line
        guard let first = quantity(line) else {
            return line.range(of:#"^\s*(?:[-•*]\s+)?[0-9]"#,options:.regularExpression) == nil ? line : bad
        }
        var tail = first.tail
        var separator = ""
        var amounts = [first.amount]
        if let range = tail.range(of:#"(?i)^(?:\s*[-–—]\s*|\s+to\s+)(?=[0-9.,¼½¾⅐-⅞])"#,options:.regularExpression) {
            separator = String(tail[range])
            guard let second = quantity(String(tail[range.upperBound...])) else { return bad }
            amounts.append(second.amount)
            tail = second.tail
        }
        let values = amounts.map { $0 * factor }
        guard values.allSatisfy({ (0...1e14).contains($0) }) else { return bad }
        return first.prefix + values.map { kitchen($0,tail) }.joined(separator:separator) + tail
    }

    static func kitchen(_ value:Double,_ tail:String)->String {
        guard (0...1e14).contains(value) else { return "Check amount" }
        if tail.range(of:#"(?i)^\s*(?:g|gms?|grams?|ml|millilit(?:er|re)s?)\b"#,options:.regularExpression) != nil {
            if value > 0 && value < 0.05 { return "<0.1" }
            return display(value < 10 ? (value*10).rounded()/10 : value.rounded(),digits:1)
        }
        if tail.range(of:#"(?i)^\s*(?:tsps?|tbsps?|tbs|teaspoons?|tablespoons?|cups?|c)\b"#,options:.regularExpression) != nil {
            if value == 0 { return "0" }
            if value < 0.0625 { return "<1/8" }
            if value < 0.1875 { return "1/8" }
            let units = Int(value)
            let remainder = value - Double(units)
            for (part,label) in [(1.0/3,"1/3"),(2.0/3,"2/3"),(0.125,"1/8"),(0.375,"3/8"),(0.625,"5/8"),(0.875,"7/8")] {
                if abs(remainder-part) < 0.000001 {
                    return units == 0 ? label : String(units) + " " + label
                }
            }
            let quarters = Int((value*4).rounded())
            let whole = quarters/4
            let fraction = ["","1/4","1/2","3/4"][quarters%4]
            if whole == 0 { return fraction }
            return String(whole) + (fraction.isEmpty ? "" : " " + fraction)
        }
        let egg = tail.range(of:#"(?i)^\s*(?:(?:large|medium|small|whole|extra[- ]large|beaten|fresh|free[- ]range|room temperature|organic|jumbo)\s+)*eggs?\b"#,options:.regularExpression) != nil
        return display(egg ? (value*2).rounded()/2 : value)
    }
    var output:String {
        guard let f = factor else { return "Enter both tin sizes to scale your ingredients." }
        if lines.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty { return "Scaled quantities will appear here." }
        return lines.split(omittingEmptySubsequences:false,whereSeparator:{$0.isNewline}).map{Self.scale(String($0),f)}.joined(separator:"\n")
    }
    static let example = Recipe(recipe:Tin(a:"20"),mine:Tin(kind:.rectangle,a:"24",b:"18"),lines:"200 g plain flour\n½ tsp baking powder\n125 g butter\n1 1/2 cups sugar\n2 large eggs")
}

@MainActor final class Pantry:ObservableObject {
    static let shared = Pantry()
    @Published var data = Recipe()
    @Published var ready = false
    @Published var problem = ""
    private var reading = false
    private var writing = false
    let key = "pan-swap.recipe"
    func load() async {
        guard !ready && !reading else { return }
        reading = true
        problem = ""
        defer { reading = false }
        do {
            if let raw = try await DM.storageGet(key) { data = try Recipe.read(raw) }
            ready = true
        } catch { problem = "Couldn’t open saved tins. Your data is untouched." }
    }
    func change(_ new:Recipe) {
        guard ready else { return }
        guard new.fits else { problem = "Edit too long. Use up to 60 KB of ingredients and 40 bytes per size."; return }
        data = new
        data.edited = Date()
        problem = ""
        save()
    }
    func save() {
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while true {
                let snapshot = data
                do { try await DM.storageSet(key,try snapshot.serialized()) }
                catch { problem = "Changes aren’t saved."; return }
                if snapshot == data { break }
            }
        }
    }
}
