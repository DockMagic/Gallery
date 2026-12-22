import SwiftUI
import DockMagicKit

func ink(_ hex:Int) -> Color {
    Color(red:Double(hex >> 16)/255,green:Double(hex >> 8 & 255)/255,blue:Double(hex & 255)/255)
}
let lights = [0xff996e,0x61e1df,0xc3a1ff,0xffce62,0xfd88be,0x94b6ff]
struct Dusk: View {
    let ids:[Int]
    let totals:[Int]
    let phase:Double
    var small = false
    @State private var dropped:Int?
    @State private var lift = 0
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        Canvas { ctx,size in
            let w = small ? 64 : 218
            let h = small ? 42 : 108
            let unit = min(size.width/CGFloat(w),size.height/CGFloat(h))
            ctx.translateBy(x:(size.width-CGFloat(w)*unit)/2,y:(size.height-CGFloat(h)*unit)/2)
            ctx.scaleBy(x:unit,y:unit)
            func box(_ x:Int,_ y:Int,_ a:Int,_ b:Int,_ color:Int,_ alpha:Double = 1) {
                ctx.fill(Path(CGRect(x:x,y:y,width:a,height:b)),with:.color(ink(color).opacity(alpha)),style:FillStyle(antialiased:false))
            }
            let base = h - (small ? 4 : 19)
            ctx.fill(Path(CGRect(x:-100,y:-100,width:w+200,height:h+200)),with:.linearGradient(Gradient(colors:[ink(0x201b54),ink(0x764c99),ink(0xf37b94),ink(0xffc17e)]),startPoint:.zero,endPoint:CGPoint(x:0,y:base-10)))
            for i in 0..<(small ? 9 : 62) {
                let x = (i*73+i*i*13)%w, y = (i*i*7+i*11)%max(2,base/2)
                box(x,y,1,1,0xffecdf,0.65)
                if i%11 == 3 { box(x-1,y,3,1,0xffecd8); box(x,y-1,1,3,0xffecd8) }
            }
            let r = small ? 6 : 14
            let sun = w*4/5
            for y in -r...r {
                if y > 2 && y%4 == 0 { continue }
                let d = Int(sqrt(Double(r*r-y*y)))
                box(sun-d,base/2+y,2*d+1,1,y<0 ? 0xffedac : 0xffc587)
            }
            if !small {
                for (x,y) in [(6,32),(58,18),(107,39),(182,23),(147,49),(15,54)] {
                    box(x,y,31,1,0xffadac,0.75); box(x+5,y-2,17,2,0xffa3b9,0.55)
                    box(x+10,y-4,8,2,0xffb0c2,0.45); box(x-5,y+2,13,1,0xffc7ad,0.65)
                }
            }
            for layer in 0...1 {
                for x in stride(from:0,to:w,by:small ? 4 : 7) {
                    let a = (x*x+3*x+layer*17)%max(3,base/4)+base/5-layer*base/9
                    let c = layer == 0 ? 0x965286 : 0x513e79
                    box(x,base-a,small ? 4 : 7,a,c)
                    box(x+1,base-a-2,3,2,c)
                    if !small {
                        box(x+2,base-a-6,1,4,c)
                        for j in stride(from:3,to:a,by:4) { box(x+2,base-a+j,2,1,0xffad92,0.55) }
                    }
                }
            }
            box(-10,base-3,w+20,h,0x201d49)
            if !small {
                box(0,base+3,w,16,0x393166)
                for i in 0..<115 {
                    let x = (i*47)%w
                    box(x,base+3+(i*i+3*i)%17,2+i%9,1,abs(x-sun)<14 ? 0xff9678 : 0x9372c6,0.42)
                }
                box(0,base,w,1,0x8062a3)
                for x in stride(from:4,to:w,by:13) {
                    box(x,base-7,1,7,0x201b43); box(x-1,base-8,3,2,0xffdf9a)
                    box(x,base+4,2,3,0xf09783,0.6)
                }
            }
            let pitch = small ? 20 : 41
            let half = small ? 6 : 14
            let highest = ids.map { totals[$0]/1800 }.max() ?? 0
            let step = min(small ? 3.0 : 6.0,Double(base-half-(small ? 9 : 20))/Double(max(1,highest)))
            for (slot,id) in ids.enumerated() {
                let x = w/2 + (2*slot+1-ids.count)*pitch/2
                let floors = totals[id]/1800
                let tint = lights[id%lights.count]
                let bottom = base-half/2-2
                let height = Int(Double(floors)*step)+(small ? 2 : 4)
                let roof = bottom-height
                let gap = dropped == id ? lift : 0
                for k in -half..<half {
                    let dy = (half-abs(k))/2
                    box(x+k,roof+dy,1,height,k<0 ? 0x453565 : 0x231e48)
                    box(x+k,roof+dy,1,height,tint,k<0 ? 0.26 : 0.09)
                    if gap > 0 {
                        box(x+k,roof+dy,1,Int(step),0x34274c)
                        box(x+k,roof+dy-gap,1,Int(step),k<0 ? 0x674879 : 0x35224e)
                    }
                    box(x+k,roof+dy-gap,1,small ? 1 : 2,tint)
                    box(x+k,roof-dy-gap,1,2*dy+1,0x382955)
                    box(x+k,roof-dy-gap,1,2*dy+1,tint,0.74)
                }
                let strideX = small ? 2 : 4
                for f in 0..<min(floors,base) {
                    let y = bottom-Int(Double(f+1)*max(1,step))
                    if y < roof { break }
                    for k in stride(from:-half+1,to:half,by:strideX) {
                        let seed = (f*31+(k+half)*7+id*3)%17
                        let lit = seed<10 || (seed==12 && Int(phase/3)%2==0)
                        box(x+k,y+1+(half-abs(k))/2-(f==floors-1 ? gap : 0),small ? 1 : 2,step>=5 ? 3 : 1,lit ? (seed%3==1 ? tint : 0xffdf93) : 0x261e46)
                    }
                }
                if !small {
                    box(x-5,roof-5-gap,9,5,0x382951); box(x-5,roof-5-gap,9,2,0xffcfb5)
                    box(x+4,roof-10-gap,1,11,0x281e49); box(x+4,roof-11-gap,2,2,0xff696f)
                    box(x-2,bottom+2,4,4,tint)
                    box(x-19,base-5,2,6,0x282040); box(x-21,base-11,6,7,0x184559)
                    box(x-20,base-14,4,7,0x317079); box(x-20,base-12,2,5,0x68b8a5)
                }
            }
        }
        .clipped()

        .onChange(of:totals) { old,new in
            if !reduced, let i = ids.first(where:{ old.indices.contains($0) && old[$0] < new[$0] && new[$0]-old[$0] <= 45 && old[$0]/1800 < new[$0]/1800 }) {
                dropped = i
                Task {
                    for distance in [7,6,4,2,0,1,0] {
                        lift = small ? distance/2 : distance
                        try? await Task.sleep(for:.milliseconds(65))
                    }
                    dropped = nil
                }
            }
        }
    }
}
