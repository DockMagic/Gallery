import DockMagicKit
import SwiftUI

func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

enum Finish {
    static let ivory = 0xfff5df
    static let secondary = 0xe3d8c6
}

struct FeltAndKeysSkin: DockSkin {
    let id = "felt-and-keys"
    let name = "Felt and Keys"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   selected: ink(0xffdbab).opacity(0.12), text: ink(Finish.ivory),
                   secondaryText: ink(Finish.secondary), separator: ink(0x948779))
    }
    func background(_ c: SkinContext) -> some View { Piano(c: c) }
}

enum Phrase {
    static func depth(_ seconds: Double, _ note: Int) -> Double {
        let t = seconds - Double(note)*0.14
        let u = max(0, min(1, t/0.15, (0.68-t)/0.38))
        return u*u*(3-2*u)
    }
    static func sweep(_ seconds: Double) -> Double? {
        let f = seconds.truncatingRemainder(dividingBy: 21)/5.8
        return f < 1 ? f : nil
    }
}

struct Manual {
    let rect: CGRect
    var count: Int { max(1, Int((rect.width / 8).rounded())) }
    var pitch: CGFloat { rect.width / CGFloat(count) }
    func chord(_ tile: CGRect) -> [Int] {
        let mid = Int((tile.midX-rect.minX)/pitch)
        return [mid-2,mid,mid+2].filter {
            (0..<count).contains($0) && abs(rect.minX+(CGFloat($0)+0.5)*pitch-tile.midX) <= tile.width/2
        }
    }

    func draw(_ g: inout GraphicsContext, notes: [Int] = [], time: Double? = nil) {
        let x = rect.minX, y = rect.minY, h = rect.height
        let felt = min(2.2,h*0.24)
        func shade(_ colors: [Int], _ top: CGFloat, _ height: CGFloat) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors:colors.map(ink)),startPoint:CGPoint(x:x,y:top),endPoint:CGPoint(x:x,y:top+height))
        }
        if time == nil {
            g.fill(Path(rect),with:.color(ink(0x201919)))
            g.fill(Path(CGRect(x:x,y:y,width:rect.width,height:felt)),with:shade([0xbf1028,0xff4450],y,felt))
        }
        let top = y+felt, length = h-felt
        var naturals = Path(), sharps = Path(), bevels = Path()
        for i in time == nil ? Array(0..<count) : notes {
            let left = x+CGFloat(i)*pitch
            let key = CGRect(x:left+0.45,y:top,width:pitch-0.9,height:length)
            let shape = Path(roundedRect:key,cornerRadius:0.7)
            if let n = notes.firstIndex(of:i) {
                let d = Phrase.depth(time ?? 2,n)
                g.fill(Path(key),with:.color(ink(0x33151a)))
                let face = key.insetBy(dx:0,dy:length*d*0.14).offsetBy(dx:0,dy:length*d*0.14)
                g.fill(Path(roundedRect:face,cornerRadius:0.7),with:shade([0xbb6829,0xffc265,0xffda90],face.minY,face.height))
                g.fill(shape,with:.color(ink(0x8b1522).opacity(d*0.65)))
            } else { naturals.addPath(shape) }
            for j in [i,i+1] where j > 0 && j < count && j%7 != 3 && j%7 != 0 {
                if time == nil && j == i { continue }
                let sharp = CGRect(x:x+(CGFloat(j)-0.28)*pitch,y:top,width:pitch*0.56,height:length*0.63)
                sharps.addRoundedRect(in:sharp,cornerSize:CGSize(width:0.6,height:0.6))
                bevels.addRect(CGRect(x:sharp.minX+0.6,y:sharp.maxY-1.4,width:sharp.width-1.2,height:0.65))
            }
        }
        g.fill(naturals,with:shade([0x948b80,0xe1d7c6,0xfff8e7,0xbbb0a1],top,length))
        g.fill(sharps,with:shade([0x080709,0x25242a,0x030305],top,length*0.63))
        g.fill(bevels,with:.color(ink(0x585455)))
    }
}

