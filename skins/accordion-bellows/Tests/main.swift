import Foundation

let middle = Openings.target(hover: true, press: false, preview: true)
let full = Openings.target(hover: true, press: false, preview: false)
let press = Openings.target(hover: true, press: true, preview: false)
expect(0.5 < middle && middle < full, "Preview captures the opening stroke")
expect(press < 0 && full == 1, "Press reverses the direction")
var blend = Openings(values: [1, 0, 0]) + Openings(values: [0, 1])
blend.scale(by: 0.5)
expect(blend[0] == 0.5 && blend[1] == 0.5 && blend[-1] == 0 && blend[3] == 0, "Moving between panels")

var tightest = 100.0
var seam = 100.0
var ratio = 1.0
var smallestLean = 100.0
var bendSpacing = 100.0
for span in [36.0, 52, 70, 80, 95, 120] {
    for width in stride(from: 28.0, through: span * 5, by: 4) {
        for i in 0...12 {
          for side in [true, false] {
            for (a,b) in [(full,full), (middle,middle), (full,0), (0,full),
                          (press,press), (press,0), (0,press), (0,0)] {
                let r = FoldRun(start: 0, end: width, span: span, first: a, last: b, seed: i, vertical: side)
                if !side {
                    for j in 0..<r.count {
                        if a == 0 && b == 0 {
                            smallestLean = min(smallestLean, abs(r.peak(j, rim: true) - r.bend(j)))
                        }
                        if j > 0 { bendSpacing = min(bendSpacing, r.bend(j) - r.bend(j-1)) }
                    }
                }
                for rim in [true, false] {
                    var x = r.peak(0, rim: rim)
                    seam = min(seam, x)
                    for j in 1..<r.count {
                        let next = r.peak(j, rim: rim)
                        tightest = min(tightest, next-x)
                        ratio = min(ratio, (next-x) / r.pitch)
                        x = next
                    }
                    seam = min(seam, width - x)
                }
            }
          }
        }
    }
}
print("Minimum separation, distance from seam, spacing ratio", tightest, seam, ratio)
expect(tightest > 7, "Space remains for both cloth faces under compression")
expect(seam > 4, "End crests remain inside each run")
expect(ratio > 0.50, "No two peaks compress more than half a pitch")
print("Smallest idle lean, spacing at the turn", smallestLean, bendSpacing)
expect(smallestLean > 3, "Every resting ridge crosses the lip diagonally")
expect(bendSpacing > 7, "The bends keep their order during compression")

for (width,span) in [(48.0,54.0), (75,78), (283,77), (335,77)] {
    func run(_ v: Double) -> FoldRun {
        FoldRun(start: 0, end: width, span: span, first: v, last: v, seed: 1)
    }
    let index = run(0).count - 1
    let leading = run(full).peak(0,rim:true) - run(0).peak(0,rim:true)
    let trailing = run(0).peak(index,rim:true) - run(full).peak(index,rim:true)
    let squeeze = run(full).peak(0,rim:true) - run(press).peak(0,rim:true)
    let tilt = run(full).peak(0,rim:true) - run(full).peak(0,rim:false)
    let angle = atan(tilt / min(17.0,span * 0.255)) * 180 / Double.pi
    expect(leading > 5 && trailing > 5 && squeeze > 6, "Both ends move visibly")
    expect(angle > 20, "Gusset opens into a fan")
    print("Run, leading, trailing, press stroke, angle",width,leading,trailing,squeeze,angle)
}

var clearance = 100.0
var smallestFace = 1.0
for unit in [32.0, 45, 55, 65, 71, 85, 110] {
    for factor in [1.0, 1.5, 2, 3, 4, 5] {
        for side in [false, true] {
            let rect = CGRect(x: 0, y: 0, width: side ? unit : unit * factor, height: side ? unit * factor : unit)
            for amount in [press, 0, middle, full] {
                let fit = PanelFit(rect: rect, vertical: side, button: false, opening: amount)
                smallestFace = min(smallestFace,fit.plain.width / rect.width,fit.plain.height / rect.height)
                if fit.wide {
                    clearance = min(clearance, 6 - fit.plain.minX, fit.plain.maxX - rect.maxX + 6)
                }
            }
        }
    }
}
print("Plain end clearance and smallest fraction of plain face",clearance,smallestFace)
expect(clearance >= 4, "Room at both ends for content inset by six points")
expect(smallestFace > 0.65, "The plain area stays open")

