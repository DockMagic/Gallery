import Foundation

for side in [false,true] {
    for breadth: CGFloat in [50,60,88,112] {
        for count: CGFloat in [1,5,18] {
            let length = count*breadth + 42
            let size = side ? CGSize(width:breadth,height:length) : CGSize(width:length,height:breadth)
            let button = CGRect(x:size.width-28,y:size.height-24,width:16,height:16)
            let casting = Casting(side:side,size:size,occupied:[button])
            expect(casting.pan.contains(button),"loop leaves control clear")
            expect(casting.reach > 0,"space for handle")
            let hole = casting.hole
            let visible = side ? hole.maxY-casting.pan.maxY : hole.maxX-casting.pan.maxX
            expect(visible >= 4,"open slot past the pan")
            expect(casting.handle.contains(hole),"loop surrounds opening")
            expect(!casting.pan.contains(CGPoint(x:hole.maxX-1,y:hole.maxY-1)),"slot extends past rim")
            let short = breadth*0.8
            for multiple: CGFloat in [1,2,3,4,5] {
                let tile = CGRect(x:0,y:0,width:short*(side ? 1 : multiple),height:short*(side ? multiple : 1))
                let w = casting.wall(tile)
                expect(w >= 3.5 && w*2.48 < short/4,"rounded corners fit")
                let floor = casting.clearFloor(tile)
                expect(floor.minX <= 1.65 && tile.maxX-floor.maxX <= 1.651,"narrow ends")
                expect(floor.minY < w && tile.maxY-floor.maxY < w,"oil stays at perimeter")
                expect(casting.spread(tile) <= (side ? 1.45 : 2.55),"spill fits gaps")
                expect(floor.maxY+w*0.36*2.13 <= tile.maxY,"largest bead fits wall")
            }
        }
    }
}
