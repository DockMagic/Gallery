import SwiftUI

extension Color {
    init(rgb value: Int) {
        self.init(red: Double(value >> 16) / 255,
                  green: Double((value >> 8) & 255) / 255,
                  blue: Double(value & 255) / 255)
    }
    static let brass = Color(rgb: 0xE9C185)
    static let ivory = Color(rgb: 0xFFF4DC)
    static let captionInk = Color(rgb: 0xC7BAC6)
    static let velvet = Color(rgb: 0x15121E)
}

extension Element {
    // The lighting palette distinguishes families, with individual specimen accents.
    var tint: Color {
        let hex: Int
        switch id {
        case 10: hex = 0xFF7352
        case 16,79: hex = 0xFFBF32
        case 29: hex = 0xFD894A
        case 35: hex = 0xFF502E
        case 47,78,80: hex = 0xD6E8FD
        case 53: hex = 0xB48AFF
        case 83: hex = 0xFA80BF
        default:
            switch family {
            case "Lanthanide": hex = 0xFFAB67
            case "Actinide": hex = 0xE588CF
            case "Nonmetal": hex = 0x64E9C5
            case "Metalloid": hex = 0x4EC3E9
            case "Halogen": hex = 0xB5EC60
            case "Alkali metal": hex = 0xFF7E86
            case "Alkaline earth metal": hex = 0xFFCC76
            case "Noble gas": hex = 0xBB8BFF
            case "Transition metal": hex = [0x8EBEFF,0xA4ADFA,0x90D3ED][id % 3]
            default: hex = 0x79E0D9
            }
        }
        return Color(rgb: hex)
    }
}

