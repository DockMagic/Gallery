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
var album = studio.album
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
