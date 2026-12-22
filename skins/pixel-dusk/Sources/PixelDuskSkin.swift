import SwiftUI
import DockMagicKit

func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

enum Sky: Int {
    case day, dusk, night
    static func at(_ hour: Int) -> Sky {
        switch hour {
        case 6..<17: return .day
        case 17..<21: return .dusk
        default: return .night
        }
    }
    var bands: [Int] {
        switch self {
        case .day: return [0x193451,0x234765,0x305675,0x406584,0x537991,0x73929b]
        case .dusk: return [0x321942,0x522351,0x742952,0x9e3951,0xd15a42,0xff953d]
        case .night: return [0x060d27,0x0b1536,0x111e48,0x192956,0x253967,0x435881]
        }
    }
}

struct PixelDuskSkin: DockSkin {
    let id = "pixel-dusk"
    let name = "Pixel Dusk"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .black.opacity(0.15),
                   selected: .black.opacity(0.1), text: .white, secondaryText: ink(0xf3eaff),
                   separator: ink(0xc9bdda))
    }
    func background(_ c: SkinContext) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            let sky = Sky.at(Calendar.current.component(.hour, from: clock.date))
            let city = City(c, sky)
            ZStack {
                Canvas { g, _ in city.paint(&g) }
                DMAnimation(c, fps: 8) { time in
                    Canvas { g, _ in city.lights(&g, time) }
                }
                Canvas { g, _ in city.frame(&g, c) }
            }
        }
    }
}

struct City {
    let sky: Sky
    let size: CGSize
    let side: Bool
    let blocks: [CGRect]
    let controls: [CGRect]
    let tiles: [CGRect]
    var masonry: [(CGRect, Int)] = []
    var fixtures: [CGRect] = []
    var panes: [CGRect] = []

    init(_ c: SkinContext, _ sky: Sky) {
        self.init(sky, c.size, c.edge != .bottom, c.tiles,
                  [c.separator,c.pinButton,c.settingsButton,c.addButton].compactMap { $0 })
    }

    init(_ sky: Sky, _ size: CGSize, _ side: Bool, _ tiles: [CGRect], _ controls: [CGRect]) {
        self.sky = sky
        self.size = size
        self.side = side
        self.tiles = tiles
        self.controls = controls
        if side {
            var rows = tiles.map { CGRect(x:0, y:$0.minY, width:size.width, height:$0.height) }
            let start = rows.map(\.maxY).max() ?? 0
            if size.height > start {
                rows.append(CGRect(x:0,y:start,width:size.width,height:size.height-start))
            }
            blocks = rows
        } else {
            blocks = [CGRect(origin:.zero,size:size)]
        }
        for (i,r) in blocks.enumerated() where r.height >= 12 && r.width >= 18 {
            build(r,i)
        }
    }

