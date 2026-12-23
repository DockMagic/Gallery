import Foundation
import AppKit

// Known Gray–Scott examples. Karl Sims, Reaction-Diffusion Tutorial, mitosis and coral growth.
expect(Strain.spots.pair == Rates(f:367,k:649), "Mitosis uses 0.0367, 0.0649")
expect(Strain.coral.pair == Rates(f:545,k:620), "Coral uses 0.0545, 0.0620")
expect(Rates.label(350) == "0.0350", "Show chart precision including trailing zero")
expect(Rates.chart(0,1) == Rates(f:100,k:450), "Lower left corner")
expect(Rates.chart(1,0) == Rates(f:800,k:750), "Upper right corner")
expect(Rates.chart(0.5,0.5) == Rates(f:450,k:600), "Chart centre")
expect(Rates.chart(1e300,-1e300) == Rates(f:800,k:750), "A drag far outside hits the corner")
expect(Rates.chart(.nan,0) == nil && Rates.chart(1,.infinity) == nil, "Reject nonfinite chart points")
expect(Rates(f:500,k:500).preset == nil, "Custom points do not masquerade as presets")
for s in Strain.allCases {
    let point = s.pair.position
    expect(Rates.chart(point.x,point.y)?.preset == s, "Round trip for " + s.rawValue)
}

var blank = Culture()
let mid = CGPoint(x:0.5,y:0.5)
let center = 56*112+56
blank.advance(2)
expect(blank == Culture() && blank.empty, "Zero seeds stays blank")
expect(!blank.dab(CGPoint(x:0,y:0)) && !blank.dab(CGPoint(x:1e120,y:0)), "Ignore clicks outside the glass")
expect(!blank.dab(CGPoint(x:Double.nan,y:0.5)), "Reject nonfinite coordinates")
expect(blank.dab(mid) && !blank.empty, "One seed")
let first = blank
expect(blank.dab(CGPoint(x:0.25,y:0.25)) && blank != first, "Two separate seeds")
expect(blank.dab(mid,erase:true) && !blank.empty && blank.b[center] == 0, "Erase only the selected patch")
expect(blank.dab(CGPoint(x:0.25,y:0.25),erase:true) && blank.empty, "Erase back to zero")
expect(blank.dab(CGPoint(x:0.5,y:0)) && blank.b[56] > 0, "Rim seed stays on the plate")

// A=.5, B=.25. Reaction=.03125, feed=.02 and loss=.025. Diffusion vanishes in a constant field.
var flat = Culture()
flat.a = Array(repeating:0.5,count:Culture.count)
flat.b = Array(repeating:0.25,count:Culture.count)
flat.rates = Rates(f:400,k:600)
flat.advance(1)
expect(abs(flat.a[center]-0.48875) < 1e-6, "Uniform A reaction and feed")
expect(abs(flat.b[center]-0.25625) < 1e-6, "Uniform B reaction and removal")
expect(flat.b[56] == flat.b[center], "No flux at north rim")
expect(flat.b[0] == 0 && flat.a[0] == 1, "No cells outside the circular domain")
var impulse = Culture()
impulse.b[center] = 0.5
impulse.rates = Rates(f:400,k:600)
impulse.advance(1)
expect(abs(impulse.b[center]-0.54) < 1e-6, "0.5 - 0.16 + 0.25 - 0.05")
expect(abs(impulse.b[center+1]-0.04) < 1e-6 && impulse.b[center+2] == 0, "One step spreads B by one cell")
expect(impulse.a[center] == 0.75 && impulse.a[center+1] == 1, "Simultaneous update")
// Integer inclusion covers the exact rim even where decimal fractions are
// inexact. A fresh culture per trial prevents nearby seeds masking a failure.
for preset in Strain.allCases {
    var trials = 0
    for row in 0...10 {
        for col in 0...10 where (col-5)*(col-5)+(row-5)*(row-5) <= 25 {
            var d = Culture()
            d.rates = preset.pair
            let point = CGPoint(x:Double(col)/10,y:Double(row)/10)
            let planted = d.dab(point)
            let original = d.b
            d.advance(400)
            let live = d.b.indices.filter { d.b[$0] > 0.17 }
            expect(planted && live.count >= 20 && live.contains { original[$0] == 0 },
                   "\(preset.rawValue) grows beyond a single dab at \(point) after 400 steps")
            if col == 5 && row == 5 {
                expect(live.count > 70, preset.rawValue + " grows from one central seed")
            }
            let regressions: Set<Int> = [56,65,69,82,83] // column then row in tenths
            if preset == .spots && regressions.contains(10*col+row) {
                d.advance(3600)
                expect(d.b.filter { $0 > 0.17 }.count > live.count,
                       "Spots at \(point) continue spreading through step 4000")
            }
            trials += 1
        }
    }
    expect(trials == 81, preset.rawValue + " exercises the full disk including its boundary")
}