for side in [false, true] {
    let span = 78.0
    let sizes = side ? [98.0, 69.0, 54.0] : [45.0, 275.0, 65.0]
    var offset = side ? 25.0 : 13.0
    var tiles: [CGRect] = []
    for length in sizes {
        let slot = side ? CGRect(x: 4, y: offset, width: 70, height: length)
                        : CGRect(x: offset, y: 6, width: length, height: 66)
        tiles.append(slot)
        offset += length + (side ? 5 : 10)
    }
    func layout(_ values: [Double]) -> BellowsLayout {
        BellowsLayout(tiles: tiles, vertical: side,
                      bounds: CGRect(x: 3, y: 1.3, width: offset + 49, height: span - 2.6),
                      span: span, openings: Openings(values: values))
    }
    let idle = layout([0,0,0])
    let preview = layout([0,middle,0])
    let open = layout([0,full,0])
    let down = layout([0,press,0])
    expect(open.gaps.count == 4, "Both outer ends and both interior gaps have folds")
    for index in [1,2] {
        let a = idle.gaps[index], b = preview.gaps[index], c = open.gaps[index]
        expect(a.seam == c.seam && b.left < a.left && b.right > a.right, "The two shoulders move apart around the same seam")
        expect(b.width > 2 * a.width && c.width > b.width, "The lining opens in the preview and continues to spread")
        expect(c.waist > 2 * a.waist && c.tip > span * 0.43 && c.tip < span / 2, "Deep V reaches through the gap without crossing")
        expect(down.gaps[index].width < a.width && down.gaps[index].tip < a.tip, "Press tucks the lining into the crease")
        print(side ? "side" : "bottom", index, "opening at rest, in preview, fully open", a.width,b.width,c.width)
    }
    for i in 1...3 {
        let rest = idle.runs[i], fan = open.runs[i]
        let j = i == 1 ? rest.count - 2 : 0
        func spacing(_ run: FoldRun) -> Double {
            run.peak(j+1, rim: true) - run.peak(j, rim: true)
        }
        expect(spacing(fan) < spacing(rest), "Neighbouring folds bunch up")
    }
    expect(layout([full,0,0]).gaps[0].width > idle.gaps[0].width, "First tile opens at the bar end")
    expect(layout([0,0,full]).gaps[3].width > idle.gaps[3].width, "Last tile opens beside the controls")
}
let bottomRun = FoldRun(start: 0, end: 300, span: 78, first: 0, last: 0, seed: 0)
var sideRun = bottomRun
sideRun.vertical = true
expect(sideRun.pitch > bottomRun.pitch * 1.2, "The side Dock uses broader pleats")

let longSlot = CGRect(x: 14, y: 6, width: 300, height: 65)
let bar = CGRect(x: 3, y: 1.3, width: 367, height: 74.4)
let folded = BellowsLayout(tiles: [longSlot], vertical: false, bounds: bar,
                           span: 77, openings: .zero)
let lip = folded.lipProfile()
expect(zip(lip,lip.dropFirst()).allSatisfy { $0.x < $1.x }, "Lip is continuous and never doubles back")
expect(lip.enumerated().allSatisfy { i,p in i.isMultiple(of: 2) ? p.y > 1.3 : p.y == 1.3 },
       "Every crest has a recessed valley on either side")
let pulled = BellowsLayout(tiles: [longSlot], vertical: false, bounds: bar,
                           span: 77, openings: Openings(values: [1]))
let mid = folded.runs[1].count / 2
expect(folded.runs[1].bend(mid) == pulled.runs[1].bend(mid), "Far folds stay creased during a draw")

// Approximate outer diameters of the gauges in the three-edge preview.
// For concentric rounded rectangles the nearest point to the centre
// lies on the shorter axis, including when the corners round on hover.
for (side, width, height, diameter) in [(false, 63.0, 65.0, 48.0), (true, 71, 54, 40)] {
    let slot = CGRect(x: 17, y: 11, width: width, height: height)
    var margin = 100.0
    for amount in stride(from: press, through: full, by: 0.01) {
        let fit = PanelFit(rect: slot, vertical: side, button: false, opening: amount)
        for area in [fit.plain, fit.bezel.insetBy(dx: fit.metal, dy: fit.metal)] {
            margin = min(margin, slot.midX - area.minX, area.maxX - slot.midX,
                         slot.midY - area.minY, area.maxY - slot.midY)
        }
    }
    print(side ? "Side" : "Bottom", "ring clearance", margin - diameter / 2)
    expect(margin - diameter / 2 >= 7.75, "About eight points of pearl around the gauge")
}
let chart = PanelFit(rect: longSlot, vertical: false, button: false, opening: full)
expect(chart.plain.minY - longSlot.minY < 7.5, "A tall chart has clear pearl above and below")
