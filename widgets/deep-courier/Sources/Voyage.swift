import Foundation

typealias V = SIMD2<Double>
func length(_ v: V) -> Double { hypot(v.x,v.y) }
func unit(_ v: V) -> V { v / max(0.0001,length(v)) }
func pt(_ v: V) -> CGPoint { CGPoint(x:v.x,y:v.y) }

struct Flow {
    var center, force: V
    init(_ x: Double,_ y: Double,_ dx: Double,_ dy: Double) {
        center = V(x,y)
        force = V(dx,dy)
    }
}

struct Cove {
    let name, friend, parcel, thanks: String
    let start, end: V
    let ceiling, floor: [Double]
    let rocks: [(V,Double)]
    let pearls, jelly: [V]
    let flows: [Flow]
    let dark: Bool

    init(_ name:String,_ friend:String,_ parcel:String,_ thanks:String,
         _ left:Double,_ right:Double,_ ceiling:[Double],_ floor:[Double],
         _ rocks:[(V,Double)],_ pearls:[V],_ jelly:[V],_ flows:[Flow], dark:Bool = false) {
        self.name = name
        self.friend = friend
        self.parcel = parcel
        self.thanks = thanks
        start = V(65,left)
        end = V(579,right)
        self.ceiling = ceiling
        self.floor = floor
        self.rocks = rocks
        self.pearls = pearls
        self.jelly = jelly
        self.flows = flows
        self.dark = dark
    }

    // A hand-cut profile at each 54 point station. Both drawing and collision use it.
    func edge(_ roof:Bool,_ x:Double) -> Double {
        let a = roof ? ceiling : floor
        let u = min(12,max(0,x/54))
        let i = min(11,Int(u))
        return a[i] + (a[i+1]-a[i])*(u-Double(i))
    }
    func jellyAt(_ i:Int,_ t:Double) -> V {
        jelly[i] + V(6*sin(t*0.85+Double(i)),21*sin(t*1.18+Double(i)*3))
    }

