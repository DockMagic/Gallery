import Foundation

struct Syllable {
    static let marks: [Character: [Character]] = [
        "a": Array("aāáǎà"), "e": Array("eēéěè"), "i": Array("iīíǐì"),
        "o": Array("oōóǒò"), "u": Array("uūúǔù"), "ü": Array("üǖǘǚǜ")
    ]
    static let valid = Set("""
    a ai an ang ao e ei en eng er o ou
    ba bai ban bang bao bei ben beng bi bian biao bie bin bing bo bu
    pa pai pan pang pao pei pen peng pi pian piao pie pin ping po pou pu
    ma mai man mang mao me mei men meng mi mian miao mie min ming miu mo mou mu
    fa fan fang fei fen feng fo fou fu
    da dai dan dang dao de dei den deng di dia dian diao die ding diu dong dou du duan dui dun duo
    ta tai tan tang tao te teng ti tian tiao tie ting tong tou tu tuan tui tun tuo
    na nai nan nang nao ne nei nen neng ni nian niang niao nie nin ning niu nong nou nu nuan nuo nü nüe
    la lai lan lang lao le lei leng li lia lian liang liao lie lin ling liu long lou lu luan lun luo lü lüe lo
    ga gai gan gang gao ge gei gen geng gong gou gu gua guai guan guang gui gun guo
    ka kai kan kang kao ke kei ken keng kong kou ku kua kuai kuan kuang kui kun kuo
    ha hai han hang hao he hei hen heng hong hou hu hua huai huan huang hui hun huo
    ji jia jian jiang jiao jie jin jing jiong jiu ju juan jue jun
    qi qia qian qiang qiao qie qin qing qiong qiu qu quan que qun
    xi xia xian xiang xiao xie xin xing xiong xiu xu xuan xue xun
    zha zhai zhan zhang zhao zhe zhei zhen zheng zhi zhong zhou zhu zhua zhuai zhuan zhuang zhui zhun zhuo
    cha chai chan chang chao che chen cheng chi chong chou chu chua chuai chuan chuang chui chun chuo
    sha shai shan shang shao she shei shen sheng shi shou shu shua shuai shuan shuang shui shun shuo
    ran rang rao re ren reng ri rong rou ru rua ruan rui run ruo
    za zai zan zang zao ze zei zen zeng zi zong zou zu zuan zui zun zuo
    ca cai can cang cao ce cen ceng ci cong cou cu cuan cui cun cuo
    sa sai san sang sao se sen seng si song sou su suan sui sun suo
    ya yan yang yao ye yi yin ying yo yong you yu yuan yue yun
    wa wai wan wang wei wen weng wo wu
    """.split(whereSeparator: { $0.isWhitespace }).map(String.init))
    let letters: [Character]
    let target: Int
    let tone: Int
    var spoken: Int
    var gap: String
    var vowels: [Int] { letters.indices.filter { Self.marks[Character(letters[$0].lowercased())] != nil } }
    init?(_ raw: String, _ n: Int, gap: String = "") {
        let word = raw.replacingOccurrences(of: "v", with: "ü").replacingOccurrences(of:"V", with:"Ü")
        let key = word.lowercased()
        let normalized = "jqxy".contains(key.prefix(1)) ? key.replacingOccurrences(of:"ü",with:"u") : key
        let chars = Array(key)
        guard (0...5).contains(n), Self.valid.contains(normalized), word.count == chars.count,
              let i = chars.firstIndex(of:"a") ?? chars.firstIndex(of:"e") ??
                (key.contains("ou") ? chars.firstIndex(of:"o") : chars.lastIndex(where:{ Self.marks[$0] != nil })) else { return nil }
        letters = Array(word)
        target = i
        tone = n % 5
        spoken = tone
        self.gap = gap
    }
    func render(_ n: Int) -> String {
        var result = letters
        let original = result[target]
        guard let row = Self.marks[Character(original.lowercased())], row.indices.contains(n) else { return String(result) }
        result[target] = original.isUppercase ? Character(row[n].uppercased()) : row[n]
        return String(result)
    }
    var written: String { render(tone) }
}
struct Phrase {
    var list = [Syllable]()
    var tail = ""
    var written: String { list.map { $0.gap + $0.written }.joined() + tail }
    var spoken: String { list.map { $0.gap + $0.render($0.spoken) }.joined() + tail }
    init?(_ raw: String) {
        guard raw.utf8.count <= 4096 else { return nil }
        var word = "", gap = ""
        for ch in raw.trimmingCharacters(in:.whitespacesAndNewlines) {
            if "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZüÜ".contains(ch) {
                word.append(ch)
                if word.count > 6 { return nil }
            } else if "012345".contains(ch), let n = ch.wholeNumberValue {
                guard var s = Syllable(word,n,gap:gap), list.count < 256 else { return nil }
                if !list.isEmpty {
                    if gap.isEmpty { s.gap = " " }
                    if gap.allSatisfy({ $0.isWhitespace || "'’-".contains($0) }), n == 3, list.last?.tone == 3 {
                        list[list.count-1].spoken = 2
                    }
                }
                list.append(s)
                word = ""
                gap = ""
            } else if word.isEmpty && (ch.isWhitespace || ".,!?;:'’-，。！？、".contains(ch)) {
                gap.append(ch.isWhitespace ? " " : ch)
            } else { return nil }
        }
        guard word.isEmpty, !list.isEmpty else { return nil }
        tail = gap
    }
}
struct Notebook: Codable, Equatable {
    var draft = ""
    var characters = ""
    var latest = ""
    var savedAt: Date?
    var version = 1
    mutating func mark(at date: Date = Date()) {
        if Phrase(draft) != nil || draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {
            latest = draft
            savedAt = date
        }
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ value: String?) throws -> Self {
        guard let value else { return Self() }
        let bytes = Data(value.utf8)
        if let book = try? JSONDecoder().decode(Self.self,from:bytes), book.version == 1 { return book }
        if let old = try? JSONDecoder().decode([String:String].self,from:bytes), let draft = old["draft"], old["version"] == nil {
            return Self(draft:draft, characters:old["characters"] ?? "",latest:old["latest"] ?? draft)
        }
        throw CocoaError(.fileReadCorruptFile)
    }
}
