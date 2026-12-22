import Foundation

struct Water: Equatable {
    let side: Bool
    let pool: CGRect
    init(bounds: CGRect, side: Bool, obstacles: [CGRect]) {
        self.side = side
        var lo = side ? bounds.minY : bounds.minX
        var hi = side ? bounds.maxY : bounds.maxX
        for obstacle in obstacles where !obstacle.isEmpty {
            if side {
                if obstacle.midY < bounds.midY { lo = max(lo, obstacle.maxY) }
                else { hi = min(hi, obstacle.minY) }
            } else {
                hi = min(hi, obstacle.minX)
            }
        }
        let available = side ? CGRect(x:0,y:lo,width:bounds.width,height:max(0,hi-lo))
                             : CGRect(x:lo,y:0,width:max(0,hi-lo),height:bounds.height)
        pool = available.insetBy(dx: 2, dy: 2)
    }
    var unit: CGFloat { side ? pool.width : pool.height }
    var length: CGFloat { side ? pool.height : pool.width }
    var count: Int {
        guard !pool.isEmpty, min(length,unit) > 14 else { return 0 }
        return min(6,max(1,Int((length/unit / (side ? 2.6 : 4.35)).rounded())))
    }
    var radius: CGFloat {
        min(pool.width/2.14, pool.height/(side ? 1.9 : 1.4))
    }
    func fit(_ p: CGPoint, _ size: CGFloat) -> CGPoint {
        let safe = pool.insetBy(dx:size*1.06,dy:size*(side ? 0.94 : 0.69))
        return CGPoint(x:max(safe.minX,min(safe.maxX,p.x)),y:max(safe.minY,min(safe.maxY,p.y)))
    }
}

struct Ray {
    var center: CGPoint
    var size: CGFloat
    var heading: CGFloat
    var phase: Double
    var brightness: Double

    func distance(to point: CGPoint) -> CGFloat {
        hypot(point.x-center.x, point.y-center.y)
    }

    static func patrol(_ i: Int, _ water: Water, _ t: Double) -> Ray {
        let phase = (water.side ? [-1.67,-1.0,2.55,1.3,3.5,5.5] : [-0.77,2.95,4.1,3.14,3.5,5.5])[i]
        let depth = [0.84,0.67,0.97,0.74,0.82,0.62][i] + 0.026*sin(t*0.28+phase)
        let size = water.radius*depth
        let wave = t*(0.115 + 0.043*depth) + phase
        let travel = (Double(i) + 0.5 + 0.35*sin(wave))/Double(water.count)
        let across = 0.5 + (1-depth)*0.42*sin(phase+t*0.41)
        let pool = water.pool
        let point = CGPoint(x:pool.minX+pool.width*(water.side ? across : travel),
                            y:pool.minY+pool.height*(water.side ? travel : across))
        let turn = tanh(3*cos(wave))
        let angle = water.side ? 1.57 + 1.32*turn : 0.71*turn
        return Ray(center: water.fit(point,size),size:size,heading:angle,phase:phase,brightness:depth)
    }
}

// A per-view integrator. Hover changes the destination once, so another
// ray crossing the route cannot steal the pointer mid-turn.
final class School {
    private(set) var rays: [Ray] = []
    private var last: Double?
    private var former: Water?
    private var destination: CGRect?
    private(set) var leader: Int?

    func frame(water: Water, focus: CGRect?, t: Double) -> [Ray] {
        guard water.count > 0 else { return [] }
        let reset = former != water || last == nil || t < (last ?? 0)
        let dt = min(0.25, max(0, t - (last ?? t)))
        if reset {
            rays = (0..<water.count).map { Ray.patrol($0,water,t) }
            former = water
        }
        last = t
        if reset || focus != destination {
            destination = focus
            leader = focus.flatMap { r in
                rays.indices.min { rays[$0].distance(to:r.center) < rays[$1].distance(to:r.center) }
            }
        }
        for i in rays.indices {
            var goal = Ray.patrol(i,water,t)
            var ray = rays[i]
            if let r = focus, leader == i {
                goal.size = water.radius * 0.98
                let side = water.side
                let hover = CGPoint(x:r.midX + sin(t*0.63)*water.unit*0.056,
                                    y:r.midY + (side ? min(19,r.height*0.36) : 0) + cos(t*0.79)*water.unit*0.045)
                goal.center = water.fit(hover,goal.size)
                let dx = goal.center.x - ray.center.x, dy = goal.center.y - ray.center.y
                let angle = atan2(dx,-dy)
                let settle = reset ? 0.0 : min(1,max(0,hypot(dx,dy)/water.unit*1.8 - 0.16))
                goal.heading = angle*settle + (0.035 + 0.16*sin(t*0.57))*(1-settle)
                goal.brightness = 1
            }
            if reset { rays[i] = goal; continue }
            let d = ray.distance(to:goal.center)
            let maxSpeed = water.unit * (leader == i ? 1.15 : 0.56)
            let f = min(1-exp(-dt*1.55),dt*maxSpeed/max(0.01,d))
            ray.center.x += (goal.center.x-ray.center.x)*f
            ray.center.y += (goal.center.y-ray.center.y)*f
            let ease = 1-exp(-dt*2.3)
            let angle = goal.heading-ray.heading
            let delta = atan2(sin(angle),cos(angle))
            ray.heading += min(1.65*dt,max(-1.65*dt,delta*ease))
            ray.size += (goal.size-ray.size)*ease
            ray.brightness += (goal.brightness-ray.brightness)*ease
            ray.center = water.fit(ray.center,ray.size)
            rays[i] = ray
        }
        return rays.sorted { $0.brightness < $1.brightness }
    }
}
