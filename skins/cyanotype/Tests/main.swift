import SwiftUI
import AppKit

for side in [false, true] {
    for breadth: CGFloat in [45, 54, 65, 71, 90, 120] {
        for ratio: CGFloat in [1, 1.5, 2, 3, 4, 5] {
            let length = breadth * ratio
            let rect = CGRect(x: 0, y: 0, width: side ? breadth : length, height: side ? length : breadth)
            let plate = Plate(rect: rect, side: side, index: 3)
            let face = plate.face
            expect(face.contains(CGPoint(x: length/2, y: breadth/2)), "centre clear")
            if ratio >= 2 {
                expect(face.contains(CGPoint(x: 4, y: breadth/2)), "start buffer")
                expect(face.contains(CGPoint(x: length-4, y: breadth/2)), "end buffer")
            }
            let border = FernBorder(length: length, breadth: breadth, depth: plate.depth,
                                    compact: plate.compact, seed: 3)
            let bounds = border.impression().outline.boundingRect
            expect(bounds.width > 0.85 * length && bounds.width < 1.2 * length && bounds.height >= 0.88 * breadth,
                   "fronds span the edges at \(rect)")
        }
    }
}

let wide = Plate(rect: CGRect(x: 0, y: 0, width: 275, height: 65), side: false, index: 1)
expect(wide.front(0.38) + 0.11 + 0.066 < 0.03, "wash before rinse")
expect(abs(wide.front(1.74) - 0.45 + 0.56 * 0.73 - 0.50) < 0.02, "preview midway")
expect(wide.front(3.64) - 0.45 - 0.066 > 1, "rinse clears both sides")
for i in 1...46 {
    let t = CGFloat(i)/12
    expect(wide.front(t) >= wide.front(t - 1.0/12), "forward rinse")
}

@MainActor func render(_ plate: Plate, time: CGFloat?, pressed: Bool = false) -> NSBitmapImageRep? {
    let view = Canvas { g, _ in
        plate.draw(in: g, time: time, pressed: pressed, leading: 4, trailing: 4)
    }.frame(width: plate.rect.width + 10, height: plate.rect.height + 10)
    let renderer = ImageRenderer(content: view)
    guard let cg = renderer.cgImage else { return nil }
    return NSBitmapImageRep(cgImage: cg)
}

@MainActor func probe(_ plate: Plate, time: CGFloat?, pressed: Bool = false) -> [NSColor] {
    guard let pixels = render(plate, time: time, pressed: pressed) else { return [] }
    return [2,272,8,137,267].compactMap { pixels.colorAt(x: $0, y: 32)?.usingColorSpace(.sRGB) }
}

