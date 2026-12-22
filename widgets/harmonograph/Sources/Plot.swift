import SwiftUI
import DockMagicKit
import AppKit

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
    }
}
let inks = [0x163e78,0x116055,0x952d47,0x613379,0x302721]
let papers = [0xfff4d9,0xfafaf7,0xcee4df,0xf4d3c4,0xdec8a3]
let limits = [50...200,50...500,0...360,0...100]
struct Score: Codable, Equatable {
    var values = [100,405,90,32]
    var ink = 0
    var paper = 0
    var step = 12000
    static func decode(_ str:String) -> Score {
        guard let s = try? JSONDecoder().decode(Self.self,from:Data(str.utf8)),
              s.values.count == 4, zip(limits,s.values).allSatisfy({$0.contains($1)}),
              inks.indices.contains(s.ink), papers.indices.contains(s.paper),
              (0...12000).contains(s.step) else { return Score() }
        return s
    }
    static func surprise() -> Score {
        let a = [75,100,125].randomElement()!
        let n = Int.random(in:2...3)
        let b = a == 125 ? n : Int.random(in:2...4)
        return Score(values:[a,a*b+[4,5,6,9].randomElement()!,Int.random(in:0..<360),Int.random(in:12...65)])
    }
    // Two opposing circular swings with independent decay.
    func position(_ i:Int) -> CGPoint {
        let u = Double(i)/12000
        let t = u*40*Double.pi
        let a = t*Double(values[0])/100
        let b = Double(values[2])*Double.pi/180-t*Double(values[1])/100
        let d = u*Double(values[3])/100
        let r = 254*exp(-d), s = 201*exp(-2.4*d)
        return CGPoint(x:500+r*cos(a)+s*cos(b),y:500-r*sin(a)-s*sin(b))
    }
}

final class PrintPlate {
    let ctx: CGContext
    var count = 0
    let score: Score
    let blank: CGImage
    init(_ s:Score, pixels:Int = 860, sheetImage:CGImage? = nil) {
        score = s
        ctx = CGContext(data:nil,width:pixels,height:pixels,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        let k = CGFloat(pixels)/1000
        ctx.translateBy(x:0,y:CGFloat(pixels))
        ctx.scaleBy(x:k,y:-k)
        let sheet = CGRect(x:0,y:0,width:1000,height:1000)
        if let sheetImage {
            blank = sheetImage
            ctx.saveGState()
            ctx.translateBy(x:0,y:1000)
            ctx.scaleBy(x:1,y:-1)
            ctx.draw(sheetImage,in:sheet)
            ctx.restoreGState()
        } else {
            ctx.setFillColor(Color(rgb:papers[s.paper]).cgColor!)
            ctx.fill(sheet)
            var seed:UInt32 = 83
            func random() -> Double {
                seed = seed &* 1664525 &+ 1013904223
                return Double(seed)/4294967296
            }
            for j in 0..<2 {
                ctx.setFillColor(CGColor(gray:CGFloat(j),alpha:j == 0 ? 0.066 : 0.32))
                for _ in 0..<42000 {
                    ctx.fill(CGRect(x:random()*1000,y:random()*1000,width:1+random()*3,height:0.5+random()))
                }
            }
            blank = ctx.makeImage()!
        }
        ctx.setStrokeColor(Color(rgb:inks[s.ink]).cgColor!)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
    }
    func advance(_ end:Int) -> CGImage {
        var p = score.position(count)
        while count < end {
            let stop = min(count+5,end)
            ctx.move(to:p)
            var distance = 0.0
            for i in (count+1)...stop {
                let q = score.position(i)
                distance += hypot(q.x-p.x,q.y-p.y)
                ctx.addLine(to:q)
                p = q
            }
            let slow = exp(-distance/Double(stop-count)/6)
            ctx.setAlpha(0.56+0.43*slow)
            ctx.setLineWidth(1.55+0.85*slow)
            ctx.strokePath()
            count = stop
        }
        return ctx.makeImage()!
    }
    static func png(_ s:Score) -> Data? {
        NSBitmapImageRep(cgImage:PrintPlate(s,pixels:2400).advance(s.step)).representation(using:.png,properties:[:])
    }
}

@MainActor final class Machine: ObservableObject {
    static let shared = Machine()
    @Published var score = Score()
    @Published var running = false
    @Published var notice = ""
    var plate:PrintPlate
    var picture:CGImage
    var last:Double?
    var carry = 0.0
    var revision = 0
    var writing = false
    init(_ sample:Score? = nil) {
        let initial = sample ?? Score()
        plate = PrintPlate(initial)
        picture = plate.advance(initial.step)
        score = initial
        if sample == nil {
            Task {
                if let raw = try? await DM.storageGet("plot"), revision == 0 {
                    render(Score.decode(raw))
                }
            }
        }
    }
    func render(_ s:Score) {
        plate = PrintPlate(s,sheetImage:s.paper == score.paper ? plate.blank : nil)
        picture = plate.advance(s.step)
        score = s
    }
    func persist() {
        revision += 1
        guard !writing else {return}
        writing = true
        Task {
            while true {
                let version = revision
                do {
                    let data = try JSONEncoder().encode(score)
                    try await DM.storageSet("plot",String(decoding:data,as:UTF8.self))
                } catch { notice = "Could not store settings" }
                if version == revision {break}
            }
            writing = false
        }
    }
    func change(_ s:Score) {
        running = false
        notice = ""
        var next = s
        if next.values != score.values {next.step = 12000}
        render(next)
        persist()
    }
    func start() {
        notice = ""
        if score.step == 12000 {
            var s = score
            s.step = 0
            render(s)
        }
        last = nil
        carry = 0
        running = true
        persist()
    }
    func pause() {
        if running {running = false; persist()}
    }
    func tick(_ now:Double) {
        guard running else {return}
        defer {last = now}
        guard let last else {return}
        carry += min(0.12,max(0,now-last))*300
        let n = Int(carry/5)*5
        guard n>0 else {return}
        carry -= Double(n)
        let old = score.step
        let end = min(12000,old+n)
        picture = plate.advance(end)
        score.step = end
        if end == 12000 {pause()}
        else if old/900 != end/900 {persist()}
    }
    func save() {
        pause()
        notice = "Preparing print"
        let snapshot = score
        Task {
            guard let data = PrintPlate.png(snapshot) else {notice = "Export failed";return}
            do {
                _ = try await DM.saveFile(name:"Harmonograph.png",data:data)
                notice = ""
            } catch {notice = "Picture not saved"}
        }
    }
}
