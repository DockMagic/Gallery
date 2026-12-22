import SwiftUI
import DockMagicKit

let ink = Color(red:0.12,green:0.23,blue:0.20)
let paper = Color(red:1,green:0.979,blue:0.91)
let sage = Color(red:0.21,green:0.45,blue:0.34)
let dyes = [Color(red:0.76,green:0.43,blue:0.06),sage,Color(red:0.62,green:0.26,blue:0.48)]

func wash(_ g:inout GraphicsContext,_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ a:Double,_ color:Color) {
    var b = g
    b.translateBy(x:x,y:y)
    b.rotate(by:.radians(a))
    b.fill(Path(ellipseIn:CGRect(x:-w/2,y:-h/2,width:w,height:h)),with:.color(color))
}
func flower(_ g:inout GraphicsContext,_ x:Double,_ y:Double,_ r:Double,_ color:Color) {
    for i in 0..<6 {
        let a = Double(i)*1.0472
        wash(&g,x+cos(a)*r*0.54,y+sin(a)*r*0.54,r,r*0.67,a,color.opacity(0.84))
    }
    wash(&g,x,y,r*0.65,r*0.65,0,paper)
    wash(&g,x,y,r*0.42,r*0.42,0,dyes[0])
}
struct Garden:View {
    var levels:[Int]
    var t = 0.0
    var body:some View {
        Canvas { g,s in
            let w = s.width,h = s.height
            let ids = levels.indices.filter{levels[$0] >= 0}
            let unit = min(h,w/Double(max(ids.count,1))*1.9)
            for (slot,i) in ids.enumerated() {
                var b = g
                let x = w*(Double(slot)+0.5)/Double(ids.count)
                b.translateBy(x:x,y:h)
                b.scaleBy(x:unit/100,y:unit/100)
                b.rotate(by:.radians(0.046*sin(t*1.4+Double(i)*2)))
                let n = levels[i]
                let dye = dyes[i]
                for j in 0..<3 {
                    var p = b
                    let side = Double(j-1)
                    p.rotate(by:.radians(side*0.29-0.07))
                    let length = 48+Double(n)*11-abs(side)*17+side*5
                    var stem = Path()
                    stem.move(to:.zero)
                    stem.addQuadCurve(to:CGPoint(x:0,y:-length),control:CGPoint(x:6,y:-length*0.56))
                    p.stroke(stem,with:.color(ink.opacity(0.78)),lineWidth:2.4)
                    for k in 0..<3 {
                        let sign:Double = k%2 == 0 ? -1 : 1
                        let y = -length*(0.22+0.23*Double(k))
                        let width:Double = [5,16,9][i]
                        wash(&p,3+sign*7,y,width,25,sign*0.64,sage.opacity(0.72))
                        wash(&p,2+sign*6,y-2,width*0.7,22,sign*0.66,Color.yellow.opacity(0.23))
                    }
                    if j == 1 || n >= 2 {
                        if n == 0 { wash(&p,0,-length,8,14,0,sage); continue }
                        let r = Double(n)*2+5
                        if i == 2 { flower(&p,0,-length,r+2,dye) }
                        else if i == 1 {
                            for k in 0..<5 {
                                wash(&p,4+Double(k),-length+Double(k)*4,r,8,0.3,dyes[0].opacity(0.78))
                            }
                            wash(&p,-4,-length,r*1.6,r*2,-0.7,sage.opacity(0.86))
                        } else {
                            for k in 0..<7 {
                                let d:Double = k%2 == 0 ? -1 : 1
                                wash(&p,d*3,-length+Double(k)*3-9,r*0.69,r*1.26,d*0.52,dye.opacity(0.82))
                            }
                        }
                    }
                }
                if n == 3 {
                    for k in 0..<4 {
                        let f = (t*0.23+Double(k)*0.25).truncatingRemainder(dividingBy:1)
                        wash(&b,17*cos(Double(k)*3+f)+f*9,-57-f*41,5,5,0,dyes[0].opacity(sin(f * .pi)))
                    }
                }
            }
        }.clipped()
    }
}
struct Page:View {
    var body:some View {
        Canvas { g,s in
            for i in 0..<18 {
                let a = Double(i)
                wash(&g,s.width*(0.84+0.15*sin(a)),s.height*(0.04+0.07*cos(a)),s.width*0.56,s.height*0.21,a*0.04,dyes[i%3].opacity(0.048))
                wash(&g,s.width*0.16,s.height,s.width*0.87,s.height*0.22,sin(a)*0.3,sage.opacity(0.027))
            }
        }.background(paper)
    }
}
struct MeadowTile:View {
    let c:TileContext
    @ObservedObject var model = MeadowModel.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let m = c.isPreview ? MeadowState.example(c.previewState,c.previewExample) : model.value
            let row = m.days[m.dates(tick.date)[0].0] ?? missing
            let index = m.worst(row)
            let name = index.map{plants[$0]} ?? "Pollen"
            let level = index.map{rank(row[$0]!)}
            let word = level.map{words[$0]} ?? (m.picked.isEmpty ? "Off" : m.city != nil ? "N/A" : c.previewState == .loading || (!c.isPreview && model.busy) ? "…" : c.previewState == .failed || (!c.isPreview && !model.message.isEmpty) ? "Retry" : "City")
            let small = c.tier == .glyph
            let w = c.size.width,h = c.size.height
            let levels = row.indices.map { i in
                small ? (i == (index ?? 2) ? (level ?? 0) : -1) : (m.picked.contains(i) ? row[i].map(rank) ?? 0 : -1)
            }
            let stacked = w < h*1.48 && !small
            let layout = stacked ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:0))
            layout {
                if !m.picked.isEmpty {
                    Group {
                        if level == nil || level == 0 { Garden(levels:levels) }
                        else { DMAnimation(c,fps:8) { seconds in Garden(levels:levels,t:seconds) } }
                    }
                        .frame(width:stacked ? w*0.86 : small ? w*0.37 : w*0.47,height:stacked ? h*0.53 : h*0.88)
                }
                Group {
                    VStack(spacing:0) {
                        if !small && !stacked {
                            Text(m.stale ? "Saved" : m.city == nil && word == "City" ? "Set" : level == 0 ? "Pollen" : name)
                                .font(.system(size:min(23,h*0.29),weight:.medium,design:.serif))
                        }
                        Text(word).font(.system(size:small ? 12 : min(36,h*0.39),weight:.bold,design:.serif))
                            .foregroundStyle(level == 3 ? Color(red:0.61,green:0.18,blue:0.12) : ink)
                    }.lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth:.infinity).padding(.trailing,stacked ? 0 : 3)
                }
            }.frame(width:w,height:h).foregroundStyle(ink).background(Page())
            .overlay(c.isHovered ? Color.white.opacity(0.2) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius:h*0.21))
            .overlay(RoundedRectangle(cornerRadius:h*0.21).strokeBorder(c.isPopupOpen ? sage : c.isHovered ? dyes[0] : .clear,lineWidth:2))
            .scaleEffect(c.isPressed ? 0.91 : 1)
            .tileValue(name+" "+word)
        }.dmRefresh { if !c.isPreview { await model.refresh() } }
    }
}