    mutating func build(_ r: CGRect,_ seed: Int) {
        let p: CGFloat = r.height >= 42 ? 2 : 1.5
        let n = Int((r.width/p).rounded(.up))
        let dark = 0x100f26
        func rect(_ x:Int,_ y:Int,_ w:Int,_ h:Int) -> CGRect {
            CGRect(x: CGFloat(x)*p,y: r.maxY-CGFloat(y)*p,width: CGFloat(w)*p,height: CGFloat(h)*p)
        }
        let heights = [4,6,3,5,4,3,6,4,5,3,4]
        var x = 0
        var k = seed*3
        var roofs: [CGRect] = []
        while x < n {
            let span = [9,7,10,8,6,11,8][k%7]
            var w = min(n-x, max(9,span))
            if n-x-w < (side ? 10 : 6) { w = n-x }
            let footprint = rect(x,1,w,1)
            let buttons = controls.contains { $0.minX < footprint.maxX && $0.maxX > footprint.minX && $0.maxY > r.minY && $0.minY < r.maxY }
            let h = max(1,min(heights[k%11],Int(r.height*0.22/p),buttons ? 2+k%2 : 6))
            let roof = rect(x,h,w,h).intersection(r)
            roofs.append(roof)
            masonry.append((roof,dark))
            masonry.append((rect(x,h,w,1).intersection(r),0x2b203f))
            if w >= 5 && !buttons {
                let vent = rect(x+1,h+1,3,1)
                roofs.append(vent)
                masonry.append((vent,dark))
                for a in stride(from: 1, to: w-1, by: 3) {
                    for b in stride(from: 2, to: h, by: 2) {
                        panes.append(rect(x+a,b,2,1))
                    }
                }
            }
            x += w
            k += 1
        }
        guard !side || seed < tiles.count else { return }
        // Reserve the full label area. Only use inter-tile gaps and outer gutters.
        var occupied = tiles.filter { $0.intersects(r) }.map {
            $0.insetBy(dx:min(side ? 6 : 4,$0.width/4),dy:0)
        } + controls
        if !side, let start = controls.map(\.minX).min(), start < r.maxX {
            occupied.append(CGRect(x:start,y:0,width:r.maxX-start,height:r.height))
        }
        var cursor: CGFloat = 0
        var gaps: [CGRect] = []
        for item in occupied.filter({ $0.intersects(r) }).sorted(by: { $0.minX < $1.minX }) {
            if item.minX > cursor {
                gaps.append(CGRect(x:cursor,y:r.minY,width:item.minX-cursor,height:r.height))
            }
            cursor = max(cursor,item.maxX)
        }
        if cursor < r.maxX { gaps.append(CGRect(x:cursor,y:r.minY,width:r.maxX-cursor,height:r.height)) }
        if side && seed%2 == 1 { gaps.reverse() }
        for gap in gaps {
            let tower = fixtures.count%2 == 0
            let sprite = tower ?
                ["..##..",".####.","######",".####.",".####.",".####.",".####.",".#..#.",".#..#."] :
                ["...*..",".#####","...#..","######","...#..","..###.","..#.#."]
            let unit = min(2, floor(gap.width/3)/2, floor((r.height*0.56)/CGFloat(sprite.count)*2)/2)
            guard unit >= 1 else { continue }
            let left = gap.minX + floor((gap.width-6*unit)/2)
            let base = roofs.filter { $0.maxX > left && $0.minX < left+6*unit }.map(\.minY).min() ?? r.maxY
            let height = CGFloat(sprite.count)*unit
            let bounds = CGRect(x:left,y:base-height,width:6*unit,height:height)
            guard r.contains(bounds), !occupied.contains(where: { $0.intersects(bounds) }),
                  !fixtures.contains(where: { $0.maxY > r.minY && abs($0.midX-bounds.midX) < 50 }) else { continue }
            fixtures.append(bounds)
            masonry.append((CGRect(x:left,y:base,width:6*unit,height:r.maxY-base),dark))
            for (row,line) in sprite.enumerated() {
                for (col,ch) in line.enumerated() where ch != "." {
                    let square = CGRect(x:left+CGFloat(col)*unit,y:bounds.minY+CGFloat(row)*unit,width:unit,height:unit)
                    let highlight = tower && col == 1 && (3...5).contains(row)
                    masonry.append((square,ch == "*" ? 0xea815a : (highlight ? 0x50324e : dark)))
                }
            }
            if side { break }
        }
    }

