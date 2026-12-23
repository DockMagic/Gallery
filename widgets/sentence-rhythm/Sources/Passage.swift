import Foundation

enum Length {
    case short, medium, long
    init(_ count: Int) { self = count < 8 ? .short : count < 18 ? .medium : .long }
}

struct Measure: Identifiable {
    var id = UUID()
    let index: Int
    let range: NSRange
    let words: Int
    var flagged = false
}

struct Passage {
    let text: String
    var rows: [Measure] = []
    var words = 0
    var beats = 0
    var longest = 0
    var flagged = 0
    var average: Double { rows.isEmpty ? 0 : Double(words) / Double(rows.count) }
    var ease: Double? {
        guard words > 0 else { return nil }
        return 206.835 - 1.015 * average - 84.6 * (Double(beats) / Double(words))
    }

    // NSTextView reports UTF-16 offsets. Spaces after a stop belong to the
    // preceding row until the next sentence starts.
    func sentence(at caret: Int) -> Measure? {
        guard !rows.isEmpty, caret >= 0, caret != NSNotFound else { return nil }
        var low = 0, high = rows.count
        while low < high {
            let mid = low + (high - low) / 2
            if rows[mid].range.location <= caret { low = mid + 1 }
            else { high = mid }
        }
        return rows[max(0,low - 1)]
    }
    static func decimal(_ value: Double) -> String {
        let s = String(format: "%.1f", value)
        if s == "-0.0" { return "0" }
        return s.hasSuffix(".0") ? String(s.dropLast(2)) : s
    }

