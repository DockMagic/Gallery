import Foundation
import AppKit
expectEqual(Sheet.pencil.count,256)
expect(Sheet.kitten.valid,"valid sprite")
expect(Sheet.kitten.animated,"kitten moves")
expect(!Sheet().animated,"no idle redraw")
expectEqual(Sheet.cell(.zero,side:320),0)
expectEqual(Sheet.cell(CGPoint(x:319.99,y:319.99),side:320),255)
expectEqual(Sheet.cell(CGPoint(x:20,y:19.5),side:320),1)
expect(Sheet.cell(CGPoint(x:320,y:30),side:320) == nil,"outside right")
expect(Sheet.cell(CGPoint(x:3,y:-0.1),side:320) == nil,"outside top")
var pixels = Sheet.blank
Sheet.stroke(&pixels,0,255,7,mirror:true,fill:false)
expectEqual(pixels.filter { $0 == 7 }.count,32)
for y in 0..<16 { expect(pixels[y*17] == 7 && pixels[15+y*15] == 7,"mirror") }
Sheet.stroke(&pixels,0,0,0,mirror:true,fill:false)
expect(pixels[0] == 0 && pixels[15] == 0,"mirror erase")
pixels = Sheet.blank
Sheet.stroke(&pixels,247,7,1,mirror:false,fill:false)
Sheet.stroke(&pixels,0,0,2,mirror:false,fill:true)
expectEqual(pixels.filter { $0 == 2 }.count,112)
expectEqual(pixels.filter { $0 == 0 }.count,128)
Sheet.stroke(&pixels,0,0,2,mirror:false,fill:true)
expectEqual(pixels.filter { $0 == 2 }.count,112)
Sheet.stroke(&pixels,2,2,3,mirror:true,fill:true)
expectEqual(pixels.filter { $0 == 3 }.count,224)
Sheet.stroke(&pixels,0,0,1,mirror:true,fill:true)
expectEqual(pixels[8],0)
pixels = Sheet.blank
Sheet.stroke(&pixels,100,100,5,mirror:false,fill:true)
expectEqual(pixels.filter { $0 == 5 }.count,256)
expectEqual(Sheet.parseHex(" #0abcFF "),0x0abcff)
for bad in ["FFFFF","-ff009","a","0000000","zzzzzz",""] { expect(Sheet.parseHex(bad) == nil,"reject \(bad)") }
var art = Sheet.kitten
for speed in 1...12 {
    art.fps = speed
    for i in 0...40 {
        expectEqual(art.index(at:Double(i)/Double(speed)),i%8)
    }
}
expectEqual(art.index(at:-1),0)
expectEqual(art.index(at:.infinity),0)
art.insert(copy:true)
expectEqual(art.current,1)
expectEqual(art.frames[0],art.still)
art.insert(copy:false)
expectEqual(art.still,Sheet.blank)
for _ in 0...25 { art.insert(copy:false) }
expectEqual(art.frames.count,24)
for _ in 0...25 { art.remove() }
expect(art.valid && art.empty,"cleared and valid")
@MainActor
func checkEditor() -> Album {
    let studio = Studio(preview:true)
    studio.change({ $0.frames[0][0] = 6 })
    expect(studio.album.items.isEmpty,"no edits before load")
    studio.phase = .ready
    studio.change({ $0.frames[0][0] = 6 })
    studio.change({ $0.insert(copy:true) })
    studio.change({ $0.colors[6] = 0xDDAABB })
    studio.change({ $0.fps = 9 },record:false)
    studio.undo()
    expectEqual(studio.album.active.colors[6],0xFF6354)
    expectEqual(studio.album.active.fps,9)
    studio.undo()
    expectEqual(studio.album.active.frames.count,1)
    studio.undo(redo:true)
    expectEqual(studio.album.active.frames.count,2)
    studio.change({ $0.remove() })
    expect(studio.future.isEmpty,"no obsolete redo")
    studio.organize { $0.add(kitten:true) }
    expect(studio.past.isEmpty,"history reset")
    studio.change({ $0.current = 8 },record:false)
    expectEqual(studio.album.active.current,0)
    studio.organize { $0.select(2) }
    expectEqual(studio.album.selected,1)
    return studio.album
}
var album = await checkEditor()
album.active.current = 6
album.active.name = "Orange"
album.active.colors[6] = 0x774411
album.active.fps = 1
album.active.onion = false
let bytes = try! JSONEncoder().encode(album)
let result = try! Album.read(bytes)
expectEqual(result,album)
expectEqual(result.active.name,"Orange")
album.delete(0)
expectEqual(album.active.name,"Orange")
album.delete(0)
expect(album.items.isEmpty && album.selected == 0,"empty gallery")
expect((try? Album.read(Data("oops".utf8))) == nil,"bad data")
album.add(kitten:false)
album.active.frames[0][1] = 17
let bad = try! JSONEncoder().encode(album)
expect((try? Album.read(bad)) == nil,"bad index")
album = Album()
for _ in 0...64 { album.add(kitten:true) }
expectEqual(album.items.count,64)
for i in album.items.indices {
    album.items[i].frames = Array(repeating:Array(repeating:16,count:256),count:24)
}
let full = try! JSONEncoder().encode(album)
expect(full.count < 5_000_000,"room in local storage")
print("Full gallery bytes", full.count)
var drawing = Sheet()
drawing.frames[0][0] = 6
drawing.frames[0][255] = 7
drawing.frames[0][31] = 9
let exported = drawing.png(scale:20)!
let bitmap = NSBitmapImageRep(data:exported)!
expectEqual(bitmap.pixelsWide,320)
expectEqual(bitmap.pixelsHigh,320)
expectEqual(bitmap.colorSpace, NSColorSpace.sRGB)
var wrong = 0
for y in 0..<320 {
    for x in 0..<320 {
        let index = Int(drawing.still[y/20*16+x/20])
        let color = bitmap.colorAt(x:x,y:y)!
        if index == 0 {
            if color.alphaComponent != 0 { wrong += 1 }
        } else {
            let rgb = drawing.colors[index]
            if color.alphaComponent != 1 || abs(color.redComponent*255-CGFloat(rgb>>16)) > 1 || abs(color.greenComponent*255-CGFloat(rgb>>8&255)) > 1 || abs(color.blueComponent*255-CGFloat(rgb&255)) > 1 { wrong += 1 }
        }
    }
}
expectEqual(wrong,0)


