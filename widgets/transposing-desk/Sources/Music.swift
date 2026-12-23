import Foundation

enum Part: String, Codable, CaseIterable {
    case trumpet = "B♭ Trumpet", clarinet = "B♭ Clarinet", alto = "E♭ Alto Sax", horn = "F Horn", tenor = "B♭ Tenor Sax", bari = "E♭ Baritone Sax", flute = "Flute"
    var short: String { ["Trumpet","Clarinet","Alto","Horn","Tenor","Bari","Flute"][Self.allCases.firstIndex(of:self) ?? 0] }
    var interval: (Int,Int,Int,String) {
        switch self {
        case .trumpet,.clarinet: return (2,1,2,"Major second")
        case .alto: return (9,5,3,"Major sixth")
        case .horn: return (7,4,1,"Perfect fifth")
        case .tenor: return (14,8,2,"Major ninth")
        case .bari: return (21,12,3,"Octave + major sixth")
        case .flute: return (0,0,0,"As sounding")
        }
    }
}
struct Tone {
    let source, target: String
    let step, sourceStep: Int
    var mark = ""
    var barsBefore = 0
    var barsAfter = 0

    func position(_ progress: Double) -> Double {
        Double(sourceStep) + Double(step - sourceStep) * progress
    }
}

enum Treble {
    static func y(_ step: Double, middle: Double, gap: Double) -> Double {
        middle + (6 - step) * gap / 2
    }
    static func ledgers(_ step: Int) -> [Int] {
        if step <= 0 { return Array(stride(from: 0, through: step, by: -2)) }
        return Array(stride(from: 12, through: step, by: 2))
    }
    static func signature(_ fifths: Int) -> [Int] {
        Array((fifths > 0 ? [10,7,11,8,5,9,6] : [6,9,5,8,4,7,3]).prefix(abs(fifths)))
    }
}
struct Score {
    var output = ""
    var tones = [Tone]()
    var error = ""
}
struct Desk: Codable, Equatable {
    var line = ""
    var part = Part.trumpet
    var reverse = false
    var chords = false
    var minor = false
    var fifths = 0
    static let keys = ["C♭","G♭","D♭","A♭","E♭","B♭","F","C","G","D","A","E","B","F♯","C♯"]
    static let minors = ["A♭","E♭","B♭","F","C","G","D","A","E","B","F♯","C♯","G♯","D♯","A♯"]
    func key(_ n:Int) -> String { (minor ? Self.minors : Self.keys)[max(-7,min(7,n))+7] + (minor ? " minor" : " major") }
    var sign:Int { reverse ? -1 : 1 }
    var destination:Int {
        let n = max(-7,min(7,fifths)) + sign * part.interval.2
        return n > 7 ? n-12 : n < -7 ? n+12 : n
    }
    var signature:String {
        let n = abs(destination)
        return n == 0 ? "No sharps or flats" : "\(n) " + (destination > 0 ? "sharp" : "flat") + (n == 1 ? "" : "s")
    }
    static func restore(_ raw:String) -> Desk? {
        guard let data = raw.data(using:.utf8), var obj = (try? JSONSerialization.jsonObject(with:data)) as? [String:Any], obj["line"] is String else {return nil}
        obj["part"] = Part(rawValue:obj["part"] as? String ?? "")?.rawValue ?? Part.trumpet.rawValue
        for k in ["reverse","chords","minor"] {obj[k] = obj[k] as? Bool ?? false}
        obj["fifths"] = max(-7,min(7,obj["fifths"] as? Int ?? 0))
        guard let fixed = try? JSONSerialization.data(withJSONObject:obj) else {return nil}
        return try? JSONDecoder().decode(Self.self,from:fixed)
    }
    func saved() -> String? { (try? JSONEncoder().encode(self)).flatMap{String(data:$0,encoding:.utf8)} }

