import Foundation

enum Grade: String, Codable {
    case whole, cracked, missing, unknown
}
struct Record: Codable, Equatable {
    var kind:String
    var grade:Grade
    var summary:String
    var raw:String
    static func parse(_ kind:String, _ answers:[String]) -> Record {
        let rows = answers.filter { s in
            let v = s.lowercased().trimmingCharacters(in:.whitespacesAndNewlines)
            if kind == "SPF" { return v.split(whereSeparator:{$0.isWhitespace}).first == "v=spf1" }
            if kind == "DMARC" { return v.components(separatedBy:";").first?.trimmingCharacters(in:.whitespaces) == "v=dmarc1" }
            return true
        }
        func result(_ grade:Grade,_ label:String)->Record {
            Record(kind:kind,grade:grade,summary:label,raw:rows.joined(separator:"\n"))
        }
        guard let row = rows.first else {return result(.missing,"No record found")}
        if kind == "MX" {
            let valid = rows.allSatisfy { r in
                let fields = r.split(whereSeparator:{$0.isWhitespace})
                return fields.count == 2 && UInt16(fields.first ?? "") != nil && fields.last != "."
            }
            return valid ? result(.whole,"Mail destination published") : result(.cracked,"No usable route or invalid MX")
        }
        guard rows.count == 1 else {return result(.cracked,"Multiple records conflict")}
        if kind == "SPF" {
            let words = row.lowercased().split(whereSeparator:{$0.isWhitespace})
            let all = words.filter { ["all","+all","~all","-all","?all"].contains($0) }
            if all.contains("all") || all.contains("+all") {return result(.cracked,"Dangerous · allows anyone")}
            let mechanisms = words.filter { !$0.contains("=") }
            if all.isEmpty && words.contains(where:{$0.hasPrefix("redirect=") && $0.count > 9}) {
                return result(.cracked,"Uses another domain's rules (redirect), check that domain")
            }
            if all.count == 1 && mechanisms.last == "-all" {return result(.whole,"Strict · other senders fail")}
            return result(.cracked,all.first == "~all" ? "Soft fail · other senders discouraged" : "No strict final sender rule")
        }
        let tags = Self.tags(row)
        let policies = tags.filter{$0.0 == "p"}
        guard policies.count == 1, let p = policies.first?.1.lowercased(), !p.isEmpty else {
            return result(.cracked, kind == "DKIM" ? "Key missing, revoked or ambiguous" : "Missing or conflicting policy")
        }
        if kind == "DKIM" {return result(.whole,"Public key present · signature untested")}
        switch p {
        case "reject": return result(.whole,"Strict · requests rejection")
        case "quarantine": return result(.whole,"Strict · requests quarantine")
        case "none": return result(.cracked,"Monitoring only")
        default:return result(.cracked,"Unrecognized policy")
        }
    }
    static func tags(_ row:String)->[(String,String)] {
        row.split(separator:";").compactMap { part in
            let bits = part.split(separator:"=",maxSplits:1,omittingEmptySubsequences:false)
            guard bits.count == 2 else {return nil}
            return (bits[0].trimmingCharacters(in:.whitespacesAndNewlines).lowercased(),bits[1].trimmingCharacters(in:.whitespacesAndNewlines))
        }
    }
    var explanations:[String] {
        if kind == "MX" {return ["The number sets priority. Lower numbers go first. The name is the receiving server. A lone dot means mail is refused."]}
        if kind == "SPF" {
            return raw.split(whereSeparator:{$0.isWhitespace}).map { term in
                var word = term.lowercased()
                let sign = word.first ?? "+"
                if "+-~?".contains(sign) {word.removeFirst()}
                let key = String(word.prefix{!":=/".contains($0)})
                let rule = ["v":"SPF version","redirect":"Use another domain’s rules if nothing matches","exp":"Where to find a failure message"][key]
                let meaning = ["all":"every remaining sender","a":"addresses of the host","mx":"incoming mail servers","ip4":"this IPv4 range","ip6":"this IPv6 range","include":"senders approved by this domain","exists":"a successful address lookup","ptr":"matching reverse names"][key]
                let action = ["-":"Fail","~":"Soft fail","?":"Stay neutral for"][String(sign)] ?? "Allow"
                return String(term) + "  ·  " + (rule ?? meaning.map{action+" "+$0} ?? "Unknown sender rule")
            }
        }
        let dkim = ["v":"Key format version","p":"Public key. Empty means revoked","k":"Key algorithm","h":"Allowed hash methods","s":"Services using this key","t":"Flags, y for testing and s for exact domains","n":"Publisher notes","g":"Allowed signing identities"]
        let policy = ["v":"Policy version","p":"Requested action for failures","sp":"Action for subdomains","np":"Action for nonexistent subdomains","pct":"Percentage subject to policy","rua":"Summary report destinations","ruf":"Failure report destinations","adkim":"Signing domain match, s exact or r relaxed","aspf":"Sender domain match, s exact or r relaxed","fo":"When to send failure reports","rf":"Failure report format","ri":"Seconds between reports","psd":"Public suffix indicator","t":"Testing mode"]
        return Self.tags(raw).map { k,v in
            k + "  ·  " + ((kind == "DKIM" ? dkim : policy)[k] ?? "Unknown extension, ignored here")
        }
    }
}
struct Reply:Decodable {
    struct Answer:Decodable {let type:Int;let data:String}
    let Status:Int
    let TC:Bool?
    let AnswerList:[Answer]?
    enum CodingKeys:String,CodingKey {case Status,TC,AnswerList="Answer"}
    func read(_ kind:String)->Record? {
        guard TC != true, Status == 0 || Status == 3 else {return nil}
        let rows = (AnswerList ?? []).filter{$0.type == (kind == "MX" ? 15 : 16)}.map { a in
            let s = a.data
            if s.hasPrefix("\"") && s.hasSuffix("\"") {
                return String(s.dropFirst().dropLast()).replacingOccurrences(of:#""\s*""#,with:"",options:.regularExpression)
            }
            return s
        }
        return Record.parse(kind,rows)
    }
}
struct Domain:Codable,Identifiable,Equatable {
    var id:String
    var selector:String?
    var records:[Record]?
    var checked:Date?
    var weak:Bool {records?.contains{$0.kind != "DKIM" && ($0.grade == .missing || $0.grade == .cracked)} == true}
    static func make(_ text:String,_ key:String="")->Domain? {
        var name = text.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
        if name.last == "." {name.removeLast()}
        let selector = key.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
        func valid(_ s:String)->Bool {
            s.utf8.count <= 253 && s.split(separator:".",omittingEmptySubsequences:false).allSatisfy { label in
                (1...63).contains(label.count) && label.first != "-" && label.last != "-" && label.allSatisfy{$0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-")}
            }
        }
        guard valid(name),name.contains("."),name.split(separator:".").last?.contains(where:{$0.isLetter}) == true, name.count+7 <= 253,
              selector.isEmpty || (valid(selector) && selector.count+12+name.count <= 253) else {return nil}
        return Domain(id:name,selector:selector.isEmpty ? nil : selector)
    }
    var queries:[(String,String)] {
        var q = [("MX",id),("SPF",id),("DMARC","_dmarc."+id)]
        if let selector {q.append(("DKIM",selector+"._domainkey."+id))}
        return q
    }
}