var saved = first
saved.stain = .iris
saved.rates = Strain.maze.pair
saved.advance(45)
var store = Archive()
expect((try? store.save(saved)) == nil, "No write before first read")
expect((try? store.open(nil)) == Culture(), "Missing record means an empty first run")
let data = try store.save(saved)
var restored = Archive()
let decoded = try restored.open(data)
expect(decoded == saved, "Read back both fields, rates and stain exactly")
expect(data.count < 120000, "Compact snapshot")
var legacy = Record(saved)
legacy.version = nil
legacy.stain = nil
let old = try PropertyListEncoder().encode(legacy)
var migrated = saved
migrated.stain = .carmine
expect((try? restored.open(old)) == migrated, "Preserve growth in older records with no stain")
legacy.version = 999
expect((try? legacy.read()) == nil, "Do not overwrite newer formats")
legacy.version = 1
legacy.rates.f = Int.max
expect((try? legacy.read()) == nil, "Reject corrupt rates")
legacy.rates = saved.rates
legacy.b = Data()
expect((try? legacy.read()) == nil, "Reject truncated fields")
var broken = saved
broken.a[1] = .nan
expect((try? Record(broken).read()) == nil, "Nonfinite fields cannot reach rendering")
expect((try? restored.open(Data([0,1]))) == nil, "Reject unreadable data")
expect((try? restored.save(saved)) == nil, "Failed read locks out saving even after earlier success")

// A closed dish has no date-based catch-up. Reopen the same snapshot across calendar changes.
let calendar = Calendar(identifier:.gregorian)
let today = calendar.startOfDay(for:Date())
let yearEnd = calendar.date(from:DateComponents(year:2025,month:12,day:31))
let leapDay = calendar.date(from:DateComponents(year:2024,month:2,day:29))
var clock = GrowthClock()
expect(clock.steps(at:0) == 0, "No simulation before opening")
clock.resume()
expect(clock.steps(at:0) == 16, "One batch on open")
expect(clock.steps(at:0.033) == 0 && clock.steps(at:0.066) == 0, "Fast droplet frames do not speed growth")
expect(clock.steps(at:0.10) == 16, "Next growth frame")
expect(clock.steps(at:.infinity) == 0, "Ignore invalid timestamps")
for start in [today,yearEnd,leapDay].compactMap({$0}) {
    for offset in [-1,0,1] {
        guard let day = calendar.date(byAdding:.day,value:offset,to:start) else { continue }
        let midnight = day.timeIntervalSinceReferenceDate
        clock.resume()
        _ = clock.steps(at:midnight-1)
        clock.pause()
        expect(clock.steps(at:midnight) == 0, "No growth while closed at " + day.description)
        clock.resume()
        expect(clock.steps(at:midnight+86400) == 16, "No catch-up after " + day.description)
    }
}

let drop = Drop(point:mid,start:0)
expect(drop.offset(0,diameter:320,small:false).height == -36, "Popup drop starts 36 points above impact")
expect(drop.offset(0.3,diameter:320,small:false) == .zero, "Landing at three tenths")
expect(drop.offset(0,diameter:40,small:true).height == -10, "Tile flight spans one quarter of agar")
expect(Photo.field(first)?.width == 224, "Image uses subcell sampling")
expect(WidgetsApp().permissions == ["files.save"], "Request only the file saving permission")
let preview = Bench(example:.spots)
var requestCount = 0
try await preview.savePicture { name, png in
    requestCount += 1
    expect(name == "Petri Bloom.png", "Save panel gets the PNG filename")
    expect(png.starts(with:[137,80,78,71,13,10,26,10]), "Save handler receives the PNG signature")
    let photo = NSBitmapImageRep(data:png)
    expect(photo?.pixelsWide == 1200 && photo?.pixelsHigh == 1200, "Export a readable 1200 px square PNG")
}
expect(requestCount == 1, "Request exactly one save per export")

