import Foundation

var t = Trip(queue: [.truck,.bus,.van])
expect(t.score == 0 && t.tilt == 0 && t.loads.isEmpty, "Starts level with an empty deck")
expect(t.passes == 2 && t.queue == [.truck,.bus,.van], "One lead, two waiting and two refusals")
expect(t.prediction(0) == -12 && t.prediction(6) == 12, "4 tonnes times three lanes either way")
let initial = t
expect(!t.play(Int.min) && !t.play(Int.max) && t == initial, "Extreme lane indices cannot mutate play")
expect(t.play(0,next:.car) && !t.listed && t.degrees == -10, "Exactly minus twelve is safe")
expect(t.queue == [.bus,.van,.car], "A new arrival joins behind the two waiting")
expect(t.play(5,next:.truck) && t.tilt == -6, "Minus twelve plus three times two")
expect(t.play(3,next:.van) && t.score == 9 && t.tilt == -6, "Centre adds two tonnes without torque")
expect(t.play(nil,next:.car) && t.queue == [.truck,.van,.car], "Refusing moves the queue")
expect(t.play(nil,next:.bus) && t.passes == 0 && t.score == 9, "Second refusal has no weight")
let before = t
expect(!t.play(nil) && t == before, "Third refusal is blocked")
expect(t.play(0,next:.truck) && t.tilt == -12 && !t.ended, "Two more tonnes at minus three")
expect(t.play(2) && t.tilt == -13 && t.listed && t.degrees == -22, "One tonne beyond the limit lists left")
expect(t.score == 11 && t.loads.count == 5, "Tipping vehicle remains drawn but unscored")
let lost = t
expect(!t.play(6) && !t.play(nil) && t == lost, "Loss locks the deck")
var right = Trip(queue:[.truck,.truck,.truck])
expect(right.play(6) && right.tilt == 12 && !right.ended, "Positive boundary is inclusive")
expect(right.play(6) && right.tilt == 24 && right.degrees == 22, "Second truck lists right")
var broken = Trip(queue:[])
expect(!broken.play(0) && !broken.play(nil) && broken.prediction(3) == nil, "Empty queue safely blocks moves")
var full = Trip(queue:[.truck,.truck,.truck])
for _ in 0..<3 { _ = full.play(3,next:.truck) }
expect(full.count(3) == 3 && !full.play(3) && full.score == 12, "Only three vehicles per lane")
for _ in 0..<3 {
    for lane in [0,6,1,5,2,4] { _ = full.play(lane,next:.truck) }
}
expect(full.ended && !full.listed && full.tilt == 0 && full.score == 84, "21 trucks balanced in symmetric pairs give 84 tonnes")
expect(!full.play(2) && !full.play(nil), "Full deck ends play even with refusals left")
var log = Logbook()
expect(!log.apply(.start) && (try? log.encoded()) == nil, "No writes before reading")
do {
    try log.read(nil)
    expect(log.page?.trip == nil && log.page?.record == 0, "First run has no trip or invented record")
    let old = #"{"record":19,"trip":{"loads":[{"lane":1,"vehicle":3}],"queue":[4,3,1],"passes":1}}"#
    try log.read(old)
    expect(log.page?.trip?.tilt == -6 && log.page?.version == 1, "Earlier unversioned logbook resumes")
    expect(log.apply(.load(6)) && log.page?.trip?.score == 7 && log.page?.trip?.tilt == 6, "Restored queue and lane weights")
    var disk: [String:String] = [:]
    disk["game"] = try log.encoded()
    var copy = Logbook()
    try copy.read(disk["game"])
    expect(copy == log, "Save and read back the complete move, record, refusals and queue")
    // The save key is independent of calendar dates. Reopen the same game across month and year ends.
    let iso = ISO8601DateFormatter()
    for stamp in ["2024-02-29T23:59:59Z","2025-12-31T23:59:59Z"] {
        if let instant = iso.date(from:stamp) {
            var utc = Calendar(identifier:.gregorian)
            utc.timeZone = TimeZone(secondsFromGMT:0) ?? utc.timeZone
            let tomorrow = instant.addingTimeInterval(1)
            try copy.read(disk["game"])
            expect(utc.component(.day,from:tomorrow) == 1 && copy == log, "No midnight expiry at \(stamp)")
        } else { expect(false,"Valid date fixture") }
    }
    expect(copy.apply(.start) && copy.page?.record == 19 && copy.page?.trip?.passes == 2, "New trip keeps best and renews both refusals")
    expect(copy.apply(.clear) && copy.page == Logbook.Save(), "Clearing removes the trip and record")
    try copy.read(old.replacingOccurrences(of:"19",with:"3"))
    expect(copy.apply(.load(6)) && copy.page?.record == 7, "Personal best advances immediately")
    expect(copy.apply(.load(6)) && copy.page?.record == 7 && copy.page?.trip?.listed == true, "Failed load cannot raise best")
    for bad in ["", "null", "{}", #"{"record":85}"#, #"{"record":0,"version":2}"#,old.replacingOccurrences(of:"[4,3,1]",with:"[]"),old.replacingOccurrences(of:"[4,3,1]",with:"[4,0,1]"),old.replacingOccurrences(of:"passes\":1",with:"passes\":3"),old.replacingOccurrences(of:"lane\":1",with:"lane\":9223372036854775807"),String(repeating:"x",count:9000)] {
        do { try copy.read(bad); expect(false,"Reject malformed save") }
        catch { expect(!copy.apply(.start) && (try? copy.encoded()) == nil, "Failed read blocks future writes") }
    }
} catch { expect(false,"Valid game round trip") }
expect(tonnes(84) == "84 t" && signed(-12) == "−12", "Same whole tonnes and explicit tilt signs on both displays")

