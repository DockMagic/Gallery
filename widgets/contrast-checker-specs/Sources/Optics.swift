import SwiftUI
import DockMagicKit

enum Lens: String, CaseIterable {
    case clear = "Original", protan = "Protanopia", deutan = "Deuteranopia", tritan = "Tritanopia", blur = "Blur"
    // Full-severity Machado matrices in linear sRGB
    var matrix: [Double] {
        switch self {
        case .protan: [0.152286,1.052583,-0.204868,0.114503,0.786281,0.099216,-0.003882,-0.048116,1.051998]
        case .deutan: [0.367322,0.860646,-0.227968,0.280085,0.672501,0.047413,-0.011820,0.042940,0.968881]
        case .tritan: [1.255528,-0.076749,-0.178779,-0.078411,0.930809,0.147602,0.004733,0.691367,0.303900]
        default: []
        }
    }
}

struct RGB: Equatable {
    var r,g,b:Int
    init(_ r:Int,_ g:Int,_ b:Int) { self.r=r; self.g=g; self.b=b }
    init?(_ raw:String) {
        var s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        if s.first == "#" { s.removeFirst() }
        guard s.allSatisfy({$0.isHexDigit && $0.isASCII}) else { return nil }
        if s.count == 3 { s = s.map{String(repeating:String($0),count:2)}.joined() }
        guard s.count == 6, let n = Int(s,radix:16) else {return nil}
        self.init(n>>16,(n>>8)&255,n&255)
    }
    var hex:String { String(format:"#%02X%02X%02X",r,g,b) }
    static let linear = (0...255).map { i -> Double in
        let x = Double(i)/255
        return x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4)
    }
    func color(_ lens:Lens = .clear) -> Color {
        let m = lens.matrix, t = Self.linear
        func channel(_ i:Int)->Double {
            min(1,max(0,m[i]*t[r]+m[i+1]*t[g]+m[i+2]*t[b]))
        }
        if m.isEmpty {return Color(.sRGB, red:Double(r)/255,green:Double(g)/255,blue:Double(b)/255)}
        return Color(.sRGBLinear,red:channel(0),green:channel(3),blue:channel(6))
    }
    var y:Double { 0.2126*Self.linear[r]+0.7152*Self.linear[g]+0.0722*Self.linear[b] }
    func ratio(_ other:RGB)->Double { Self.contrast(y,other.y) }
    static func contrast(_ x:Double,_ y:Double)->Double { (max(x,y)+0.05)/(min(x,y)+0.05) }

    func nearest(on bg:RGB)->RGB {
        if ratio(bg) >= 4.5 {return self}
        var best = self, distance = Int.max
        let t = Self.linear, base = bg.y
        // For each red, both green boundaries move down monotonically as blue rises.
        for red in 0...255 {
            let dr = (red-r)*(red-r)
            if dr >= distance {continue}
            let x = t[red]*0.2126
            var low = 255, high = 256
            for blue in 0...255 {
                let d = dr+(blue-b)*(blue-b)
                if d >= distance {continue}
                let z = t[blue]*0.0722
                while low >= 0 && (base+0.05)/(x+0.7152*t[low]+z+0.05) < 4.5 { low -= 1 }
                while high > 0 && (x+0.7152*t[high-1]+z+0.05)/(base+0.05) >= 4.5 { high -= 1 }
                for green in [min(g,low),max(g,high)] where green >= 0 && green <= 255 {
                    let score = d+(green-g)*(green-g)
                    if score < distance { distance = score; best = RGB(red,green,blue) }
                }
            }
        }
        return best
    }
}

struct Pair: Codable, Equatable {
    var ink = "#354FD5", paper = "#FFF2C9"
    var valid:Bool { RGB(ink) != nil && RGB(paper) != nil }
    var fg:RGB { RGB(ink) ?? RGB(53,79,213) }
    var bg:RGB { RGB(paper) ?? RGB(255,242,201) }
    var ratio:Double { fg.ratio(bg) }
    static func grade(_ v:Double)->String { v >= 7 ? "AAA" : v >= 4.5 ? "AA" : "Fail" }
    var saved:String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func restore(_ s:String)->Pair { (try? JSONDecoder().decode(Self.self,from:Data(s.utf8))) ?? Pair() }
}

@MainActor final class Specs: ObservableObject {
    static let shared = Specs()
    @Published var pair = Pair()
    private var save:Task<Void,Never>?
    init() {
        Task {
            if let s = try? await DM.storageGet("pair"), save == nil { pair = Pair.restore(s) }
        }
    }
    func edit(_ value:Pair) {
        pair = value
        save?.cancel()
        save = Task {
            try? await Task.sleep(for:.milliseconds(140))
            guard !Task.isCancelled else {return}
            try? await DM.storageSet("pair",value.saved)
        }
    }
}