    func paint(_ g: inout GraphicsContext) {
        let palette = sky.bands.map(ink)
        g.fill(Path(CGRect(origin:.zero,size:size)),with:.color(palette[0]))
        for r in blocks where r.width>0 {
            for i in 1..<6 {
                let y = r.minY + (r.height * [0,0.16,0.32,0.46,0.57,0.68][i]).rounded()
                g.fill(Path(CGRect(x:0,y:y,width:r.width,height:r.maxY-y)),with:.color(palette[i]))
                var checker = Path()
                for j in stride(from: i%2*2,to: Int(r.width)-1,by:4) {
                    checker.addRect(CGRect(x:CGFloat(j),y:y-2,width:2,height:2))
                }
                g.fill(checker,with:.color(palette[i]))
            }
        }
        if sky != .dusk {
            for (index,r) in blocks.enumerated() where r.width >= 32 && r.height >= 28 {
                for j in stride(from: 0, to: Int(r.width)-30, by: 94) {
                    let x = CGFloat(j + (index%2==0 ? 10 : 22))
                    let y = r.minY + CGFloat(5 + (j/94 + index)%2*4)
                    var shape = Path()
                    if sky == .night {
                        shape.addRect(CGRect(x:x,y:y+2,width:6,height:2))
                        shape.addRect(CGRect(x:x+2,y:y,width:2,height:6))
                    } else {
                        shape.addRect(CGRect(x:x-6,y:y+2,width:16,height:2))
                        shape.addRect(CGRect(x:x,y:y,width:6,height:2))
                    }
                    if controls.contains(where: { $0.intersects(shape.boundingRect) }) { continue }
                    g.fill(shape,with:.color(Color.white.opacity(sky == .night ? 0.30 : 0.17)))
                }
            }
        }
        for (rect,color) in masonry { g.fill(Path(rect),with:.color(ink(color))) }
        for tile in blocks {
            g.fill(Path(tile),with:.color(ink(0x090921).opacity(sky == .night ? 0.03 : (sky == .day ? 0.32 : 0.49))))
        }
    }

    static func on(_ i:Int,_ t:Double) -> Bool {
        let step = (Int(t)+i*13)/51
        return (i*23+step*7)%17 < 6
    }
    static func comet(_ t:Double) -> Double? {
        let phase = t.truncatingRemainder(dividingBy: 97)
        return phase < 8 ? phase/8 : nil
    }
    func lights(_ g: inout GraphicsContext,_ t:Double) {
        var path = Path()
        for (i,pane) in panes.enumerated() where Self.on(i,t) { path.addRect(pane) }
        g.fill(path,with:.color(ink(0xffc067).opacity(side ? 0.43 : 0.69)))
        guard let f = Self.comet(t), !blocks.isEmpty else { return }
        let count = side ? tiles.count : blocks.count
        guard count > 0 else { return }
        let r = blocks[Int(t/97)%count]
        guard r.width>=28 && r.height>=20 else { return }
        let end = side ? r.width : controls.map(\.minX).min() ?? r.width
        guard end >= 28 else { return }
        let x = (f*(end-26)/2).rounded()*2
        let y = r.minY+2+(f*min(6,r.height/5)/2).rounded()*2
        for i in 0...10 {
            let d: CGFloat = i==10 ? 4 : 2
            let pixel = CGRect(x:x+CGFloat(i*2),y:y+CGFloat(i/4*2),width:d,height:d)
            g.fill(Path(pixel),with:.color(ink(0xffefbc).opacity(Double(i+1)*0.031)))
        }
    }

    func frame(_ g: inout GraphicsContext,_ c:SkinContext) {
        guard let i = c.pressedIndex ?? c.hoveredIndex, tiles.indices.contains(i) else { return }
        let r = tiles[i].integral.insetBy(dx:-1,dy:-1).intersection(CGRect(origin:.zero,size:size))
        let s: CGFloat = 2.5
        var path = Path()
        for a in [false,true] {
            let y = a ? r.maxY-s : r.minY
            let x = a ? r.maxX-s : r.minX
            path.addRect(CGRect(x:r.minX+3*s,y:y,width:r.width-6*s,height:s))
            path.addRect(CGRect(x:x,y:r.minY+3*s,width:s,height:r.height-6*s))
            for b in [false,true] {
                for j in 1...2 {
                    let dx = CGFloat(j)*s
                    let dy = CGFloat(3-j)*s
                    path.addRect(CGRect(x:x+(a ? -dx : dx),y:(b ? r.maxY-s-dy : r.minY+dy),width:s,height:s))
                }
            }
        }
        g.fill(path,with:.color(c.pressedIndex == nil ? ink(0xffda85) : .white))
    }
}