for lane in 0..<7 {
    for depth in 0..<3 {
        let spot = Press.spot(lane,depth)
        let point = CGPoint(x:300+spot.x,y:227+spot.y-12)
        expect(DeckLane.hit(point) == lane, "Deck row \(depth) maps to lane \(lane)")
    }
    expect(DeckLane.hit(CGPoint(x:300+(lane-3)*53,y:320)) == lane, "Number plate selects its own lane")
}
expect(DeckLane.hit(CGPoint(x:300,y:150)) == nil, "Clicking bridge does not load a vehicle")
var first = initial
_ = first.play(6,next:.van)
let roll = SceneData(saved:.init(record:4,trip:first),move:Movement(old:initial,lane:6))
let start = Frame(roll,elapsed:0)
let crest = Frame(roll,elapsed:0.8)
let back = Frame(roll,elapsed:1.2)
let rebound = Frame(roll,elapsed:1.6)
let end = Frame(roll,elapsed:2)
let outer = CGPoint(x:144,y:-8)
expect(start.target == outer && start.vehiclePoint(outer) == CGPoint(x:70,y:529), "Lead truck begins at the boarding gate")
expect(Frame(roll,elapsed:0.33).vehiclePoint(outer).x == 444, "Truck travels across to the rightmost lane")
expect(Frame(roll,elapsed:0.5).vehiclePoint(outer).y < 230, "Truck finishes 300 points higher by five tenths")
expect(start.queueShift == 0 && Frame(roll,elapsed:0.45).queueShift == 1, "Queue advances one position in three tenths")
expect(start.refusedX == 70 && Frame(roll,elapsed:0.3).refusedX == -50, "Refusal path is 120 points long")
expect(roll.move?.duration == 2 && Frame(roll,elapsed:0.4).degrees == 0, "Contact after four tenths leaves 1.6 seconds for rocking")
expect(abs(Frame(roll,elapsed:0.6).degrees-6.5) < 0.001, "Halfway to the first peak")
expect(crest.degrees == 13 && back.degrees == 8.5 && rebound.degrees == 10.6, "Three diminishing excursions about ten degrees")
expect(crest.needle > 12 && back.needle < 12 && rebound.needle > 12 && rebound.needle < crest.needle, "Needle visibly swings even at the last tick")
expect(end.degrees == 10 && end.needle == 12 && Frame(roll,elapsed:10).degrees == 10, "Rocking stops exactly at the saved angle")
var port = initial
_ = port.play(1,next:.truck)
let leftSwing = SceneData(saved:.init(record:4,trip:port),move:Movement(old:initial,lane:1))
let leftPeak = Frame(leftSwing,elapsed:0.8)
expect(abs(leftPeak.degrees + 8.0*10/12 + 3) < 0.001, "Port load overshoots toward the left")
expect(abs(leftPeak.needle + 11.6) < 0.001 && Frame(leftSwing,elapsed:1.2).needle > -8, "Gauge follows angle through port swing and return")
var centred = initial
_ = centred.play(3,next:.bus)
let centre = SceneData(saved:.init(record:4,trip:centred),move:Movement(old:initial,lane:3))
let low = Frame(centre,elapsed:0.6)
expect(abs(low.hullY - 235) < 0.001 && low.dip > 0.99, "Centre load dips the hull eight points")
expect(Frame(centre,elapsed:0.8).degrees == 2.5 && Frame(centre,elapsed:1.2).degrees == -1.25, "A centre load still rocks in both directions")
expect(Frame(centre,elapsed:0.8).needle == 3 && Frame(centre,elapsed:2).needle == 0, "Centre needle rocks and returns to zero")
expect(Frame(centre,elapsed:2).hullY == 227 && Frame(centre,elapsed:2).degrees == 0, "Centre load settles level at original height")
var secondTruck = Trip(queue:[.truck,.truck,.truck])
_ = secondTruck.play(6,next:.truck)
let over = SceneData(saved:.init(record:4,trip:right),move:Movement(old:secondTruck,lane:6))
expect(Frame(over,elapsed:0.8).degrees == 25 && Frame(over,elapsed:1.2).degrees == 20.5, "Listing ferry swings past 22 degrees and back")
expect(Frame(over,elapsed:1.6).degrees == 22.6 && Frame(over,elapsed:2).degrees == 22, "Smaller rebound ends at the listed angle")
expect(Frame(over,elapsed:0.8).needle > 12 && Frame(over,elapsed:2).needle == 12, "Listing needle settles at the end of the scale")
let still = Frame(SceneData(saved:.init(record:4,trip:right),move:nil),elapsed:0)
expect(still.degrees == 22 && still.needle == 12 && still.dip == 0 && still.scale == 0.78, "Reduced motion and restored trips go straight to rest")
let refusal = Movement(old:first,lane:nil)
let rejected = Frame(SceneData(saved:.init(record:4,trip:first),move:refusal),elapsed:0.43)
expect(refusal.duration == 0.45 && rejected.degrees == 10 && rejected.needle == 12 && rejected.dip == 0, "Refusing leaves the ferry still")
