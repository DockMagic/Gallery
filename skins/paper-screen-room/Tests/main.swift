import Foundation

for width in [24.0, 40, 58, 160, 600] {
    let gap = Room.gap(width)
    expect(gap > 0 && gap <= min(15, width/4), "Garden leaves at least three quarters of the paper")
}
for i in 0..<12 {
    var values = [Double]()
    var speed = 0.0
    for tick in 0...720 {
        let v = Room.breeze(Double(tick)/6, i)
        if let prev = values.last { speed = max(speed,abs(v-prev)*6) }
        values.append(v)
    }
    expect(speed < 0.22, "Gentle motion")
    expect(values.min()! >= -1 && values.max()! <= 1, "Within travel limits")
    expect(values.max()! - values.min()! > 1.5, "Leaves move across the panel")
}
func luminance(_ rgb:Int) -> Double {
    func channel(_ shift:Int) -> Double {
        let x = Double((rgb >> shift)&255)/255
        return x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for bg in [0xfff9eb,0xead9bc,0xefd198,0xd0b588,0xb5da93] {
    for fg in [Room.primary, Room.secondary] {
        let ratio = (luminance(bg)+0.05)/(luminance(fg)+0.05)
        expect(ratio >= 4.5,"Charcoal contrast")
    }
}
