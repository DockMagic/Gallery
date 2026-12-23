import SwiftUI

func linen(_ size: CGSize) -> Image {
    let rim = Rim(size,radius: 8)
    var cloth = Pixels(size)
    var rng = Crumbs(seed: 784)
    let count = round(rim.length/8.7)
    let rate = Double.pi*2/rim.length
    for j in 0..<cloth.h {
        let y = Double(j)*0.5 + 0.25
        for i in 0..<cloth.w {
            let x = Double(i)*0.5 + 0.25
            let a = (x + 0.25*sin(y*0.22+x*0.12) + 0.37*sin(x*0.68))*1.99
            let b = (y + 0.20*cos(x*0.23-y*0.16) + 0.23*cos(y*0.91))*1.91
            let warp = cos(a), weft = sin(b)
            var shade = 14*(abs(warp)+abs(weft)-1.26) + 11*warp*weft
            shade += 4*sin(a*2) + 4*sin(b*2) + (rng.next()-0.5)*25
            shade += 5*sin(y*0.41 + x*0.17) + 5*cos(x*0.63-y*0.06)
            let (d,s,nx,ny) = rim.sample(x,y)
            let t = rate*s
            let light = -nx*0.4-ny
            let fold = 5.4 + 0.36*sin(t*17)
            shade += (14*light-18)*bell((d-0.6)/0.8)
            shade += 13*bell((d-fold+1.35)/1.4) - 32*bell((d-fold)/0.76)
            shade -= 10*bell((d-fold-1)/1.5)
            // Running stitch with a small indentation at each needle hole.
            let stitch = t*count + 0.65*sin(7*t) + 0.32*cos(21*t)
            let offset = d - 1.88 - 0.24*sin(stitch+2*sin(13*t))
            let thread = smooth((cos(stitch)+0.62)*4.5)
            shade -= 57*thread*bell((offset-0.48)/0.77)
            shade += 78*thread*bell((offset+0.12)/0.76)
            shade -= 29*bell((cos(stitch)+0.5)/0.31)*bell(offset/0.84)
            let u = rim.w > rim.h ? x : y
            let v = rim.w > rim.h ? y : x
            let dust = sin(u*0.069+v*0.23) + 0.6*cos(u*0.135-v*0.17)+0.39*sin(v*0.66+u*0.18)
            let flour = smooth((dust-0.68)*1.2) * (0.28+0.72*square(rng.next()))
            cloth.set(j*cloth.w+i, 179+shade+flour*79, 162+shade+flour*96, 142+shade+flour*114)
        }
    }
    return cloth.image()
}

struct Cloth: View {
    let size: CGSize
    let slots: [CGRect]
    let side: Bool
    let controls: [CGRect]
    var body: some View {
        Bakery.shared.cloth(size).resizable()
            .overlay {
                Canvas { g, _ in
                    // Compressed linen at the corners of the pastries. These
                    // short folds run from the hem under the pastry's shadow.
                    for (i,slot) in slots.enumerated() {
                        for far in [true,false] {
                            let skew = 0.7*sin(Double(i)*2.7 + (far ? 1.0 : 0.0))
                            for trailing in [false,true] {
                                let sign = trailing ? -1.0 : 1.0
                                let edge = far ? -1.0 : 1.0
                                let a = trailing ? (side ? slot.maxY : slot.maxX) : (side ? slot.minY : slot.minX)
                                let b = far ? (side ? size.width : size.height) : 0.0
                                func point(_ u:Double,_ v:Double) -> CGPoint {
                                    let along = a + sign*u, across = b + edge*v
                                    return side ? CGPoint(x:across,y:along) : CGPoint(x:along,y:across)
                                }
                                var fold = Path()
                                fold.move(to:point(-1.2,1.8))
                                fold.addQuadCurve(to:point(4+skew,9),control:point(1.1+skew,4))
                                fold.addQuadCurve(to:point(-1.2,1.8),control:point(-1.5+skew,5.7))
                                g.fill(fold,with:.linearGradient(Gradient(colors:[.brown.opacity(0.08),.black.opacity(0.35)]),
                                                                startPoint:point(0,2),endPoint:point(3,8)))
                                g.fill(fold.offsetBy(dx:side ? 0 : sign*1.4,dy:side ? sign*1.4 : 0),
                                       with:.color(.white.opacity(0.26)))
                            }
                        }
                    }
                    for rect in controls {
                        // A shallow pressed hollow in the same cloth.
                        let center = CGPoint(x:rect.midX,y:rect.midY)
                        let radius = min(rect.width,rect.height)*0.62
                        let well = CGRect(x:center.x-radius,y:center.y-radius,width:2*radius,height:2*radius)
                        g.fill(Path(ellipseIn:well),with:.radialGradient(Gradient(stops:[
                            .init(color: .white.opacity(0.38),location:0),
                            .init(color: .white.opacity(0.26),location:0.60),
                            .init(color: .brown.opacity(0.36),location:0.76),
                            .init(color: .white.opacity(0.32),location:0.86),
                            .init(color: .white.opacity(0),location:1)
                        ]),center:center,startRadius:0,endRadius:radius))
                    }
                }
            }
    }
}