    static let route = [
        Cove("Kelp Hollow","Otto","a little drum","Eight arms, one drum!",
             159,192,[69,33,19,34,58,29,12,24,68,44,25,45,81],
             [245,270,291,256,204,242,281,294,264,236,272,279,234],
             [],[V(160,178),V(299,100),V(477,182)],[V(383,166)],[Flow(295,225,0,-78)]),
        Cove("Ribbon Reef","Pip","a silk kite","A tail for the tide!",
             217,105,[64,80,125,72,36,64,113,160,91,40,23,34,62],
             [284,298,278,208,148,189,245,286,271,201,174,216,249],
             [],[V(174,125),V(362,230),V(492,99)],[V(274,119),V(475,174)],[Flow(186,107,-95,0)]),
        Cove("Twin Bells","Nell","two brass bells","Hear them sing together!",
             112,213,[52,27,42,75,42,26,35,29,16,30,94,114,67],
             [204,217,270,290,250,273,291,265,236,293,279,288,253],
             [(V(203,156),42),(V(419,149),37)],[V(138,211),V(299,80),V(495,233)],
             [V(314,179),V(481,110)],[Flow(214,230,0,-116),Flow(421,77,-82,0)]),
        Cove("Whistle Pass","Finn","a tin whistle","The reef has a new tune!",
             108,102,[75,28,51,125,166,104,46,32,88,140,64,29,68],
             [210,187,234,274,290,223,154,192,258,288,231,183,212],
             [],[V(207,238),V(328,92),V(483,220)],[V(142,165),V(410,161)],
             [Flow(244,205,0,124),Flow(366,112,-125,0),Flow(520,154,0,124)]),
        Cove("Lantern Grotto","Dot","a jar of stars","My own patch of sky!",
             182,121,[79,40,62,117,62,37,69,109,53,29,45,47,83],
             [261,283,243,261,247,199,226,272,287,235,207,244,259],
             [(V(206,182),26)],[V(135,213),V(280,98),V(455,211)],
             [V(325,160),V(504,100)],[Flow(407,176,0,110)],dark:true),
        Cove("Coral Crown","Cora","a gold ribbon","A bow for my crown!",
             223,212,[58,115,131,65,22,47,57,49,27,55,136,104,61],
             [277,295,248,169,178,266,297,269,169,195,257,288,270],
             [(V(323,192),32)],[V(191,113),V(319,251),V(442,103)],
             [V(134,166),V(249,138),V(507,162)],[Flow(317,113,0,85),Flow(426,111,-124,0)]),
        Cove("The Salt Loom","Otto","a woolly scarf","Eight loops should do!",
             146,170,[52,34,80,42,19,44,117,65,39,61,94,60,36],
             [279,254,214,263,288,277,248,212,287,257,213,265,284],
             [(V(180,138),44),(V(461,163),46)],[V(184,68),V(263,216),V(404,220)],
             [V(217,222),V(302,156),V(406,119)],[Flow(177,208,-130,0),Flow(377,161,0,-148)],dark:true),
        Cove("Moon Gate","Pip","a moon cake","Just in time for tea!",
             98,222,[59,24,39,72,127,55,24,29,55,96,103,61,94],
             [200,177,244,283,284,236,222,244,295,277,234,289,261],
             [(V(331,127),24),(V(477,210),23)],[V(208,212),V(332,69),V(523,199)],
             [V(140,149),V(273,181),V(402,132),V(546,167)],
             [Flow(197,213,0,-119),Flow(336,171,-99,0),Flow(446,116,0,140)]),
        Cove("Ink Narrows","Nell","a travel diary","Page one, a golden light.",
             211,115,[71,92,135,74,41,76,135,185,128,62,25,35,55],
             [288,277,282,215,172,197,269,296,260,184,151,212,238],
             [],[V(190,116),V(367,249),V(479,115)],[V(143,185),V(295,150),V(437,208)],
             [Flow(225,110,-136,0),Flow(331,210,0,-145),Flow(500,108,0,144)],dark:true),
        Cove("Starfall Trench","Finn","the last letter","You found us all!",
             128,202,[58,26,59,103,84,36,20,44,93,119,82,69,41],
             [222,231,263,290,257,218,205,226,264,290,267,277,235],
             [(V(176,216),25),(V(342,80),21),(V(493,221),19)],
             [V(216,222),V(304,63),V(458,244)],
             [V(115,157),V(254,168),V(400,138),V(555,145)],
             [Flow(159,179,-137,0),Flow(307,132,0,-85),Flow(444,179,0,93)],dark:true)
    ]
}

enum Gear: Int, CaseIterable {
    case tank, lamp, fins
    var title:String { ["Air tank","Lamp","Propeller"][rawValue] }
    var effect:String { ["12 more seconds per tank","A wider circle of light","20% more thrust"][rawValue] }
    var icon:String { ["wind","sun.max","fanblades"][rawValue] }
}

struct Bubble {
    var pos: V
    var age: Double = 0
    var side: Double
}

struct Voyage: Codable {
    var area = 0
    var paid = [0,0,0]
    var collected = 0
    var delivered = false
    var x = 65.0, y = 159.0
    var air = 40.0
    var cove:Cove { Cove.route[area] }
    var count:Int { area + (delivered ? 1:0) }
    var capacity:Double { 40 + 12*Double(paid[0]) }
    var radius:Double { 114 + 30*Double(paid[1]) }
    var thrust:Double { 155 + 31*Double(paid[2]) }
    var wallet:Int { collected.nonzeroBitCount + count*2 - paid.reduce(0) { $0 + [0,3,8][$1] } }
    var pos:V {
        get { V(x,y) }
        set { x = newValue.x; y = newValue.y }
    }
    func has(_ i:Int) -> Bool { collected & (1 << (area*3+i)) != 0 }
    func cost(_ gear:Gear) -> Int { [3,5,0][paid[gear.rawValue]] }
    mutating func buy(_ gear:Gear) {
        guard cost(gear)>0, wallet >= cost(gear) else { return }
        paid[gear.rawValue] += 1
        if gear == .tank && air > 0 { air += 12 }
    }
    mutating func restartArea() {
        guard !delivered else { return }
        pos = cove.start
        air = capacity
    }
    mutating func next() {
        guard delivered, area < 9 else { return }
        area += 1
        delivered = false
        restartArea()
    }
    func encode() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func read(_ string:String?) throws -> Voyage {
        guard let string else { return Voyage() }
        let v = try JSONDecoder().decode(Voyage.self,from:Data(string.utf8))
        guard (0..<10).contains(v.area), v.paid.count == 3,
              v.paid.allSatisfy({ (0...2).contains($0) }),
              v.collected >= 0, v.collected < (1 << (3*v.area+3)), v.wallet >= 0,
              (0...v.capacity).contains(v.air), (24...624).contains(v.x), (15...305).contains(v.y)
        else { throw CocoaError(.coderReadCorrupt) }
        return v
    }
}