private struct Piano: View {
    let c: SkinContext
    @State private var attack = Date.distantPast
    var focus: Int? { c.pressedIndex ?? c.hoveredIndex }
    var side: Bool { c.edge != .bottom }
    var body: some View {
        let w = c.size.width, h = c.size.height
        let tile = focus.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        let end = min(w, c.separator?.minX ?? c.addButton?.minX ?? w)
        let depth = min(11,h*0.145)
        let free = h - max(c.settingsButton?.maxY ?? 0,c.addButton?.maxY ?? 0)
        let foot = min(11,max(0,free))
        let main = Manual(rect:side
            ? CGRect(x:4,y:h-foot,width:w-8,height:foot)
            : CGRect(x:4,y:h-depth,width:max(1,end-5),height:depth))
        let active: Manual = {
            guard side, let tile else { return main }
            let limit = min(c.separator?.minY ?? h, c.occupied.filter { $0.minY >= tile.maxY }.map { $0.minY }.min() ?? h)
            let bottom = min(limit, tile.maxY + 3.5)
            return Manual(rect:CGRect(x:6,y:bottom-8,width:w-12,height:8))
        }()
        let notes = tile.map { active.chord($0) } ?? []
        ZStack {
            LinearGradient(stops:[
                .init(color:ink(0x49494e),location:0),
                .init(color:ink(0x232429),location:0.05),
                .init(color:ink(0x111216),location:0.39),
                .init(color:ink(0x050507),location:0.41),
                .init(color:ink(0x101013),location:1)
            ],startPoint:.top,endPoint:.bottom)
            Canvas { g,s in
                let area = CGRect(origin:.zero,size:s)
                let a = CGPoint(x:0,y:0)
                let b = CGPoint(x:side ? w : w*0.92,y:side ? h : w*0.33)
                let gloss = Gradient(stops:[(0.0,0.01),(0.12,0.13),(0.18,0.025),(0.20,0.07),(0.22,0.0),(0.69,0.0),(0.8,0.095),(0.94,0.0),(1,0.065)].map { .init(color:Color.white.opacity($0.1), location:$0.0) })
                g.fill(Path(area),with:.linearGradient(gloss,startPoint:a,endPoint:b))
                g.stroke(Path(roundedRect:area.insetBy(dx:0.5,dy:0.5),cornerRadius:4),with:.color(.white.opacity(0.25)),lineWidth:1)
                func plate(_ r: CGRect,_ lit: Bool,_ down: Bool) {
                    let shape = Path(roundedRect:r.insetBy(dx:0.6,dy:0.6),cornerRadius:min(9,r.height/4))
                    g.fill(shape,with:.color(.black.opacity(0.32)))
                    if lit {
                        let wash = Gradient(colors:[ink(0xf8d7a5).opacity(down ? 0.35 : 0.23),ink(0x741525).opacity(0.22),ink(0xce3242).opacity(0.38)])
                        g.fill(shape,with:.linearGradient(wash,startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
                        g.stroke(shape,with:.color(ink(0xffdb99)),lineWidth:1.6)
                    }
                }
                for (i,r) in c.tiles.enumerated() { plate(r,i == focus,i == c.pressedIndex) }
                for (r,k) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    if let r { plate(r,c.hoveredControl == k || c.pressedControl == k,c.pressedControl == k) }
                }
                if !side || foot >= 6 { main.draw(&g,notes:side ? [] : notes) }
                if side && tile != nil { active.draw(&g,notes:notes) }
                if !side && w-end > 15 {
                    let d = min(depth,free)
                    if d >= 5 { Manual(rect:CGRect(x:end+1,y:h-d,width:w-end-5,height:d)).draw(&g) }
                }
            }
            DMAnimation(c,fps:12) { t in
                Canvas { g,s in
                    if let f = Phrase.sweep(t) {
                        let extent = side ? h : w
                        let center = (f*1.6-0.3)*extent
                        let span = min(160,extent*0.23)
                        let p = CGPoint(x:side ? w : center-span,y:side ? center-span : 0)
                        let q = CGPoint(x:side ? 0 : center+span,y:side ? center+span : min(span,h))
                        let light = Gradient(colors:[.clear,.white.opacity(0.035),.white.opacity(0.115),.white.opacity(0.015),.clear])
                        g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(light,startPoint:p,endPoint:q))
                    }
                    let age = Date().timeIntervalSince(attack)
                    if age < 1 && !notes.isEmpty { active.draw(&g,notes:notes,time:age) }
                }
            }
        }
        .onChange(of:focus) { _,_ in attack = Date() }
    }
}
