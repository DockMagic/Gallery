let black = RGB("000")!, white = RGB("#fff")!
expectEqual(black.ratio(white),21)
expectEqual(white.ratio(white),1)
expectEqual(RGB(" #aBc ")!.hex,"#AABBCC")
for bad in ["","#","ab","-12345","ABCD","##FFF","11223344","abcXYZ"] {expect(RGB(bad)==nil,bad)}
expect(abs(RGB("#777")!.ratio(white)-4.47809)<0.0001,"grey")
expectEqual(Pair.grade(4.49999),"Fail")
expectEqual(Pair.grade(4.5),"AA")
expectEqual(Pair.grade(7),"AAA")
expectEqual(Pair.restore("bad"),Pair())
let pair = Pair(ink:"#123",paper:"#456")
expectEqual(Pair.restore(pair.saved),pair)
expectEqual(number(4.49999),"4.49")
expectEqual(black.nearest(on:white),black)
for bg in [white,black,RGB("777")!,RGB("fff2c9")!] {
    let ink = bg == white ? RGB("777")! : bg
    let fix = ink.nearest(on:bg)
    print(ink.hex,bg.hex,fix.hex,fix.ratio(bg))
    expect(fix.ratio(bg)>=4.5,"AA")
    expectEqual(fix.ratio(bg),bg.ratio(fix))
}
let sampleInk = RGB("DA6047")!, paper = RGB("FFF2C9")!
let fix = sampleInk.nearest(on:paper)
func square(_ a:Int)->Int {a*a}
let d = square(fix.r-218)+square(fix.g-96)+square(fix.b-71)
var closer = false
for r in 175...255 {
    for g in 53...139 {
        for b in 28...114 where square(r-218)+square(g-96)+square(b-71)<d {
            if RGB(r,g,b).ratio(paper)>=4.5 { closer = true }
        }
    }
}
expect(d<43*43 && !closer,"nearest by exhaustive search")
for lens in Lens.allCases { _ = sampleInk.color(lens) }
