import Foundation

let cycle = (0...36).map { Mechanics.power(Double($0)/6) }
expect(abs(cycle[0]-cycle[36]) < 0.00001, "Seamless six-second cycle")
expect(cycle.min()! > 0.2 && cycle.max()! < 1, "Red stays lit")
for i in 0..<18 {
    expect(cycle[i] < cycle[i+1] && cycle[i+18] > cycle[i+19], "Smooth rise and fall")
}
expectEqual(Mechanics.travel(40,false,false),0)
expectEqual(Mechanics.travel(40,true,false),2)
expectEqual(Mechanics.travel(40,true,true),3)
for length in [120, 900, 2400] {
    let size = CGSize(width:length,height:48)
    let obstacles = [CGRect(x:8,y:4,width:length-64,height:40),
                     CGRect(x:length-52,y:9,width:1,height:30),
                     CGRect(x:length-34,y:4,width:19,height:19)]
    for trailing in [false,true] {
        let r = Mechanics.bay(size,obstacles,y:24,height:32,trailing:trailing)
        expect(r.width >= 6 && CGRect(origin:.zero,size:size).contains(r), "Whole vent group")
        expect(!obstacles.contains { $0.intersects(r) }, "Clear of keys and controls")
        let pin = CGRect(x:22,y:3,width:12,height:12)
        let side = Mechanics.bay(CGSize(width:56,height:length),[pin],y:9,height:10,trailing:trailing)
        expect(side.width >= 8 && !side.intersects(pin), "Side light and vents fit")
    }
}

func luminance(_ rgb:Int) -> Double {
    func channel(_ shift:Int) -> Double {
        let v = Double((rgb >> shift) & 255)/255
        return v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for ink in [0x252421,0x49443b] {
    for face in [0xf4e6c6,0xf4c37d,0xe6ad65,0xd0bb93] {
        expect((luminance(face)+0.05)/(luminance(ink)+0.05) >= 4.5, "Charcoal contrast")
    }
}