struct Dive {
    var state = Voyage()
    var velocity = V.zero, steering = V.zero
    var time = 0.0, immunity = 0.0, sparkle = 0.0
    var facing = 1.0
    var bubbles = [Bubble]()
    var running = false
    var finished:Bool { state.delivered || state.air <= 0 }
    mutating func stop() {
        running = false
        steering = .zero
    }
    mutating func advance(_ seconds:Double) {
        guard running, !finished, seconds>0, seconds<0.45 else { return }
        let steps = Int(ceil(seconds*90))
        for _ in 0..<steps where running { tick(seconds/Double(steps)) }
    }
    mutating func tick(_ dt:Double) {
        let c = state.cove
        let p = state.pos
        time += dt
        immunity = max(0,immunity-dt)
        sparkle = max(0,sparkle-dt)
        if steering.x != 0 { facing = steering.x.sign == .minus ? -1:1 }
        var target = unit(steering)*state.thrust
        for f in c.flows {
            target += f.force * min(1,max(0,(64-length(f.center-p))/25))
        }
        velocity += (target-velocity)*(1-exp(-4.3*dt))
        var q = p + velocity*dt
        func repel(_ n:V,_ depth:Double) {
            q += n*depth
            velocity -= n*min(0,velocity.x*n.x+velocity.y*n.y)
        }
        if q.x < 34 { repel(V(1,0),34-q.x) }
        if q.x > 614 { repel(V(-1,0),q.x-614) }
        for roof in [true,false] {
            let i = Int(q.x/54)
            for k in max(0,i-1)...min(11,i+1) {
                let x = Double(k)*54
                let a = V(x,c.edge(roof,x))
                let b = V(x+54,c.edge(roof,x+54))
                let d = b-a
                let t = ((q.x-x)*d.x+(q.y-a.y)*d.y)/(d.x*d.x+d.y*d.y)
                let delta = q - (a + d*min(1,max(0,t)))
                let r = length(delta)
                if r < 22 { repel(unit(delta),22-r) }
            }
        }
        for (center,size) in c.rocks {
            let r = length(q-center)
            if r < size+21 { repel(unit(q-center),size+21-r) }
        }
        state.pos = q
        state.air = max(0,state.air-dt)
        for i in c.jelly.indices where immunity == 0 {
            let d = q-c.jellyAt(i,time)
            if length(d) < 34 {
                immunity = 1.65
                velocity = unit(d)*220
                state.air = max(0,state.air-6)
            }
        }
        if state.air == 0 { stop(); return }
        for i in c.pearls.indices where !state.has(i) && length(q-c.pearls[i])<30 {
            state.collected |= 1 << (state.area*3+i)
            sparkle = 0.7
        }
        if length(q-c.end) < 49 { state.delivered = true; stop() }
        for i in bubbles.indices {
            bubbles[i].age += dt
            bubbles[i].pos += V(-18*bubbles[i].side+7*sin(time*6),-23)*dt
        }
        bubbles.removeAll { $0.age>1.1 }
        if length(velocity)>12, (bubbles.last?.age ?? 1)>0.12 {
            bubbles.append(Bubble(pos:q+V(-27*facing,sin(time*21)*4),side:facing))
        }
    }
}
