import Foundation

struct Pigment {
    let rgb: [Double] // encoded sRGB
    var alpha = 1.0
    var clipped = false
    static func clamp(_ x: Double) -> Double { min(1,max(0,x)) }
    static func linear(_ x: Double) -> Double {
        x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4)
    }
    static func encode(_ x: Double) -> Double {
        clamp(x <= 0.0031308 ? 12.92*x : 1.055*pow(x,1/2.4)-0.055)
    }
    static func dot(_ a:[Double], _ b:[Double]) -> Double {
        a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
    }
    var hex: String {
        "#" + (rgb + (alpha < 1 ? [alpha] : [])).map { String(format:"%02X", Int(($0*255).rounded())) }.joined()
    }
    func mix(_ target:Double,_ fraction:Double) -> Pigment {
        Pigment(rgb:rgb.map { $0*(1-fraction)+target*fraction },alpha:alpha)
    }
    func contrast(_ background:Double) -> Double {
        let composite = mix(background,1-alpha)
        let y = Self.dot(composite.rgb.map(Self.linear),[0.2126,0.7152,0.0722])
        return background == 0 ? (y+0.05)/0.05 : 1.05/(y+0.05)
    }
    // Machado et al. (2009), severity 1, applied in linear light.
    static let matrices = [
        [[0.152286,1.052583,-0.204868],[0.114503,0.786281,0.099216],[-0.003882,-0.048116,1.051998]],
        [[0.367322,0.860646,-0.227968],[0.280085,0.672501,0.047413],[-0.011820,0.042940,0.968881]],
        [[1.255528,-0.076749,-0.178779],[-0.078411,0.930809,0.147602],[0.004733,0.691367,0.303900]]
    ]
    func simulate(_ i:Int) -> Pigment {
        let light = rgb.map(Self.linear)
        return Pigment(rgb: Self.matrices[i].map { Self.encode(Self.dot(light,$0)) },alpha:alpha)
    }
    static func parse(_ input:String) -> Pigment? {
        let s = input.lowercased().trimmingCharacters(in:.whitespacesAndNewlines)
        var h = s.hasPrefix("#") ? String(s.dropFirst()) : s
        if [3,4,6,8].contains(h.count), h.allSatisfy({$0.isHexDigit}) {
            if h.count < 5 { h = h.map { String(repeating:String($0),count:2) }.joined() }
            let v = stride(from:0,to:h.count,by:2).map { Double(Int(h.dropFirst($0).prefix(2),radix:16)!)/255 }
            return Pigment(rgb:Array(v.prefix(3)),alpha:v.count == 4 ? v[3] : 1)
        }
        guard let start = s.firstIndex(of:"("), s.last == ")" else { return nil }
        let kind = s[..<start]
        let body = String(s[start...].dropFirst().dropLast())
        let parts = body.components(separatedBy:"/")
        var values:[String]
        if body.contains(",") {
            guard kind != "oklch", parts.count == 1 else { return nil }
            values = body.components(separatedBy:",").map { $0.trimmingCharacters(in:.whitespacesAndNewlines) }
        } else {
            guard parts.count <= 2 else { return nil }
            values = parts[0].split(whereSeparator:{$0.isWhitespace}).map(String.init)
            guard values.count == 3 else { return nil }
            if parts.count == 2 { values.append(parts[1].trimmingCharacters(in:.whitespacesAndNewlines)) }
        }
        func number(_ token:String,_ unit:Double = 1,_ percent:Double = 1) -> Double? {
            let pct = token.hasSuffix("%")
            let raw = pct ? String(token.dropLast()) : token
            guard raw.allSatisfy({"0123456789.e+-".contains($0)}), let n = Double(raw), n.isFinite else { return nil }
            return pct ? n/100*percent : n/unit
        }
        guard (3...4).contains(values.count), let alpha = number(values.count == 4 ? values[3] : "1") else { return nil }
        if kind == "rgb" || kind == "rgba" {
            let rgb = values.prefix(3).compactMap { number($0,255) }
            guard rgb.count == 3 else { return nil }
            return Pigment(rgb:rgb.map(clamp),alpha:clamp(alpha),clipped:rgb != rgb.map(clamp) || alpha != clamp(alpha))
        }
        guard kind == "oklch", let l = number(values[0]), let c = number(values[1],1,0.4) else { return nil }
        var hue = values[2] == "none" ? "0" : values[2]
        var turn = 360.0
        for (suffix,scale) in [("grad",400.0),("deg",360.0),("rad",2*Double.pi),("turn",1.0)] where hue.hasSuffix(suffix) {
            hue.removeLast(suffix.count)
            turn = scale
            break
        }
        guard !hue.contains("%"),let angle = number(hue) else { return nil }
        let theta = angle.truncatingRemainder(dividingBy:turn)/turn*2*Double.pi
        let a = max(0,c)*cos(theta), b = max(0,c)*sin(theta)
        let L = clamp(l)
        let cones = [L+0.3963377773761749*a+0.2158037573099136*b,
                     L-0.1055613458156586*a-0.0638541728258133*b,
                     L-0.0894841775298119*a-1.2914855480194092*b].map { $0*$0*$0 }
        let linearRGB = [[4.076741661347994,-3.307711590408193,0.230969929060199],
                         [-1.268438004092176,2.609757400663371,-0.341319396571195],
                         [-0.004196086541837,-0.703418614459449,1.707614701001286]].map { dot($0,cones) }
        guard linearRGB.allSatisfy({$0.isFinite}) else { return nil }
        let outside = linearRGB.contains { $0 < -0.0000001 || $0 > 1.0000001 }
        return Pigment(rgb:linearRGB.map(encode),alpha:clamp(alpha),clipped:outside || L != l || c < 0 || alpha != clamp(alpha))
    }
}
