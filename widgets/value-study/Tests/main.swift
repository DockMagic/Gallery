import Foundation
import CoreGraphics
import ImageIO

var preferences = Settings()
preferences.select(Int.min)
expectEqual(preferences.splits, [50])
preferences.select(Int.max)
expectEqual(preferences.count, 5)
expectEqual(preferences.splits, [20,40,60,80])
preferences.move(1,to:Int.max)
expectEqual(preferences.splits, [20,59,60,80])
preferences.move(0,to:Int.min)
preferences.move(3,to:Int.max)
preferences.move(4,to:4)
expectEqual(preferences.splits, [1,59,60,99])
preferences.squint(Int.max)
expectEqual(preferences.blur,100)
preferences.squint(Int.min)
expectEqual(preferences.blur,0)
preferences.flipped = true
preferences.photoID = "fixture"
let encoded = try preferences.encode()
expectEqual(Settings.read(encoded,id:"fixture"),preferences)
expectEqual(Settings.read(encoded,id:"replacement"),Settings(photoID:"replacement"))
expectEqual(Settings.read("{}",id:"old"),Settings(photoID:"old"))
expectEqual(Settings.read(nil,id:""),Settings())
expectEqual(Settings.read("invalid",id:""),Settings())
let broken = #"{"count":4,"splits":[96,8,0],"flipped":false,"blur":456,"photoID":""}"#
let repaired = Settings.read(broken,id:"")
expectEqual(repaired.splits,[25,50,75])
expectEqual(repaired.blur,100)
expectEqual(Study.scale(0),1)
expectEqual(Study.scale(128),5)
expectEqual(Study.scale(255),9)
expectEqual(Photo.luminance(0,0,0),0)
expectEqual(Photo.luminance(255,255,255),255)
expectEqual(Photo.luminance(255,0,0),136)
expectEqual(Photo.luminance(0,255,0),224)
expectEqual(Photo.luminance(0,0,255),82)
expectEqual(Photo.grey(0.5),119)
expect((try? Photo.decode(Data())) == nil,"empty file")
expect((try? Photo.restore(Data("broken".utf8))) == nil,"invalid archive")

// Two rows test both axes, with black in the upper left and white in the lower right.
let rgb: [UInt8] = [0,0,0, 119,119,119, 255,255,255, 255,0,0, 0,0,255, 255,255,255]
if let provider = CGDataProvider(data:Data(rgb) as CFData),let space = CGColorSpace(name:CGColorSpace.sRGB),
   let image = CGImage(width:3,height:2,bitsPerComponent:8,bitsPerPixel:24,bytesPerRow:9,
                      space:space,bitmapInfo:CGBitmapInfo(rawValue:0),provider:provider,
                      decode:nil,shouldInterpolate:false,intent:.defaultIntent) {
    let source = try Photo.normalized(image,id:"fixture")
    let photo = try Photo.restore(source.archive())
    expectEqual(photo.light,source.light)
    expectEqual(photo.id,source.id)
    let study = try Study(photo,Settings())
    expectEqual(study.areas,[2,2,2])
    expectEqual(study.shares.reduce(0,+),100)
    expectEqual(study.sample(x:0,y:0,original:true),1)
    expectEqual(study.sample(x:1,y:1,original:false),9)
    expectEqual(study.sample(x:0.5,y:1,original:true),4)
    expect(study.sample(x:Double.infinity,y:0,original:true) == nil,"reject infinite coordinates")
    expect(study.sample(x:Double.nan,y:0,original:false) == nil,"reject NaN")
    expect(study.sample(x:0,y:-1,original:false) == nil,"reject outside image")
    let mirror = try Study(photo,Settings(flipped:true),previous:study)
    expectEqual(mirror.sample(x:0,y:0,original:false),9)
    expectEqual(mirror.areas,study.areas)
    let png = try Photo.png(mirror.image)
    expectEqual(Array(png.prefix(8)),[137,80,78,71,13,10,26,10])
    let read = try Photo.decode(png)
    expectEqual(read.width,3)
    expectEqual(read.height,2)
    expectEqual(read.light[0],255)
    expectEqual(read.light[2],0)
    expectEqual(Set(read.light).count,3)
    let blurred = try Study(photo,Settings(blur:100))
    expect(blurred.light != photo.light,"squint modifies values")
    expectEqual(blurred.sample(x:0,y:0,original:true),1)
    expect(blurred.sample(x:0,y:0,original:false) != 1,"sample uses squinted lightness")
    let onePixel = try Photo.pass([55],1,1,40)
    expectEqual(onePixel,[55])
    let legacy = try Photo.restore(Photo.png(image))
    expectEqual(legacy.id,"legacy")
} else { expect(false,"make image fixture") }

// No date-driven state. Reload the same saved adjustments on either side of leap-day midnight.
var calendar = Calendar(identifier:.gregorian)
if let utc = TimeZone(secondsFromGMT:0) { calendar.timeZone = utc }
if let end = calendar.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59,second:59)) {
    let times = [end,end.addingTimeInterval(1)]
    expectEqual(times.map { calendar.component(.day,from:$0) },[29,1])
    for _ in times { expectEqual(Settings.read(encoded,id:"fixture"),preferences) }
} else { expect(false,"construct month boundary") }

if let photo = StillLife.photo {
    for n in 2...5 {
        var edit = Settings()
        edit.select(n)
        let sample = try Study(photo,edit)
        expectEqual(sample.areas.count,n)
        expectEqual(sample.areas.reduce(0,+),photo.width*photo.height)
        expectEqual(sample.shares.reduce(0,+),100)
    }
} else { expect(false,"render the preview") }

let old = Settings.read(#"{"count":2,"splits":[41]}"#,id:"legacy")
expectEqual(old.count,2)
expectEqual(old.splits,[41])
expectEqual(old.blur,0)
let extreme = Settings(count:Int.max,splits:[Int.max,0],blur:Int.min).validated()
expectEqual(extreme,Settings(count:5,splits:[20,40,60,80]))
if let p = StillLife.photo {
    var s = Settings()
    s.select(2)
    s.move(0,to:5)
    let light = try Study(p,s)
    s.move(0,to:95)
    let dark = try Study(p,s,previous:light)
    expect(light.areas[0] < dark.areas[0],"moving threshold changes area")
    expectEqual(light.light,dark.light,"threshold does not change spot readings")
    let restored = try Photo.restore(p.archive())
    expectEqual(restored.light,p.light,"colour reproduction after local storage")
    let flipped = try Study(p,Settings(flipped:true))
    let saved = try Photo.decode(Photo.png(flipped.image))
    expectEqual(saved.width,p.width)
    expectEqual(saved.height,p.height)
}