    // One pass over words and potential stops. Ranges are UTF-16 for the editor.
    private static let tokens = try? NSRegularExpression(pattern: #"(?i)(?:[a-z]\.){2,}|[\p{L}\p{M}\p{N}]+(?:[’'\-‑][\p{L}\p{M}\p{N}]+|(?<=\d)[.,](?=\d)[\d]+)*|[.!?…。！？]+[”’"')\]]*|\R(?:[ \t]*\R)+"#)
    private static let titles: Set<String> = ["dr","mr","mrs","ms","prof","rev","hon","sr","jr","st","mt","gen","capt","sgt","lt","col","sen","rep","fig","no","vol","pp","jan","feb","mar","apr","jun","jul","aug","sep","sept","oct","nov","dec","vs","dept","approx"]
    private static let starters: Set<String> = ["a","an","and","as","at","but","by","can","did","do","for","he","here","how","i","if","in","is","it","my","next","now","on","our","she","so","that","the","then","there","these","they","this","those","we","what","when","where","who","why","you"]
    private static let exceptions = ["one":1,"two":1,"every":2,"people":2,"quiet":2,"poem":2,"poetry":3,"being":2,"real":1,"really":2,"evening":2,"business":2,"beautiful":3,"readable":3,"sentence":2,"sentences":3,"little":2,"fire":1,"hour":1,"our":1,"rhythm":2,"dr":2,"mr":2,"mrs":2,"the":1,"different":3,"science":2,"idea":3,"does":1,"very":2,"family":3,"usually":4,"again":2,"don't":1,"isn't":2,"wasn't":2,"didn't":2,"couldn't":2]
    static func syllables(_ word: String) -> Int {
        let w = word.lowercased().replacingOccurrences(of: "’", with: "'")
        if let s = exceptions[w] { return s }
        if w.contains(".") && w.first?.isLetter == true { return max(1, w.filter(\.isLetter).count) }
        if w.contains("-") || w.contains("‑") {
            return max(1, w.split(whereSeparator: { $0 == "-" || $0 == "‑" }).reduce(0) { $0 + syllables(String($1)) })
        }
        var count = 0, vowel = false
        for c in w {
            let next = "aeiouy".contains(c)
            if next && !vowel { count += 1 }
            vowel = next
        }
        if count > 1 {
            let letters = w.hasSuffix("s") ? w.dropLast() : w[...]
            let consonantLE = letters.hasSuffix("le") && !("aeiouy".contains(letters.dropLast(2).last ?? "a"))
            if letters.hasSuffix("e") && !consonantLE && !["ee","oe","ye","ie"].contains(where: letters.hasSuffix)
                && !(w.hasSuffix("es") && ["ses","zes","shes","ches","xes","ges"].contains(where: w.hasSuffix)) {
                count -= 1
            } else if w.hasSuffix("ed") && !["ted","ded","eed","ied","yed"].contains(where: w.hasSuffix) {
                count -= 1
            }
        }
        return max(1,count)
    }
    init(_ text: String, after prior: Passage? = nil) {
        self.text = text
        let ns = text as NSString
        var rows: [Measure] = []
        var longest = 0, words = 0, beats = 0
        var start = 0, end = 0, n = 0
        var last = "", pending = ""
        enum Stop { case none, possibleDialogue, end }
        var stop = Stop.none
        func finish() {
            if n > 0 {
                rows.append(Measure(index: rows.count, range: NSRange(location: start,length: end-start), words: n))
                longest = max(longest,n)
            }
            n = 0
            pending = ""
            stop = .none
        }
        // Stream matches instead of retaining an object for every word of a large paste.
        Self.tokens?.enumerateMatches(in:text, range:NSRange(location:0,length:ns.length)) { token, _, _ in
            guard let r = token?.range else { return }
            let s = ns.substring(with:r)
            guard let c = s.first else { return }
            if c.isNewline { finish(); return }
            if ".!?…。！？".contains(c) {
                if n > 0 {
                    let attached = end == r.location
                    end = NSMaxRange(r)
                    if s == "." && attached && stop == .none {
                        pending = last
                    } else {
                        pending = ""
                        stop = s.contains(where: { "?!？！”’\"'".contains($0) }) ? .possibleDialogue : .end
                    }
                }
                return
            }
            if !pending.isEmpty {
                let first = Self.starters.contains(s.lowercased()) && c.isUppercase
                let acronym = pending.hasSuffix(".") && pending.first?.isLetter == true
                let initial = pending.count == 1 && pending != "I" && pending.first?.isUppercase == true
                    && c.isUppercase && !first
                let lower = pending.lowercased()
                let numbered = lower == "no" || lower == "fig"
                let title = Self.titles.contains(lower) && (!numbered || c.isNumber)
                let keep = title || initial || ["e.g.","i.e."].contains(lower)
                    || (acronym && !first) || (["etc","inc","ltd","co","jr","sr"].contains(lower) && !c.isUppercase)
                    || (end == r.location && c.isLowercase && !numbered && pending.count > 1)
                if !keep { stop = .end }
                pending = ""
            }
            if stop == .end || (stop == .possibleDialogue && !c.isLowercase) { finish() }
            stop = .none
            if n == 0 {
                start = r.location
                if start > 0, let quote = UnicodeScalar(ns.character(at:start - 1)),
                   "“‘\"'".unicodeScalars.contains(quote) { start -= 1 }
            }
            end = NSMaxRange(r)
            n += 1
            words += 1
            beats += Self.syllables(s)
            last = s
            if s.hasSuffix(".") { pending = s }
        }
        finish()
        self.longest = longest
        self.words = words
        self.beats = beats
        for i in rows.indices where i >= 2 {
            let a = rows[i-2].words, b = rows[i-1].words, c = rows[i].words
            if max(a,b,c) - min(a,b,c) <= 3 {
                for j in (i-2)...i where !rows[j].flagged {
                    rows[j].flagged = true
                    flagged += 1
                }
            }
        }
        if let prior {
            // Preserve the tail on insertions and deletions, and glide edited rows in place.
            let old = prior.text as NSString
            var i = rows.count, j = prior.rows.count
            while i > 0 && j > 0 && i != j {
                guard ns.substring(with: rows[i-1].range) == old.substring(with: prior.rows[j-1].range) else { break }
                i -= 1
                j -= 1
                rows[i].id = prior.rows[j].id
            }
            for k in 0..<min(i,j) { rows[k].id = prior.rows[k].id }
        }
        self.rows = rows
    }
}
