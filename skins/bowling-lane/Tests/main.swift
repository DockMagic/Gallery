import DockMagicKit
import SwiftUI

for n in [140.0,600,1300,2200] {
    let duration = max(4,min(14,n/93))
    expectEqual(Roll(duration/2,length:n).progress,0.5)
    expectEqual(Roll(duration,length:n).fade,1)
    expectEqual(Roll(duration+1,length:n).fade,0)
    expectEqual(Roll(duration+14,length:n).progress,0)
    for i in 0...2 {
        expectEqual(Roll(0,length:n).pin(i).opacity,1)
        expect(Roll(duration+0.25,length:n).pin(i).fall > 0,"pin tips")
        expectEqual(Roll(duration+1,length:n).pin(i).opacity,0)
        expectEqual(Roll(duration+2.3,length:n).pin(i).opacity,1)
        expectEqual(Roll(duration+2.3,length:n).pin(i).fall,0)
    }
    for edge in [SkinContext(size:.zero,edge:.bottom,tiles:[]).edge,.left,.right] {
        let side = edge != .bottom
        let tile = side ? CGRect(x:4,y:26,width:72,height:n-80) : CGRect(x:10,y:6,width:n-100,height:56)
        let sep = side ? CGRect(x:14,y:n-44,width:52,height:1) : CGRect(x:n-72,y:14,width:1,height:40)
        let pin = side ? CGRect(x:32,y:4,width:16,height:16) : nil
        let add = side ? CGRect(x:16,y:n-32,width:22,height:22) : CGRect(x:n-48,y:5,width:26,height:26)
        let gear = side ? add.offsetBy(dx:26,dy:0) : add.offsetBy(dx:0,dy:32)
        let scene = Track(w:side ? 80:n,h:side ? n:68,side:side,isRight:edge == .right,first:tile.minY,last:side ? tile.maxY:tile.maxX,pinButton:pin,addButton:add,settingsButton:gear,separator:sep)
        let obstacles = [sep,add,gear,pin].compactMap{$0}
        expect(scene.size >= 18,"upright rack")
        expect(!obstacles.contains(where:scene.rack.intersects),"rack clear")
        expect(scene.rack.contains(scene.ball(1).0),"impact")
        let clear = (0...2000).allSatisfy { k in
            let (p,r) = scene.ball(Double(k)/2000)
            let b = CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2)
            return r >= 3 && CGRect(origin:.zero,size:CGSize(width:scene.w,height:scene.h)).contains(b) && !obstacles.contains(where:b.intersects)
        }
        expect(clear,"rolling path clear")
    }
}
