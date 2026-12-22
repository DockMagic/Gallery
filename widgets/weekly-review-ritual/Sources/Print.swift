import SwiftUI

let paper = Color(red: 0.986, green: 0.977, blue: 0.951)
let ink = Color(red: 0.095, green: 0.092, blue: 0.083)
let graphite = Color(red: 0.37, green: 0.36, blue: 0.33)
let tomato = Color(red: 0.86, green: 0.202, blue: 0.118)
func headline(_ size: CGFloat, bold: Bool = true) -> Font {
    .custom(bold ? "Georgia-Bold" : "Georgia", size: size)
}

// A two-ink landscape. Each edition shifts the sun, ridges and cuts in the foreground.
struct Woodcut: View {
    var seed: Int
    var body: some View {
        Canvas { ctx, size in
            let scale = min(size.width / 200, size.height / 136)
            ctx.translateBy(x: (size.width - 200*scale)/2, y: (size.height - 136*scale)/2)
            ctx.scaleBy(x: scale, y: scale)
            let phase = Double(seed % 31) / 5
            let sun = 107 + 32 * sin(phase)
            let radius = 38 + Double(seed % 7)
            let disk = Path(ellipseIn: CGRect(x: sun-radius, y: 6, width: 2*radius, height: 2*radius))
            ctx.fill(disk, with: .color(tomato))
            func stroke(_ p: Path, _ color: Color, _ width: CGFloat) {
                ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            func ridge(_ i: Int, _ x: Double) -> Double {
                let noise = sin(x*2.1) * 0.45 + cos(x*0.31) * 0.6
                switch i {
                case 0: return 72 + 11*sin(x/28+phase) + 4*cos(x/12) + noise
                case 1: return 88 + 14*sin(x/39-0.9) + 4*cos(x/23+phase) + noise/2
                default: return 109 + 13*cos(x/41+0.4) + 4*sin(x/21+phase)
                }
            }
            for i in 0...2 {
                var hill = Path()
                hill.move(to: CGPoint(x: 2, y: 132))
                for x in 2...198 {
                    hill.addLine(to: CGPoint(x: Double(x), y: ridge(i, Double(x))))
                }
                hill.addLine(to: CGPoint(x: 198, y: 132))
                hill.closeSubpath()
                stroke(hill, paper, 4)
                ctx.fill(hill, with: .color(ink))
                var cut = ctx
                cut.clip(to: hill)
                var marks = Path()
                if i < 2 {
                    for x in stride(from: -24, to: 224, by: i == 0 ? 3 : 4) {
                        let dx = Double(x)
                        let y = ridge(i,dx)
                        let length = i == 0 ? 29 : 8 + 6*sin(dx/16)
                        marks.move(to: CGPoint(x: dx, y: y-1))
                        marks.addLine(to: CGPoint(x: dx + (i == 0 ? -length : length), y: y + length))
                    }
                } else {
                    for k in 1...9 {
                        for x in 2...198 {
                            let a = Double(x), b = Double(k)
                            let pt = CGPoint(x: a, y: ridge(i,a) + b*4 + 2*sin(a/22+b/3))
                            if x == 2 || sin(a/16+b) > 0.86 { marks.move(to: pt) }
                            else { marks.addLine(to: pt) }
                        }
                    }
                }
                cut.stroke(marks, with: .color(paper), lineWidth: i == 0 ? 1.55 : 1.05)
            }
            // Cypress trees on the near slope
            for (x,h) in [(151.0,27.0),(162,51),(173,36),(181,19)] {
                let y = ridge(2,x) + 2
                var tree = Path()
                tree.move(to: CGPoint(x: x, y: y-h))
                for side in [1.0, -1.0] {
                    for j in 0...50 {
                        let f = Double(side > 0 ? j : 50-j)/50
                        let w = (h/12 + sin(f*72)*0.55) * pow(sin(f*2.82),0.72)
                        tree.addLine(to: CGPoint(x: x + side*w, y: y-h+h*f))
                    }
                }
                ctx.fill(tree, with: .color(ink))
            }
            for (x,y,w) in [(22.0,41.0,6.0),(42,28,9),(62,36,5)] {
                var bird = Path()
                bird.move(to: CGPoint(x: x-w, y: y-2))
                bird.addQuadCurve(to: CGPoint(x: x, y: y+2), control: CGPoint(x: x-2, y: y-2))
                bird.addQuadCurve(to: CGPoint(x: x+w, y: y-3), control: CGPoint(x: x+2, y: y-3))
                stroke(bird, ink, 1.8)
            }
        }.accessibilityHidden(true)
    }
}
