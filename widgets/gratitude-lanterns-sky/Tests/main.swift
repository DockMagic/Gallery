import Foundation

let instant = ISO8601DateFormatter().date(from:"2024-02-29T23:59:59Z")!
let leap = SkyDay(instant,zone:.gmt)
let march = SkyDay(instant.addingTimeInterval(1),zone:.gmt)
expectEqual(leap.day,29)
expectEqual(march.day,1)
expectEqual(SkyDay(instant,zone:TimeZone(secondsFromGMT:25200)!),march)
expectEqual(SkyDay.title(leap.month),"February 2024")
expectEqual(march.month,leap.month+1)
let last = skyToday(Date(),true,true)
expectEqual(last.day,31)
expectEqual(SkyDay.title(last.month+1),"January 2027")
var book = SkyBook.decode(nil)!
expect(book.pages.isEmpty,"starts empty")
book.draft = " \n  "
expect(!book.release(leap),"reject whitespace")
book.draft = "  Sunset 🌅\n& tea  "
expectEqual(SkyBook.decode(book.encoded())?.draft,book.draft)
expect(book.release(leap),"release")
expectEqual(book.draft,"")
book.draft = "more"
expect(!book.release(leap),"one a day")
expect(book.release(march),"new day")
let saved = SkyBook.decode(book.encoded())!
expectEqual(saved.pages[leap.month]?[29],"Sunset 🌅\n& tea")
expectEqual(saved.pages[march.month]?.count,1)
expect(SkyBook.decode("broken") == nil,"protect malformed data")
expectEqual(Set((1...31).map(SkyBook.slot)).count,31)
expectEqual(SkyBook.sample(true,false).pages[last.month]?.count,31)
let points = SkyTile.lights
expectEqual(points.count,31)
for (i,p) in points.enumerated() {
    expect(p.x > 0.53 && p.x < 0.94 && p.y > 0.13 && p.y < 0.75,"inside open sky")
    for q in points.prefix(i) {
        expect(hypot((p.x-q.x)*35,(p.y-q.y)*23) > 1.8,"distinct lights at smallest size")
    }
}
