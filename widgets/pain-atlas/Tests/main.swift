import Foundation
import SwiftUI

let sampleDay = Days.number(Date(timeIntervalSince1970:1709164800),zone:Days.calendar.timeZone)
expectEqual(Days.label(sampleDay),"29 Feb 2024")
expectEqual(Days.label(sampleDay+1),"1 Mar 2024")
expectEqual(Days.label(Days.shiftMonth(sampleDay,-2)),"1 Dec 2023")
expectEqual(Days.label(Days.shiftMonth(sampleDay,1)),"1 Mar 2024")
if let zone = TimeZone(identifier:"America/New_York") {
    let midnight = Date(timeIntervalSince1970:1710129600)
    expectEqual(Days.number(midnight,zone:zone)-Days.number(midnight.addingTimeInterval(-1),zone:zone),1)
    expectEqual(Days.number(midnight,zone:zone)-Days.number(midnight.addingTimeInterval(-23*3600),zone:zone),1)
}
expectEqual(Set(Region.all.map(\.id)).count,Region.all.count)
for r in Region.all {
    expectEqual(Region.nearest(r.point,back:r.back)?.id,r.id)
}
expect(Region.nearest(.init(x:-200,y:0),back:true) == nil,"background tap")
expectEqual(Region.nearest(.init(x:125,y:309),back:false)?.title,"Left knee")
expectEqual(Region.nearest(.init(x:125,y:309),back:true)?.title,"Right knee")
let key = "B-Lower back"
func item(_ ago: Int,_ score: Int) -> Record {
    Record(day:sampleDay-ago,place:key,score:score,feeling:score == 0 ? nil : .burning)
}
func rejected(_ work: () throws -> Void) -> Bool {
    do { try work(); return false } catch { return true }
}
var book = Journal()
expectEqual(book.on(sampleDay).count,0)
expectEqual(Summary.mean([]),nil)
expect(item(0,0).valid,"explicit zero")
expect(item(0,10).valid,"ten")
expect(!item(0,11).valid,"over maximum")
expect(!item(0,-1).valid,"negative")
expect(!item(0,Int.max).valid,"huge score")
expect(!Record(day:Int.max,place:key,score:3,feeling:.sharp).valid,"huge day")
expect(!Record(day:0,place:"unknown",score:2,feeling:.sharp).valid,"unknown region")
expect(!Record(day:0,place:key,score:1,feeling:nil).valid,"missing description")
expect(!Record(day:0,place:key,score:0,feeling:.aching).valid,"zero has no description")
expect(rejected { try book.update(item(-1,1),replacing:nil,today:sampleDay) },"future day")
do {
    for row in [item(0,8),item(14,0),item(15,3),item(29,1),item(30,10)] {
        try book.update(row,replacing:nil,today:sampleDay)
    }
    expect(rejected { try book.update(item(0,2),replacing:nil,today:sampleDay) },"duplicate day")
    expect(rejected { try book.update(item(0,2),replacing:item(14,0),today:sampleDay) },"cannot overwrite another record on edit")
    let stats = Summary.list(book.month(sampleDay),end:sampleDay)
    expectEqual(stats.count,1)
    expectEqual(stats.first?.entries.count,4)
    expectEqual(stats.first?.count,3)
    expectEqual(stats.first?.average,"3.0")
    expectEqual(stats.first?.trend,"Up 2.0")
    expectEqual(Summary.list(book.on(sampleDay),end:sampleDay).first?.trend,"More data needed")
    let data = try book.packed()
    let restored = try Journal.read(data)
    expectEqual(restored,book)
    let legacy = try Journal.read(JSONEncoder().encode(book.records))
    expectEqual(legacy,book)
    let empty = try Journal.read(nil)
    expectEqual(empty,Journal())
    expect(rejected { _ = try Journal.read(Data("{".utf8)) },"truncated file")
    expect(rejected { _ = try Journal.read(Data(#"{"version":42,"records":[]}"#.utf8)) },"newer schema protected")
    expect(rejected { _ = try Journal.read(JSONEncoder().encode([item(0,-1)])) },"invalid saved record")
    expect(rejected { _ = try Journal.read(JSONEncoder().encode([item(0,1),item(0,2)])) },"duplicate in file")
    try book.update(item(0,1),replacing:item(0,8),today:sampleDay)
    expectEqual(book.on(sampleDay).first?.score,1)
    let summary = Summary.report(book,ending:sampleDay)
    expect(summary.contains("1/10 • Burning"),"text export")
    expect(!summary.contains("10/10"),"export excludes older records")
    try book.update(nil,replacing:item(0,1),today:sampleDay)
    expect(book.on(sampleDay).isEmpty,"delete removes today's score")
    let reread = try Journal.read(book.packed())
    expectEqual(reread,book)
    let png = try MainActor.assumeIsolated { try ReportPicture.png(Journal.example(sampleDay),ending:sampleDay) }
    expect(png.starts(with:[137,80,78,71,13,10,26,10]),"picture export")
} catch {
    print(error)
    expect(false,"journal and report round trip")
}

expect(book.month(Int.min).isEmpty,"invalid report date")
expectEqual(Days.number(Date(timeIntervalSinceReferenceDate:Double.infinity)),0)
expectEqual(Days.shiftMonth(sampleDay,Int.max),sampleDay)
expectEqual(Summary(region:Region.all[0],entries:[item(16,8),item(0,3)],end:sampleDay).trend,"Down 5.0")
expectEqual(Summary(region:Region.all[0],entries:[item(16,8),item(0,8)],end:sampleDay).trend,"Steady")
expectEqual(Journal.example(sampleDay).on(sampleDay).first?.score,7)
expectEqual(Journal.example(sampleDay).on(sampleDay+1).count,0)
expectEqual(Summary.format(7.66666),"7.7")
expect(rejected { _ = try Journal.read(Data(#"[{"day":0,"score":9999999999999999999999999,"place":"B-Lower back","feeling":"Stiff"}]"#.utf8)) },"oversized JSON number")


import AppKit

let lowHeat = Pigment.heat(2)
let midHeat = Pigment.heat(7)
let highHeat = Pigment.heat(15)
expect(midHeat.diameter > 2*lowHeat.diameter,"weekly stain is over twice the width of two days")
expect(highHeat.diameter > 1.7*midHeat.diameter,"frequent pain spans a broad wash")
expect(lowHeat.green > midHeat.green && midHeat.green > highHeat.green,"ochre to crimson")
expect(lowHeat.density < midHeat.density && midHeat.density < highHeat.density,"more pain days deposit more pigment")
expectEqual(Pigment.heat(Int.max).diameter,highHeat.diameter)
expectEqual(Pigment.heat(30).density,highHeat.density)
expectEqual(Pigment.heat(Int.min).diameter,0)
if let r = Region.find(key) {
    let tapped = Mark(region:r,value:-1,pending:true)
    expect(tapped.pigment(heat:false) != nil,"tap has a wash before rating")
    expect(tapped.pigment(heat:true) == nil,"pending tap excluded from heat")
    expect(Mark(region:r,value:0).pigment(heat:false) == nil,"explicit zero removes wash")
    expect(Mark(region:r,value:0).pigment(heat:true) == nil,"no pain days leave no stain")
}
for size in [CGSize(width:10,height:16),CGSize(width:25,height:44),CGSize(width:55,height:110),CGSize(width:228,height:340),CGSize(width:208,height:412)] {
    let k = min(size.width/210,size.height/450)
    let edge: CGFloat = k < 0.3 ? 1.01 : 0.01
    let paper = CGRect(origin:.zero,size:size).insetBy(dx:-edge,dy:-edge)
    let safe = Region.all.allSatisfy { r in
        let p = CGPoint(x:size.width/2+(r.x-100)*k,y:size.height/2+(r.y-220)*k)
        let bounds = Pigment.pain(10).bounds(at:p,in:size,scale:k)
        return bounds.contains(p) && paper.contains(bounds)
    }
    expect(safe,"all front and back stains fit at \(size)")
}

// Sample the rendered transparent layer itself, including the final grain.
do { try MainActor.assumeIsolated {
    @MainActor func pixels(_ paint: Pigment) throws -> [Double] {
        let view = Wash(pigment:paint).frame(width:128,height:128)
        guard let bitmap = ImageRenderer(content:view).cgImage else { throw AtlasError.invalid }
        let rep = NSBitmapImageRep(cgImage:bitmap)
        var alpha = [Double]()
        for y in 0..<128 {
            for x in 0..<128 {
                alpha.append(Double(rep.colorAt(x:x,y:y)?.alphaComponent ?? 0))
            }
        }
        return alpha
    }
    let stain = try pixels(.pain(10))
    let center = stain[64*128+64]
    expect(center > 0.15 && center < 0.92,"center remains translucent")
    expect(stain.prefix(128).allSatisfy { $0 == 0 } && stain.suffix(128).allSatisfy { $0 == 0 },"clear canvas margins")
    let stripe = Array(stain[(64*128+37)..<(64*128+91)])
    expect(Set(stripe).count > 16,"grain varies within wash")
    let low = try pixels(lowHeat).reduce(0,+)
    let medium = try pixels(midHeat).reduce(0,+)
    let high = try pixels(highHeat).reduce(0,+)
    expect(low > 0 && medium > low*1.2 && high > medium*1.12,"actual dry layers grow darker at equal scale")
}

} catch {
    expect(false,"watercolor rendering")
}
