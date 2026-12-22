import Foundation

for side in [true,false] {
    for thickness in [28.0, 42, 52, 80, 100] {
        for length in [32.0,50,75,124,260,740] {
            let size = CGSize(width:side ? thickness : length,height:side ? length : thickness)
            let rows = Stacks.rows(size,side:side)
            expect(!rows.isEmpty,"rows present")
            for row in rows {
                for seed in 0..<8 {
                    let books = Stacks.books(row,seed:seed)
                    let safe = row.insetBy(dx:-0.001,dy:-0.001)
                    expect(books.allSatisfy { safe.contains($0) && $0.width > 4 },"whole books")
                    let r = books[Stacks.featured(books.count)]
                    var last = r
                    for step in 1...10 {
                        let next = Stacks.pulled(r,row:row,amount:CGFloat(step)/10)
                        expect(safe.contains(next) && next.minY < last.minY && next.height > last.height,"smooth lift")
                        last = next
                    }
                }
            }
        }
    }
}
for i in 0..<12 {
    for tick in 0...200 {
        let t = Double(tick)/8
        let (x,y,a) = Stacks.mote(t,i)
        let (_,v,b) = Stacks.mote(t+0.125,i)
        expect(x>0 && x<1 && y>0 && y<1 && a>=0 && a<=1,"dust within lamp")
        expect((v<y && y-v<0.011) || (a<0.05 && b<0.05),"slow rise and invisible reset")
    }
}
func luminance(_ rgb:Int) -> Double {
    func channel(_ shift:Int) -> Double {
        let x = Double((rgb >> shift) & 255)/255
        return x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for textColor in [ReadingRoomSkin.cream, ReadingRoomSkin.parchment] {
    for base in [0x482618,0x1c100e,0x301912,0x883444,0x31604c,0x895525] {
        expect((luminance(textColor)+0.05)/(luminance(base)+0.05)>4.5,"cream on leather and wood")
    }
}
