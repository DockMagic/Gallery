import SwiftUI

struct Landings: View {
    let stop: Stop
    let hotel: Hotel
    let moving: Int?
    var body: some View {
        VStack(spacing:0) {
            VStack(spacing:7) {
                Text("Landings").font(.system(size:18,weight:.semibold,design:.serif))
                HStack(spacing:4) {
                    Luggage(size:16)
                    Text("Suitcases").font(.system(size:12,weight:.semibold)).foregroundStyle(gold)
                }
            }.frame(width:108,height:108)
            ForEach(Hotel.floors.reversed(),id:\.self) { floor in
                let guests = stop.waiting(on:floor,in:hotel,excluding:moving)
                ZStack {
                    Hall(showLights: guests.count < 2)
                    if guests.count <= 3 {
                        group(guests, size: guests.count == 1 ? 33 : guests.count == 2 ? 27 : 21)
                    } else {
                        VStack(spacing:2) {
                            group(Array(guests.prefix(3)),size:20)
                            group(Array(guests.dropFirst(3)),size:20)
                        }
                    }
                }.frame(width:108,height:56)
            }
        }
    }

    func group(_ guests:[Int], size:Double) -> some View {
        HStack(spacing:2) {
            ForEach(guests,id:\.self) { i in
                HStack(spacing:size > 22 ? 3 : 0) {
                    Portrait(index:i).scaleEffect(size/40).frame(width:size,height:size)
                    Text("\(hotel.guests[i].bags)")
                        .font(.system(size:size > 22 ? 14:11,weight:.bold)).monospacedDigit()
                        .foregroundStyle(ink)
                        .frame(width:size > 22 ? 16:11,height:size > 22 ? 19:15)
                        .background(metal,in:RoundedRectangle(cornerRadius:3))
                }
            }
        }
    }
}

// A carpeted corridor seen in section, with brass wall lights and panelled wainscot.
private struct Hall: View {
    let showLights: Bool
    var body: some View {
        Canvas { g,s in
            let w = s.width
            g.paint(panel(0,0,w,56),[Color(0x25191b),Color(0x773e29),Color(0x452320)],across:false)
            for x in stride(from:6.0,through:w-4,by:12) {
                g.line([pt(x,1),pt(x,33)],gold.opacity(0.17))
                g.fill(polygon([pt(x,8),pt(x+3,15),pt(x,22),pt(x-3,15)]),with:.color(gold.opacity(0.12)))
            }
            g.paint(panel(0,32,w,2),brass,across:false)
            for x in stride(from:3.0,through:w-12,by:17) {
                g.stroke(panel(x,36,14,8,1),with:.color(bronze))
            }
            g.paint(panel(0,46,w,6),[Color(0x80261f),Color(0xac4930),Color(0x5d2322)],across:false)
            g.paint(panel(0,52,w,4),brass,across:false)
            g.paint(panel(w-4,0,4,52))
            if showLights {
                for x in [9.0,w-12] {
                    g.fill(circle(x,20,16),with:.radialGradient(Gradient(colors:[gold.opacity(0.66),.clear]),center:pt(x,20),startRadius:1,endRadius:16))
                    g.paint(panel(x-2,16,4,13,2))
                    g.paint(panel(x-3.5,14,7,10,2),[gold,cream,gold])
                }
            }
        }.clipped()
    }
}
