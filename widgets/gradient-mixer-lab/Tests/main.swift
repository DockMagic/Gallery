import Foundation
import AppKit

expectEqual(Int.pigment("#20FFba"), 0x20ffba)
expectEqual(Int.pigment("  000000 "), 0)
expectEqual(Int.pigment("FFFFFF"), 0xffffff)
expectEqual(0x0a0400.hex, "#0A0400")
for bad in ["", "fff", "-aaaaa", "#gg0000", "aa00ff00", "##001122"] {
    expect(Int.pigment(bad) == nil, "Reject invalid colour \(bad)")
}
expectEqual(Mix.pixels("4096"),4096)
expectEqual(Mix.pixels("1"),1)
for bad in ["", "0", "4097", "-1", "4.2", "1,234", " 12", "1e3", "9999999999999999999999"] {
    expect(Mix.pixels(bad) == nil, "Reject invalid dimension \(bad)")
}
expect(Mix.start.png(0,42) == nil, "Reject zero image width")
expect(Mix.start.png(34,4097) == nil, "Reject large image height")
let linear = Mix(style: .linear, drops: [Drop(0xffffff,1,1), Drop(0x000000,0,0)])
expectEqual(linear.layers[0].stops[0].rgb,0)
expectEqual(linear.css, "background: linear-gradient(90deg, #000000 0.0%, #FFFFFF 100.0%);")
let radial = Mix(style: .radial, drops: [Drop(0xffffff,0,0),Drop(0xff0000,1,1),Drop(0,0.3,0.4)])
let rings = radial.layers[0]
expect(abs(rings.rx - sqrt(2.0)) < 1e-8,"Cover opposite corner")
expect(abs(rings.stops[1].position * rings.rx - 0.5) < 1e-8,"Radial distance")
expect(radial.css.contains("141.421356%"),"CSS radius")
expectEqual(Mix.start.layers.count,6)
expect(Mix.start.css.hasPrefix("background: radial-gradient"),"CSS mesh layering")
expectEqual(Mix.start.layers.last?.stops.first?.rgb, Mix.start.drops.last?.rgb)
for style in Style.allCases {
    var mix = Mix.start
    mix.style = style
    expect(mix != mix.drifting(8), "Movement")
    let a = mix.drifting(0), b = mix.drifting(44)
    for i in a.drops.indices {
        expect(hypot(a.drops[i].x-b.drops[i].x,a.drops[i].y-b.drops[i].y) < 1e-9, "Seamless cycle")
    }
    for _ in 0..<30 { expect(Mix.shuffled(style: style).valid, "Valid shuffle") }
    let coincident = Mix(style: style, drops: [Drop(0,0,0),Drop(0xffffff,0,0)])
    expect(coincident.png(1,1) != nil, "Coincident stops")
    expect(!coincident.css.contains("nan"), "No invalid numbers")
    expect(mix.swift.contains("struct PouredGradient: View"),"Copy complete view")
    if let data = mix.png(315,103), let image = NSBitmapImageRep(data: data) {
        expectEqual(image.pixelsWide,315)
        expectEqual(image.pixelsHigh,103)
        expectEqual(Array(data.prefix(4)), [137,80,78,71])
    } else { expect(false,"PNG must decode") }
}
if let data = linear.png(101,5), let pic = NSBitmapImageRep(data:data) {
    expect(pic.colorAt(x: 0, y: 2)!.redComponent < 0.02, "Black start")
    expect(abs(pic.colorAt(x: 50, y: 2)!.redComponent - 0.5) < 0.02, "Grey centre")
    expect(pic.colorAt(x: 100, y: 2)!.redComponent > 0.98, "White end")
}
if let data = radial.png(101,101), let pic = NSBitmapImageRep(data:data) {
    expect(pic.colorAt(x: 0, y: 0)!.greenComponent > 0.95, "PNG origin at top left")
    expect(pic.colorAt(x: 100, y: 100)!.redComponent > 0.95, "PNG end colour")
}

do {
    var book = try Sketchbook.read(nil)
    expect(book.favourites.isEmpty,"No sample favourites")
    book.toggle()
    book.mix = radial
    book.toggle()
    expectEqual(book.favourites,[radial,Mix.start])
    book.toggle()
    expectEqual(book.favourites,[Mix.start])
    book.width = 3456
    book.height = 1234
    let roundTrip = try Sketchbook.read(book.encoded())
    expectEqual(roundTrip,book)
    for _ in 0...100 {
        book.mix = .shuffled(style:.mesh)
        book.mix.drops += Array(repeating: book.mix.drops[1],count:7)
        book.toggle()
    }
    expectEqual(book.favourites.count,100)
    let encoded = try book.encoded()
    expect(encoded.utf8.count < 512000,"Fits local storage")
    book.mix.drops = []
    let invalid = try book.encoded()
    expect((try? Sketchbook.read(invalid)) == nil, "Reject broken mix")
    expect((try? Sketchbook.read("{")) == nil, "Reject incomplete book")
} catch { expect(false, "Storage error") }

let benchmark = Date()
var full = Mix.start
for i in 0..<7 { full.drops.append(Drop(Mix.pigments[i],Double(i)/7,0.37)) }
for i in 0..<60 {
    let image = full.drifting(Double(i)/6).bitmap(256,144)
    expect(image != nil,"Animated tile renders")
}
print("60 frames with 12 drops", Date().timeIntervalSince(benchmark))
var pour = Wash(mix: full)
pour.animatableData = 11.5
expectEqual(pour.animatableData,11.5)