struct Cloche: View {
    let element: Element
    var time: Double = 0
    var body: some View {
        Canvas { ctx, size in
            let unit = min(size.width, size.height) / 100
            ctx.translateBy(x: (size.width - 100*unit)/2, y: (size.height - 100*unit)/2)
            ctx.scaleBy(x: unit, y: unit)
            let large = unit > 0.35
            let t = element.tint
            let pulse = 0.5 + 0.5 * sin(time * 0.83)
            let shine = 0.5 + 0.5 * sin(time * 0.64 - 0.5)
            func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h))
            }
            func beam(_ colors: [Color], _ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors: colors), startPoint: CGPoint(x:x,y:y), endPoint: CGPoint(x:a,y:b))
            }
            func glow(_ x: CGFloat,_ y: CGFloat,_ radius: CGFloat,_ color: Color) {
                ctx.fill(oval(x-radius,y-radius,radius*2,radius*2), with:
                    .radialGradient(Gradient(colors:[color, color.opacity(0)]),
                                    center: CGPoint(x:x,y:y), startRadius:0,endRadius:radius))
            }
            func facet(_ points: [CGFloat], _ colors: [Color]) {
                var p = Path()
                p.move(to: CGPoint(x:points[0],y:points[1]))
                for i in stride(from:2,to:points.count,by:2) {
                    p.addLine(to: CGPoint(x:points[i], y:points[i+1]))
                }
                p.closeSubpath()
                let r = p.boundingRect
                ctx.fill(p, with: beam(colors,r.minX,r.minY,r.maxX,r.maxY))
            }
            let bronze = Color(rgb:0x754423)
            let rim = beam([bronze,.brass,.ivory,bronze,.brass,bronze],5,0,95,0)
            glow(50,44,44,t.opacity(0.17 + pulse*0.13))
            var glass = Path()
            glass.move(to:CGPoint(x:13,y:81))
            glass.addLine(to:CGPoint(x:13,y:47))
            glass.addCurve(to:CGPoint(x:87,y:47),control1:CGPoint(x:13,y:-3),control2:CGPoint(x:87,y:-3))
            glass.addLine(to:CGPoint(x:87,y:81))
            glass.addQuadCurve(to:CGPoint(x:13,y:81), control:CGPoint(x:50,y:94))
            ctx.fill(glass,with:beam([.white.opacity(0.29),t.opacity(0.12),.clear,.black.opacity(0.26),t.opacity(0.41)],12,50,88,50))
            ctx.fill(oval(5,77,90,22),with:rim)
            ctx.fill(oval(4,75,92,20),with:.color(.black.opacity(0.76)))
            ctx.fill(oval(4,72,92,20),with:rim)
            ctx.fill(oval(10,72,80,17),with:beam([.black,t.opacity(0.6),.black],12,80,89,80))
            ctx.fill(oval(18,76,64,11),with:.color(.black.opacity(0.68)))
            let dark = Color.black.opacity(0.73)
            switch element.sample {
            case .metal:
                let a = CGFloat(element.id % 6)*2
                facet([18,72,26,53,44,42-a,61,46-a,78,60,82,75,62,84,34,82],[.white,t,dark])
                facet([18,72,26,53,37,62,33,80],[t,.black,t])
                facet([26,53,44,42-a,61,46-a,50,57,37,62],[t,.white,t])
                facet([37,62,50,57,58,71,33,80],[.white,t,dark,t])
                facet([50,57,61,46-a,78,60,58,71],[t,.black,t,.white])
                facet([58,71,78,60,82,75,62,84],[.white,t,dark])
                facet([33,80,58,71,62,84],[t,dark,t])
                if large {
                    for i in 0..<24 {
                        let x = CGFloat(29 + (i*17 + element.id)%43)
                        let y = CGFloat(54 + (i*11 + element.id)%23)
                        facet([x,y,x+5,y-3,x+2,y+4],[.white.opacity(0.7),t.opacity(0.1),dark])
                    }
                }
            case .crystal:
                for (x,y,b) in [(23.0,45.0,42.0),(75,38,58),(49,23,51),(65,56,55)] {
                    let k = x + (b-x)*0.25
                    facet([x,y,k-10,y+13,b-8,79,b,85,b+10,78,k+10,y+13],[.white,t,dark])
                    facet([x,y,k-10,y+13,k,y+18,k+10,y+13],[.white,t])
                    facet([k,y+18,k+10,y+13,b+10,78,b,85],[t,.black,t])
                    facet([x,y,k-10,y+13,k,y+18],[.white,t.opacity(0.3)])
                }
            case .liquid:
                ctx.fill(oval(18,60,64,25),with:beam([.white,t,.black,t,.white],50,60,50,85))
                ctx.fill(oval(24,61,47,12),with:beam([.white,t,dark],25,62,72,70))
                facet([50,25,39,44,61,44],[.white,t,dark])
                ctx.fill(oval(39,36,22,21),with:beam([.white,t,.black,t],39,37,59,55))
                ctx.fill(oval(43,38,6,8),with:.color(.white))
            case .gas:
                glow(50,55,37,t.opacity(0.9))
                for (x,y,r) in [(39.0,62.0,22.0),(60,45,20),(39,35,13),(65,68,12)] {
                    glow(x,y + 2*sin(time*0.8+x),r,t)
                    glow(x-2,y-3,r*0.7,.white.opacity(0.82))
                }
                for i in 0..<10 {
                    let x = CGFloat(24 + (i*17)%52)
                    let y = CGFloat(24 + (i*13)%52)
                    ctx.fill(oval(x,y,3,3),with:.color(.white.opacity(0.84)))
                }
            }

            ctx.stroke(glass,with:beam([.ivory.opacity(0.85),.white.opacity(0.25),t.opacity(0.8)],17,8,84,78),lineWidth:large ? 1.1 : 2.7)
            var glint = Path()
            glint.move(to:CGPoint(x:20,y:58))
            glint.addQuadCurve(to:CGPoint(x:36,y:20),control:CGPoint(x:18,y:30))
            ctx.stroke(glint,with:beam([.clear,.white.opacity(0.5+shine*0.45),.clear],19,58,36,20),lineWidth:large ? 4 : 6)
            if large {
                ctx.fill(oval(44,1,12,10),with:rim)
                ctx.fill(oval(40,9,20,4),with:rim)
                ctx.fill(oval(79,41,3,24),with:.color(.white.opacity(0.42)))
                let x = 32 + 31 * shine
                let y = 19 + pow(x-50,2)/60
                glow(x,y,13,.white.opacity(0.26 + pulse*0.4))
                let r = 3 + pulse*4
                facet([x-r,y,x-1,y-1,x,y-r,x+1,y-1,x+r,y,x+1,y+1,x,y+r,x-1,y+1],[.white,.ivory])
            }
        }.accessibilityHidden(true)
    }
}
