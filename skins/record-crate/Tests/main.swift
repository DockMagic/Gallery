import DockMagicKit
import SwiftUI

let enter = Cue(time: 0, from: 0, target: 1)
let leave = Cue(time: 1, from: 1, target: 0)
expect(enter.value(at: -1) == 0 && enter.value(at: 0.86) == 1, "entry settles")
expect(leave.value(at: 1) == 1 && leave.value(at: 1.7) == 0, "exit settles")
expect(Cue.slide(0.4) > 0.6 && Cue.swing(0.4) == 0, "slide starts before arm")
expect(Cue.slide(0.7) == 1 && Cue.swing(0.7) < 0.6, "arm lifts before disc returns")
let halfway = enter.value(at: 0.35)
let reverse = Cue(time: 0.35, from: halfway, target: 0)
expect(reverse.value(at: 0.35) == halfway && reverse.value(at: 0.8) == 0, "reverse mid-slide")
for i in 0..<7 {
    let turn = Cue.spin(1,i) - Cue.spin(0,i)
    expect(turn > 0.025 && turn < 0.04, "lazy rotation")
    let wrap = Cue.spin(26 + 3 * Double(i%4), i)
    expect(abs(wrap - Cue.spin(0,i)) < 0.0001, "whole turn")
}
func luminance(_ rgb: Int) -> Double {
    func channel(_ shift: Int) -> Double {
        let component = Double((rgb >> shift) & 255)
        let x = component / 255
        return x <= 0.04045 ? x / 12.92 : pow((x + 0.055)/1.055,2.4)
    }
    return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
}
let paint = Shelf.jacket
for txt in [SpinningVinylSkin.cream, SpinningVinylSkin.secondary] {
    let worst = paint.map { (luminance(txt)+0.05)/(luminance($0)+0.05) }.min()!
    print("Minimum sampled contrast",worst)
    expect(worst > 4.5, "cream on opaque sleeves")
}

func verify(_ edge: DockEdge, _ span: CGFloat, _ count: Int, _ mixed: Bool) {
    let side = edge != .bottom
    func rect(_ a: CGFloat, _ b: CGFloat, _ len: CGFloat, _ width: CGFloat) -> CGRect {
        side ? CGRect(x:b,y:a,width:width,height:len) : CGRect(x:a,y:b,width:len,height:width)
    }
    var pos = side ? span*0.34 : 6
    var frames = [CGRect]()
    for i in 0..<count {
        let units = mixed ? [1.40,0.75,1,3.3,0.88][i%5] : 0.78
        let len = units * span
        frames.append(rect(pos,3,len,span-6))
        pos += len + (side ? 3 : 6)
    }
    let size = rect(0,0,pos+span,span).size
    var c = SkinContext(size:size,edge:edge,tiles:frames)
    c.separator = rect(pos,6,1,span-12)
    if side { c.pinButton = rect(2,span*0.39,span*0.22,span*0.22) }
    c.addButton = rect(pos+5,2,span*0.35,span*0.35)
    c.settingsButton = rect(pos+5,span*0.55,span*0.35,span*0.35)
    let controls = [c.separator,c.pinButton,c.addButton,c.settingsButton].compactMap { $0 }
    let slots = RecordSlot.layout(c)
    let sleeves = frames.map { RecordSlot.sleeve($0,edge:edge) }
    let usable = slots.filter { frames.indices.contains($0.index) }
    expect(usable.count == count, "one cue per tile")
    let tag = "\(edge) \(span) n=\(count) mixed=\(mixed)"
    let bounds = CGRect(origin:.zero,size:size)
    var safe = true, moves = true, exposed = true, groove = true, visible = true
    func safeBox(_ p: CGPoint,_ r: CGFloat) -> Bool {
        let box = CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2)
        return bounds.contains(box) && !controls.contains(where: { $0.intersects(box) })
    }
    func inGap(_ p: CGPoint) -> Bool { !sleeves.contains(where: { $0.contains(p) }) }
    for slot in slots {
        let r = slot.radius
        for k in 0...8 {
            let v = Double(k)/8
            let center = slot.center(Cue.slide(v))
            if !safeBox(center,r*1.055) { safe = false }
        }
        guard frames.indices.contains(slot.index) else { continue }
        let d = hypot(slot.tucked.x-slot.playing.x,slot.tucked.y-slot.playing.y)
        let tip = slot.stylus(1)
        let park = slot.stylus(0)
        if d < r*0.4 || hypot(tip.x-park.x,tip.y-park.y) < 1 { moves = false }
        if !inGap(tip) || !inGap(slot.pivot) { exposed = false }
        if !inGap(slot.playing) { visible = false }
        let landing = hypot(tip.x-slot.playing.x,tip.y-slot.playing.y) / r
        if !(0.44...0.87).contains(landing) { groove = false }
        for k in 0...8 {
            let head = slot.stylus(Double(k)/8)
            if !safeBox(slot.pivot,3.4*slot.armScale) || !safeBox(head,3.1*slot.armScale) { safe = false }
        }
    }
    expect(safe, "clear of shell and controls " + tag)
    expect(moves, "slide and swing " + tag)
    expect(exposed, "arm in gap " + tag)
    expect(visible, "exposed centre " + tag)
    expect(groove, "stylus lands in grooves " + tag)
}
for edge in [DockEdge.bottom,.left,.right] {
    for span: CGFloat in [30,40,48,56,70,92] {
        for n in [0,1,2,6,24] {
            verify(edge,span,n,false)
            verify(edge,span,n,true)
        }
    }
}
