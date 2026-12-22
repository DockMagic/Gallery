import SwiftUI
let fallback = Recipe.presets[0].1
for (_,preset) in Recipe.presets {
    expect(Recipe.read(preset.saved)==preset,"preset round trip")
}
var custom = Recipe(wax:Dye(0,1,0),liquid:Dye(1,0,1),heat:1)
expect(Recipe.read(custom.saved)==custom,"custom bounds")
custom.heat = -0.1
expect(Recipe.read(custom.saved)==fallback,"invalid heat")
custom.heat = 0
custom.liquid.h=1.01
expect(Recipe.read(custom.saved)==fallback,"invalid hue")
expect(Recipe.read(nil)==fallback && Recipe.read("oops")==fallback,"first use and damaged storage")
var f=Flow()
let before=f.time(12)
f.adjust(1,at:12)
expect(f.time(12)==before,"continuous on change")
let fast=f.time(13)-before
f.adjust(0,at:12)
expect(f.time(13)-before<fast && f.time(13)>before,"heat range")
f.poke(.zero,at:0)
expect(f.pokes.isEmpty,"miss")
for i in 0..<11 {
    var flow=Flow()
    let d=flow.parent(i,1)
    flow.poke(CGPoint(x:d.x,y:d.y),at:1)
    expect(flow.drops(2).count==14 && flow.drops(5).count==13,"split and recover")
    let pair=Array(flow.drops(2)[(i+2)...(i+3)])
    let mid=flow.parent(i,2)
    expect(!waxPath(pair,step:3).contains(CGPoint(x:mid.x,y:mid.y)),"separate lobes")
}
let near=[Drop(x:80,y:100,r:20),Drop(x:123,y:100,r:20)]
expect(waxPath(near,step:3).contains(CGPoint(x:101,y:100)),"neck across gap")
var up=false,down=false
for j in 0..<240 {
    let t=Double(j)/4
    let flow=Flow()
    let dy=flow.parent(0,t+0.1).y-flow.parent(0,t).y
    if dy<0 { up=true }
    if dy>0 { down=true }
    let path=waxPath(flow.drops(t),step:8)
    expect(path.contains(CGPoint(x:flow.parent(0,t).x,y:flow.parent(0,t).y)),"contour contains centre")
}
expect(up && down,"circulation")
