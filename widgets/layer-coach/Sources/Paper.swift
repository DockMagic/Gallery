import SwiftUI

extension Color {
    init(_ rgb:Int) {
        self.init(red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255)
    }
}
let ink = Color(0x263139), paper = Color(0xFFF2D8), sea = Color(0x166961), coral = Color(0xCE4532), gold = Color(0xFFB836)

struct Figure:View {
    let look:Outfit
    var delay = 0.0
    var animate = true
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { g in
            ZStack {
                drawing(.base)
                ForEach(Array(look.pieces.enumerated()), id: \.element) { index, piece in
                    drawing(piece)
                        .modifier(Placement(piece:piece, height:g.size.height,
                                            delay:delay + Double(index)*0.105,
                                            moving:animate && !reduce))
                        .transition(.identity)
                }
            }
            .shadow(color:.black.opacity(0.23),radius:g.size.height*0.009,x:g.size.height*0.012,y:g.size.height*0.021)
        }
        .aspectRatio(0.72,contentMode:.fit)
        .accessibilityLabel(look.label + (look.hat ? " and scarf" : "") + (look.shades ? " and sunglasses" : ""))
    }
    func drawing(_ piece:PaperPiece)->some View {
        Canvas { ctx,size in
            ctx.scaleBy(x:size.width/108,y:size.height/150)
            let skin = Color(0xD88757), dark = Color(0x382733), denim = Color(0x324E66)
            func cut(_ color:Color,_ p:[CGFloat]) {
                var path = Path()
                path.move(to:CGPoint(x:p[0],y:p[1]))
                for i in stride(from:2,to:p.count,by:2) { path.addLine(to:CGPoint(x:p[i],y:p[i+1])) }
                path.closeSubpath()
                ctx.fill(path,with:.color(color))
            }
            func oval(_ color:Color,_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat) {
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
            }
            if piece == .base {
                cut(denim,[33,81,72,80,79,136,60,136,53,100,45,137,26,136])
                cut(dark,[27,133,45,134,45,145,14,144,16,139])
                cut(dark,[60,134,79,132,91,139,92,144,60,145])
                cut(paper,[27,129,46,130,45,135,26,134])
                cut(paper,[59,130,78,128,79,133,60,135])
                cut(skin,[30,49,44,56,20,93,11,88,14,81,9,81,11,77,16,77])
                cut(skin,[68,49,79,48,94,75,99,74,100,79,96,80,99,86,90,92])
                cut(paper,[44,49,62,49,70,53,70,86,37,86,38,54])
                cut(skin,[46,34,61,34,62,54,45,54])
                oval(skin,33,10,43,37)
                oval(skin,29,28,9,9)
                for (x,y,r):(CGFloat,CGFloat,CGFloat) in [(27,14,17),(31,7,18),(43,5,17),(53,6,16),(62,9,15),(34,15,13)] { oval(dark,x,y,r,r) }
                oval(dark,48,27,3.5,5)
                oval(dark,66,26,3.5,5)
                oval(coral,40,33,8,4)
                cut(dark,[54,37,60,38,65,35,62,40,57,40])
                return
            }
            ctx.addFilter(.shadow(color:.black.opacity(0.18),radius:1,x:1,y:1.7))
            switch piece {
            case .base: break
            case .top(let layer):
                switch layer {
                case 0:
                    cut(coral,[44,45,54,51,63,44,79,48,92,62,77,72,72,65,76,91,31,93,34,65,29,73,13,64,27,48])
                    cut(paper,[34,62,72,61,73,68,33,69])
                    cut(paper,[33,76,74,75,75,82,32,83])
                case 1:
                    cut(gold,[42,44,53,50,65,43,80,48,98,80,84,88,73,68,77,94,30,95,34,68,23,89,9,81,27,48])
                    cut(coral,[42,44,53,49,65,43,64,50,53,55,43,50])
                    cut(coral,[30,88,76,87,77,94,30,95])
                    for x:CGFloat in [40,53,66] {cut(paper,[x-6,68,x,60,x+6,68,x,76])}
                default:
                    cut(sea,[41,42,62,42,80,48,99,83,85,89,73,68,82,107,24,109,33,68,23,89,8,82,26,48])
                    cut(Color(0x449B89),[41,42,53,53,66,42,73,55,54,67,34,55])
                    cut(ink,[53,64,55,64,56,108,54,108])
                    for y:CGFloat in [70,82,94] { oval(gold,58,y,5,5) }
                    cut(Color(0x449B89),[33,81,47,83,46,97,31,95])
                }
            case .scarf:
                cut(coral,[41,48,54,51,32,85,17,78])
                cut(gold,[23,69,36,76,33,81,20,74])
                cut(coral,[35,41,54,46,70,42,72,54,54,59,33,53])
            case .hat:
                oval(gold,29,0,14,14)
                cut(coral,[25,25,27,14,39,6,58,6,70,12,75,20])
                cut(gold,[24,20,75,15,77,23,25,29])
            case .shades:
                cut(ink,[32,25,76,23,75,31,71,35,64,34,60,28,57,28,55,34,45,35,40,28,32,28])
                cut(paper,[45,27,50,27,46,31])
                cut(paper,[65,26,70,26,66,30])
            }
        }
    }
}

enum PaperPiece: Hashable {
    case base, top(Int), scarf, hat, shades

    // Fold around the upper edge of each cutout in the 108 × 150 drawing.
    var hinge: UnitPoint {
        switch self {
        case .base, .hat: return .top
        case .top: return UnitPoint(x:0.5,y:42/150)
        case .scarf: return UnitPoint(x:0.5,y:41/150)
        case .shades: return UnitPoint(x:0.5,y:23/150)
        }
    }
}

extension Outfit {
    var pieces: [PaperPiece] {
        var result: [PaperPiece] = [.top(layer)]
        if scarf { result.append(.scarf) }
        if hat { result.append(.hat) }
        if shades { result.append(.shades) }
        return result
    }
}

private struct Placement: ViewModifier {
    let piece: PaperPiece
    let height: CGFloat
    let delay: Double
    let moving: Bool
    @State private var landed = false

    func body(content: Content) -> some View {
        let lifted = moving && !landed
        content
            .rotation3DEffect(.degrees(lifted ? -78 : 0), axis:(1,0.08,0), anchor:piece.hinge)
            .rotationEffect(.degrees(lifted ? (piece == .scarf ? 9 : -6) : 0), anchor:piece.hinge)
            .offset(y:lifted ? -height * 0.11 : 0)
            .opacity(lifted ? 0 : 1)
            .animation(moving ? .spring(response:0.32,dampingFraction:0.71).delay(delay) : nil, value:landed)
            .onAppear { landed = true }
    }
}