    func translate(_ token:String, bass:Bool = false) -> (String,Tone)? {
        let letters = Array("CDEFGAB")
        let pitches = [0,2,4,5,7,9,11]
        guard let first = token.first, let i = letters.firstIndex(of: first) else {return nil}
        var rest = token.dropFirst()
        var accidental = 0
        if rest.first == "♮" { rest = rest.dropFirst() }
        else {
            for a in ["♯","♭"] {
                if rest.first == Character(a) {
                    let count = rest.prefix{$0 == Character(a)}.count
                    guard count <= 2 else {return nil}
                    accidental = count * (a == "♯" ? 1 : -1)
                    rest = rest.dropFirst(count)
                    break
                }
            }
        }
        let root = String(token.dropLast(rest.count))
        var octave = 4
        var suffix = ""
        if bass { guard rest.isEmpty else {return nil} }
        else if chords {
            let pieces = rest.split(separator:"/",omittingEmptySubsequences:false)
            guard let quality = pieces.first, pieces.count <= 2,
                  quality.range(of:#"^(maj|min|dim|aug|sus|add|omit|alt|no|dom|m|M|Δ|ø|°|[-+])?([0-9]{1,2})?((sus|add|omit|no|alt|maj|M|[♯♭+()-]|,|[0-9])*)$"#,options:.regularExpression) != nil,
                  quality.range(of:"[0-9]{3}",options:.regularExpression) == nil else {return nil}
            suffix = String(quality)
            if pieces.count == 2 {
                if quality == "6", pieces[1] == "9" {suffix += "/9"}
                else if let b = translate(String(pieces[1]),bass:true) {suffix += "/" + b.0}
                else {return nil}
            }
        } else if !rest.isEmpty {
            guard let value = Int(rest), (-1...9).contains(value), String(value) == rest else {return nil}
            octave = value
        }
        let pitch = octave*12 + pitches[i] + accidental + sign*part.interval.0
        let wrap = (destination - fifths - sign*part.interval.2)/12
        var step = octave*7+i+sign*part.interval.1-wrap
        func delta(_ s:Int) -> Int { pitch - (s/7*12 + pitches[s%7]) }
        // Offset by ten octaves so division also works below C0.
        step += 70
        func diff(_ s:Int) -> Int { delta(s)+120 }
        if abs(diff(step)) > 2 {
            step = ((step-2)...(step+2)).min {abs(diff($0)) < abs(diff($1))} ?? step
        }
        let d = diff(step)
        let name = String(letters[step%7])+String(repeating:d<0 ? "♭":"♯",count:abs(d))
        let out = name + (!chords && !rest.isEmpty ? String(step/7-10) : suffix)
        return (out,Tone(source:root,target:name,step:step-98,sourceStep:octave*7+i-28))
    }
    func render() -> Score {
        var score = Score()
        var word = ""
        var active = [Int:String]()
        let signed = Set(Treble.signature(destination).map { $0 % 7 })
        var bars = 0
        for ch in line + " " {
            if ch.isWhitespace || "|;".contains(ch) || (!chords && ch == ",") {
                if !word.isEmpty {
                    guard let (out,parsed) = translate(word) else {
                        return Score(error:"Check “\(word.prefix(18))” in \(chords ? "Chords" : "Notes").")
                    }
                    score.output += out
                    var tone = parsed
                    tone.barsBefore = bars
                    bars = 0
                    let letter = (tone.step % 7 + 7) % 7
                    let normal = signed.contains(letter) ? (destination > 0 ? "♯":"♭") : ""
                    let actual = String(tone.target.dropFirst())
                    if actual != (active[tone.step] ?? normal) {
                        tone.mark = actual.isEmpty ? "♮" : actual
                    }
                    active[tone.step] = actual
                    score.tones.append(tone)
                    word = ""
                }
                if ch == "|" { bars += 1; active.removeAll() }
                score.output.append(ch)
            } else {
                word.append(ch == "#" ? "♯" : ch == "b" ? "♭" : ch)
                if word.utf8.count > 96 {return Score(error:"Separate notes or chords with spaces.")}
            }
        }
        if let last = score.tones.indices.last { score.tones[last].barsAfter = bars }
        score.output = score.output.trimmingCharacters(in:.whitespacesAndNewlines)
        if score.tones.isEmpty {score.output = ""}
        return score
    }
}