@MainActor
func checkStartup(_ full: Data) async {
    let first = Studio(read: { nil })
    await first.start()?.value
    expect(first.phase == .ready && first.album.items.isEmpty,"first run")
    expect(first.start() == nil,"no duplicate read after ready")

    var attempts = 0
    let restored = Studio(read: {
        attempts += 1
        if attempts == 1 { throw CocoaError(.fileReadUnknown) }
        if attempts == 2 { return Data("broken".utf8) }
        return full
    })
    let pending = restored.start()
    expect(restored.start() == nil && restored.start(retry:true) == nil,"overlapping appearances")
    await pending?.value
    expect(restored.phase == .failed,"failed read")
    for _ in 0..<50 { restored.start() }
    expectEqual(attempts,1)
    await restored.start(retry:true)?.value
    expect(restored.phase == .failed,"malformed read")
    restored.change({ $0.insert(copy:true) })
    expect(restored.album.items.isEmpty,"no writes during failure")
    await restored.start(retry:true)?.value
    expect(restored.phase == .ready,"retry recovers")
    expectEqual(attempts,3)
    expectEqual(restored.album.items.count,Album.limit)
    expectEqual(restored.album.active.frames.count,Sheet.limit)
    expect(!restored.album.active.animated,"identical frames rest")
    expectEqual(restored.album.active.still[255],16)
}

await checkStartup(full)

import SwiftUI
import DockMagicKit

// Render real model values with preview mode off. No running Dock is needed.
@MainActor
func checkDockRendering() {
    let model = Studio.shared
    var c = TileContext()
    c.isPreview = false
    c.edge = .bottom
    var art = Sheet.kitten
    art.fps = 12
    art.frames = art.frames + art.frames + art.frames
    art.current = 23
    for placement in [(c.edge,30,32), (.bottom,35,37), (.bottom,53,54), (.bottom,117,120),
                      (.left,35,23), (.left,49,31), (.left,81,67), (.left,95,75),
                      (.right,35,23), (.right,49,31), (.right,81,67), (.right,95,75)] {
        c.edge = placement.0
        c.size = CGSize(width:placement.1,height:placement.2)
        c.tier = placement.2 == 23 || placement.2 == 32 ? .glyph : placement.2 <= 52 ? .compact : .full
        for stage in 0..<7 {
            autoreleasepool {
                model.phase = stage == 0 ? .loading : stage == 1 ? .failed : .ready
                model.album = Album()
                c.dockVisible = stage != 5
                if stage == 3 || stage == 4 || stage == 5 {
                    model.album.active = stage == 3 ? Sheet(frames:[art.still]) : art
                }
                let renderer = ImageRenderer(content: StudioTile(c: c))
                let bitmap = renderer.cgImage
                expectEqual(bitmap?.width,placement.1)
                expectEqual(bitmap?.height,placement.2)
            }
        }
    }
}
await checkDockRendering()

// Time each popup independently so a slow control is visible in test output.
@MainActor func checkPopups(){
    for shift in [0, 8, 16] {
        let otherChannels = 0xABCDEF & ~(255 << shift)
        for byte in 0...255 {
            let rgb = ColorEditor.replacingChannel(in: 0xABCDEF, shift: shift, value: Double(byte))
            expectEqual(rgb, otherChannels | (byte << shift))
        }
    }
    for (input, output) in [(-0.1, 0), (0.49, 0), (0.5, 1), (127.5, 128), (254.9, 255), (256, 255)] {
        expectEqual(ColorEditor.replacingChannel(in: 0, shift: 8, value: input), output << 8)
    }
    expectEqual(ColorEditor.replacingChannel(in: 123, shift: 8, value: .nan), 123)

    let widget = PixelStudio()
    var c = PopupContext()
    c.isPreview = true
    c.size = widget.popupSizing.preferred
    func run(_ name: String) {
        autoreleasepool {
            let start = Date()
            let renderer = ImageRenderer(content: widget.popup(c))
            renderer.scale = 2
            let output = renderer.cgImage
            print("Popup render", name, Int(Date().timeIntervalSince(start) * 1000), "ms")
            expectEqual(output?.width,1184)
            expectEqual(output?.height,1152)
        }
    }
    run("Sample")
    for example in widget.previewExamples {
        c.previewExample = example
        run(example)
    }
    c.previewExample = nil
    for state in widget.previewStates {
        c.previewState = state
        run(String(describing:state))
    }
}
await checkPopups()