MainActor.assumeIsolated {
    let idle = probe(wide, time: nil)
    let wash = probe(wide, time: 0.4)
    let middle = probe(wide, time: 1.74)
    let end = probe(wide, time: 3.8)
    let press = probe(wide, time: 3.8, pressed: true)
    let frames = [idle, wash, middle, end, press]
    for samples in frames {
        expect(samples.count == 5, "rendered frame and face")
    }
    if frames.allSatisfy({ $0.count == 5 }) {
        expect(wash[0].greenComponent > 0.8 && wash[1].greenComponent > 0.8,"both ends pale")
        expect(middle[0].redComponent < 0.25 && middle[1].greenComponent > 0.8,"blue and green together")
        expect(end[1].redComponent < 0.25,"far edge developed")
        expect(press[3].blueComponent < idle[3].blueComponent, "press darkens face")
        for index in 2...4 {
            expect(wash[index] == idle[index] && middle[index] == idle[index] && end[index] == idle[index],
                   "even colour throughout rinse")
        }
    }

    // Check both the clear area and the extension of the fronds onto the paper.
    for side in [false, true] {
        for length in [45, 225, 355] {
            let breadth = length == 355 ? 71 : 45
            let r = CGRect(x: 5, y: 5, width: side ? breadth : length, height: side ? length : breadth)
            let plate = Plate(rect: r, side: side, index: 2)
            for time: CGFloat? in [nil, 0.4, 1.74, 3.8] {
                guard let image = render(plate, time: time) else {
                    expect(false, "rendered plate")
                    continue
                }
                let blue = image.colorAt(x: Int(r.midX), y: Int(r.midY))
                var even = true
                let face = plate.face
                for x in 0..<length {
                    for y in 0..<breadth {
                        // All four corners must be inside. The other pixels
                        // blend the face with the rounded frame.
                        guard face.contains(CGPoint(x: x, y: y)),
                              face.contains(CGPoint(x: x+1, y: y)),
                              face.contains(CGPoint(x: x, y: y+1)),
                              face.contains(CGPoint(x: x+1, y: y+1)) else { continue }
                        if image.colorAt(x: side ? 4+breadth-y : 5+x, y: side ? 5+x : 5+y) != blue {
                            even = false
                        }
                    }
                }
                expect(even, "even face at \(r), side \(side), \(String(describing: time))")
                if time == nil && length > 45 {
                    let overhang = (5..<(5+breadth)).contains { c in
                        (image.colorAt(x: side ? c : 3, y: side ? 3 : c)?.alphaComponent ?? 0) > 0.1
                    }
                    expect(overhang, "pinna reaches paper at \(r)")
                }
            }
        }
    }
}

// Measure visible prints, not just the bounding box of the unclipped path.
// Include the gauge and music proportions and the smallest square.
MainActor.assumeIsolated {
    for (w, h, index, side) in [(63,65,2,false), (71,65,5,false), (71,54,2,true),
                                (71,69,5,true), (45,45,2,false), (45,45,5,true)] {
        let rect = CGRect(x: 5, y: 5, width: w, height: h)
        let tile = Plate(rect: rect, side: side, index: index)
        guard let pixels = render(tile, time: nil) else {
            expect(false, "rendered compact plate")
            continue
        }
        var corners = [0, 0, 0, 0]
        var edges = [0, 0, 0, 0]
        for y in 0..<h {
            for x in 0..<w {
                guard let color = pixels.colorAt(x: 5+x, y: 5+y)?.usingColorSpace(.sRGB),
                      color.redComponent > 0.68, color.greenComponent > 0.75 else { continue }
                let left = x < w/3, right = x >= w-w/3
                let top = y < h/3, bottom = y >= h-h/3
                if (left || right) && (top || bottom) {
                    corners[(left ? 0 : 1) + (top ? 0 : 2)] += 1
                }
                if left { edges[0] += 1 }
                if right { edges[1] += 1 }
                if top { edges[2] += 1 }
                if bottom { edges[3] += 1 }
            }
        }
        let pair = max(min(corners[0], corners[3]), min(corners[1], corners[2]))
        expect(pair > w*h/65, "two opposite white fern corners at \(rect)")
        expect(edges.allSatisfy { $0 > w*h/55 }, "fronds on every edge at \(rect)")
    }
}


// Short stalks at the start of an arc must never extrapolate control
// points beyond the paper, including with a wide plate and a large Dock.
for breadth: CGFloat in [45, 65, 71, 90, 120] {
    for ratio: CGFloat in [1, 2, 3, 5] {
        let length = breadth * ratio
        let plate = Plate(rect: CGRect(x: 0, y: 0, width: length, height: breadth), side: false, index: 0)
        for seed in 0..<32 {
            let fern = FernBorder(length: length, breadth: breadth, depth: plate.depth,
                                  compact: plate.compact, seed: UInt64(seed))
            let envelope = CGRect(x: -7, y: -7, width: length+14, height: breadth+14)
            let bounds = fern.impression().outline.cgPath.boundingBox
            expect(envelope.contains(bounds), "bounded fern controls at \(length) × \(breadth), seed \(seed)")
        }
    }
}