// Same seed positions, same stain, same duration. Compare the simulated fields directly.
struct ShapeStats {
    var area = 0, horizontal = 0, vertical = 0, forks = 0, tips = 0
    init(_ dish: Culture) {
        let n = Culture.n
        let filled = dish.b.map { $0 > 0.17 }
        // Count distinct arms crossing a ring six cells from a growth cell.
        let ring = (0..<32).map { j in
            let angle = Double(j)*Double.pi/16
            return Int((cos(angle)*6).rounded()) + n*Int((sin(angle)*6).rounded())
        }
        for i in filled.indices {
            if filled[i] { area += 1 }
            let x = i % n - n/2, y = i / n - n/2
            guard x*x+y*y < 48*48 else { continue }
            if filled[i] != filled[i+1] { horizontal += 1 }
            if filled[i] != filled[i+n] { vertical += 1 }
            if !filled[i] { continue }
            var arms = 0
            for j in ring.indices where filled[i+ring[j]] && !filled[i+ring[(j+1)%ring.count]] {
                arms += 1
            }
            if arms == 1 { tips += 1 }
            if arms >= 3 { forks += 1 }
        }
    }
}

for steps in [2400,6000] {
    let stripes = ShapeStats(Culture.example(.stripes,steps:steps))
    let maze = ShapeStats(Culture.example(.maze,steps:steps))
    var reef = Culture()
    reef.rates = Strain.coral.pair
    for (x,y) in [(0.32,0.59),(0.64,0.63),(0.53,0.32)] { reef.dab(CGPoint(x:x,y:y)) }
    reef.advance(steps)
    let coral = ShapeStats(reef)
    expect(stripes.horizontal > 1000 && stripes.horizontal > 8*stripes.vertical, "Long vertical bands persist")
    expect(maze.horizontal > 400 && maze.vertical > 400 && max(maze.horizontal,maze.vertical) < 2*min(maze.horizontal,maze.vertical), "Maze turns in both directions")
    expect(coral.area > 1000 && coral.area < min(stripes.area,maze.area)*9/10, "Coral grows while retaining more open agar")
    expect(coral.forks > 60 && coral.tips > 200 && coral.tips > maze.tips, "Coral has forks and more exposed tips than Maze")
}
var directional = Culture()
directional.rates = Strain.stripes.pair
directional.b[center] = 0.5
directional.advance(1)
expect(abs(directional.b[center+1]-0.019) < 1e-6, "0.038 times half a unit spreads horizontally")
expect(abs(directional.b[center+112]-0.075) < 1e-6, "0.15 times half a unit spreads vertically")

// Test actual connectivity independently of the branch and tip counts.
let reef = Culture.example(.coral,steps:3700)
let liveCells = Set(reef.b.indices.filter { reef.b[$0] > 0.17 })
var left = liveCells
var largest = 0
while let root = left.popFirst() {
    var stack = [root]
    var count = 0
    while let i = stack.popLast() {
        count += 1
        for j in [i-Culture.n,i+Culture.n,i-1,i+1] where left.contains(j) {
            if abs(i-j) == 1 && i/Culture.n != j/Culture.n { continue }
            left.remove(j)
            stack.append(j)
        }
    }
    largest = max(largest,count)
}
let growth = ShapeStats(reef)
expect(largest > 1500 && largest*10 >= liveCells.count*9, "One connected coral colony dominates the chooser image")
expect(growth.forks > 100 && growth.tips > 250, "A single coral seed forks and produces exposed tips")
expect(liveCells.contains { i in
    let x = i%Culture.n-56, y = i/Culture.n-56
    return x*x+y*y > 40*40
}, "The coral branches reach outward more than forty cells from the seed")
