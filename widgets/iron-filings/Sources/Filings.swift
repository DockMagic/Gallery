import Foundation

struct Particle {
    var p:CGPoint
    var angle:Double
    var length:Double
    var strength:Double=0.32

    func toward(_ target:Particle, _ t:Double)->Particle {
        let turn=(target.angle-angle).remainder(dividingBy:.pi)
        let x=p.x+(target.p.x-p.x)*t
        let y=p.y+(target.p.y-p.y)*t
        return Particle(p:CGPoint(x:x,y:y),angle:angle+turn*t,length:length,strength:strength+(target.strength-strength)*t)
    }
}

struct Bed {
    static let count=6400
    var grains:[Particle]
    var bars:[Bar]
    init(_ sheet:Sheet) {
        var r=Grain(n:UInt64(clamping:sheet.seed) &+ 1)
        let field=Field(sheet.bars)
        bars=sheet.bars
        let map=ChainMap(field,bars)
        let offsets=sheet.offsets
        grains=[]
        grains.reserveCapacity(Self.count)
        for i in 0..<Self.count {
            // A low-discrepancy sequence keeps even a small tile subset spread out.
            let u=(Double(i)*0.754877666+0.5).truncatingRemainder(dividingBy:1)
            let v=(Double(i)*0.569840296+0.5).truncatingRemainder(dividingBy:1)
            var p=CGPoint(x:9+542*u+8*(r.next()-0.5),y:9+336*v+8*(r.next()-0.5))
            if offsets.count==2*Self.count {
                p.x += Double(Int8(bitPattern:offsets[2*i]))/10
                p.y += Double(Int8(bitPattern:offsets[2*i+1]))/10
            }
            let random=r.next(), length=1.7+3.2*r.next()
            let b=field.value(p)
            let a=b == .zero ? random*Double.pi : atan2(Double(b.y),Double(b.x))+(random-0.5)*0.14
            var distance=300.0
            for (q,_) in field.poles { distance=min(distance,hypot(p.x-q.x,p.y-q.y)) }
            let proximity=max(0,1-distance/165)
            let pile=max(0,1-distance/28)
            let chain=map.weight(p)
            let strength=bars.isEmpty ? 0.32 : 0.16*proximity+chain*(0.22+0.68*proximity)+pile*0.9
            grains.append(Particle(p:p,angle:a,length:length,strength:strength))
        }
    }
}

extension Sheet {
    mutating func settle(from old:Sheet, bed:Bed) {
        if old.seed != seed { offsets=[] }
        let active=bars.filter { old.seed != seed || !old.bars.contains($0) }
        guard !active.isEmpty else { return }
        let poles=Field(active).poles
        if offsets.count != 2*Bed.count { offsets=Array(repeating:0,count:2*Bed.count) }
        for (i,grain) in bed.grains.enumerated() {
            let p=grain.p
            var best=42.0
            var delta=CGPoint.zero
            for (q,_) in poles {
                let d=hypot(q.x-p.x,q.y-p.y)
                if d<best {
                    best=d
                    delta=CGPoint(x:q.x-p.x,y:q.y-p.y)
                }
            }
            guard best<42, best>2 else { continue }
            // Limit total displacement from the landing spot, even during a long drag.
            let k=min(0.5,0.9*(1-best/42))
            let x=Double(Int8(bitPattern:offsets[i*2]))/10+k*delta.x
            let y=Double(Int8(bitPattern:offsets[i*2+1]))/10+k*delta.y
            let limit=10/max(10,hypot(x,y))
            offsets[i*2]=UInt8(bitPattern:Int8((x*limit*10).rounded()))
            offsets[i*2+1]=UInt8(bitPattern:Int8((y*limit*10).rounded()))
        }
    }
}

struct Swivel {
    var start:Bed
    var end:Bed
    var since:TimeInterval
    static let duration=0.35
    init(_ sheet:Sheet) {
        end=Bed(sheet)
        start=end
        since = -.infinity
    }
    func fraction(_ now:TimeInterval)->Double {
        let t=min(1,max(0,(now-since)/Self.duration))
        return t*t*(3-2*t)
    }
    mutating func update(_ sheet:Sheet, at now:TimeInterval, fresh:Bool, instant:Bool) {
        let t=fraction(now)
        if !fresh && !instant {
            if t==1 { start=end }
            else {
                for i in start.grains.indices {
                    start.grains[i]=start.grains[i].toward(end.grains[i],t)
                }
            }
        }
        end=Bed(sheet)
        if instant || fresh { start=end }
        since = instant ? -.infinity : now
    }
}

// Integrate the normalized sum, measuring distance along each curve in paper points.
extension Field {
    func traces(_ bars:[Bar], angles:[Double], visit:(CGPoint,Double,Double)->Void) {
        let sheet=CGRect(x:4,y:4,width:552,height:346)
        for bar in bars {
            let north=bar.pole(1)
            for degrees in angles {
                let a=bar.angle+degrees * .pi/180
                var p=CGPoint(x:north.x+3*cos(a),y:north.y+3*sin(a))
                for step in 0..<720 {
                    guard sheet.contains(p) else { break }
                    let v=value(p)
                    let magnitude=hypot(v.x,v.y)
                    guard magnitude>1e-12 else { break }
                    visit(p,atan2(v.y,v.x),Double(step)*2)
                    p.x += 2*v.x/magnitude
                    p.y += 2*v.y/magnitude
                    if poles.contains(where:{ hypot($0.0.x-p.x,$0.0.y-p.y)<2.1 }) { break }
                }
            }
        }
    }
}

// A two-point grid estimates the distance to the nearest chain once per field edit.
struct ChainMap {
    var weights=[Float](repeating:0,count:280*177)
    init(_ field:Field,_ bars:[Bar]) {
        field.traces(bars,angles:(0..<32).map{ (Double($0)+0.5)*11.25 }) { p,_,_ in
            let x=Int(p.x/2), y=Int(p.y/2)
            for j in (y-1)...(y+1) {
                for i in (x-1)...(x+1) {
                    let dx=Double(2*i+1)-p.x, dy=Double(2*j+1)-p.y
                    let index=j*280+i
                    weights[index]=max(weights[index],Float(1.15-0.16*(dx*dx+dy*dy)))
                }
            }
        }
    }
    func weight(_ p:CGPoint)->Double {
        let x=min(279,max(0,Int(p.x/2))), y=min(176,max(0,Int(p.y/2)))
        return min(1,Double(weights[y*280+x]))
    }
}
