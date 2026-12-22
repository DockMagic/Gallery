import Foundation
expect(Ice.glint(0,0) == nil, "empty")
expect(Ice.glint(2.4,1) == nil, "pause")
expect(Ice.glint(1.2,2)?.1 == 0.5, "midpoint")
expect(Ice.glint(9,2)?.0 == 1, "advance")
expect(Ice.glint(18,2)?.0 == 0, "wrap")
for length in [32, 90, 1200] {
    let r = CGRect(x:5,y:10,width:40,height:length)
    for left in [true,false] {
        let local = Ice.local(r,vertical:true,left:left,width:60)
        expect(local == CGRect(x:10,y:left ? 15:5,width:length,height:40),"side")
    }
    expect(Ice.local(r,vertical:false,left:false,width:60) == r,"bottom")
}
for hex in Ice.face + Ice.lit {
    func linear(_ value:Int) -> Double {
        let s = Double(value & 255)/255
        return s <= 0.04045 ? s/12.92 : pow((s+0.055)/1.055,2.4)
    }
    let l = 0.2126*linear(hex >> 16)+0.7152*linear(hex >> 8)+0.0722*linear(hex)
    expect(1.05/(l+0.05) >= 4.5,"white contrast")
}
