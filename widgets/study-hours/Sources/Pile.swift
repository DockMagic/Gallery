import Foundation

struct Resting {
    let session:Session
    let x,y,size:CGFloat
    let tilt:Double

    static func pile(_ entries:[Session])->[Resting] {
        guard !entries.isEmpty else {return []}
        let seeds = entries.map { s -> (Session,CGFloat,Double,CGFloat) in
            let seed = s.id.uuidString.utf8.reduce(UInt32(2166136261)){($0 ^ UInt32($1)) &* 16777619}
            let mixed = (seed ^ (seed >> 16)) &* 2246822519
            let hash = mixed ^ (mixed >> 13)
            let angle = Double(hash%121)-60
            let bias = CGFloat((hash>>12)%1000)/999
            let weight = 0.76 + 0.36 * sqrt(min(1,CGFloat(s.minutes)/60))
            return (s,weight,angle,bias)
        }
        var scale = min(36,122/sqrt(CGFloat(entries.count)))
        // Sample the surface of the heap. Each new curved underside finds a
        // low pocket, then adds its own upper arc to the surface.
        while true {
            let bins = max(82,Int(400/scale))
            let step = 82/CGFloat(bins)
            var surface = Array(repeating:CGFloat.zero,count:bins+1)
            var result:[Resting] = []
            var peak:CGFloat = 0
            for (session,weight,angle,bias) in seeds {
                let d = weight*scale
                let r = d*(session.skill == .writing ? 0.31:0.37)
                let margin = Int(ceil(d*0.51/step))
                let radius = Int(r/step)
                let arc = (0...radius).map{ i -> CGFloat in
                    let dx = CGFloat(i)*step
                    return sqrt(max(0,r*r-dx*dx))
                }
                var best = CGFloat.infinity
                var center = margin
                var height:CGFloat = 0
                for i in margin...(bins-margin) {
                    var h = d*0.48
                    for j in -radius...radius {h = max(h,surface[i+j]+arc[abs(j)])}
                    let score = h + d*0.21*abs(CGFloat(i)/CGFloat(bins)-bias)
                    if score < best {best = score;center = i;height = h}
                }
                for j in -radius...radius {
                    surface[center+j] = max(surface[center+j],height+arc[abs(j)])
                }
                peak = max(peak,height+d*0.56)
                result.append(Resting(session:session,x:9+CGFloat(center)*step,y:136-height,size:d,tilt:angle))
            }
            if peak <= 106 {return result}
            scale *= min(0.94,sqrt(100/peak))
        }
    }
}
