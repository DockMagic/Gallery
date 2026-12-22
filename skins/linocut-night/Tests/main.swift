import SwiftUI

let rgb = paper.resolve(in:EnvironmentValues())
print(rgb.red,rgb.green,rgb.blue)
expect(rgb.red > 0.999 && abs(rgb.green - 239.0/255) < 0.001 && abs(rgb.blue - 199.0/255) < 0.001, "cream paper")
for side in [false,true] {
    for n in [1,6,20] {
        var tiles = [CGRect]()
        var cursor: CGFloat = side ? 29 : 12
        for i in 0..<n {
            let length: CGFloat = [64,114,274][i%3]
            tiles.append(side ? CGRect(x:5,y:cursor,width:82,height:length) : CGRect(x:cursor,y:7,width:length,height:65))
            cursor += length + (side ? 6 : 10)
        }
        let pin: CGRect? = side ? CGRect(x:36,y:5,width:20,height:18) : nil
        let line = side ? CGRect(x:20,y:cursor,width:52,height:1) : CGRect(x:cursor,y:16,width:1,height:46)
        let controls = [0,1].map { i in
            let p = CGFloat(i)*34
            return side ? CGRect(x:14+p,y:cursor+10,width:26,height:26) : CGRect(x:cursor+27,y:7+p,width:30,height:30)
        }
        let size = side ? CGSize(width:92,height:cursor+46) : CGSize(width:cursor+80,height:79)
        let block = Block(size:size,side:side,tiles:tiles,controls:controls,pin:pin,line:line)
        let moon = block.sky(0,rays:false)
        expect(moon.boundingRect.width > 14,"whole moon")
        expect(block.safe(moon,avoiding:tiles+block.reserved),"clear sky")
        let rays = block.sky(0,rays:true)
        expect(!rays.isEmpty && rays != block.sky(2,rays:true),"shimmer")
        let cuts = block.carvings(excluding:nil)
        expect(cuts.count >= n*3,"visible carving clusters")
        expect(cuts == block.carvings(excluding:nil),"stable grain")
        expect(cuts.allSatisfy { block.safe($0,avoiding:tiles+block.reserved+[block.moon]) },"clear carving")
        if side {
            let boxes = cuts.map{$0.cgPath.boundingBoxOfPath}
            expect(boxes.contains{$0.maxX <= 5 && $0.width > 3},"left margin")
            expect(boxes.contains{$0.minX >= 87 && $0.width > 3},"right margin")
            for i in 1..<n {
                expect(boxes.contains{$0.minY >= tiles[i-1].maxY && $0.maxY <= tiles[i].minY && $0.height > 3},"carved gap")
            }
        } else {
            let clear = block.moon.insetBy(dx:4.5,dy:0)
            expect(clear.contains(moon.cgPath.boundingBoxOfPath),"moon clearance")
            for t in 0...40 {
                expect(clear.contains(block.sky(Double(t)/6,rays:true).cgPath.boundingBoxOfPath),"ray clearance")
            }
        }
        for (i,r) in tiles.enumerated() {
            for pressed in [true,false] {
                let marks = block.wreath(i,pressed:pressed)
                let bounds = marks.reduce(CGRect.null){$0.union($1.cgPath.boundingBoxOfPath)}
                if !bounds.contains(r) {print(pressed,r,bounds)}
                expect(bounds.contains(r),"all four edges")
                expect(marks.allSatisfy{block.safe($0,avoiding:tiles+block.reserved+[block.moon])},"clear controls")
                for j in marks.indices {
                    expectEqual(StrokeSequence.visible(marks.count,Double(j)/Double(marks.count-1)),j+1)
                }
            }
        }
        print(side,n,"tiles checked")
    }
}
