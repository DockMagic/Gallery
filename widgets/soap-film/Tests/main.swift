import Foundation

// OpenStax, University Physics III, 3.5, example 2. For red light in
// soap, a path through 122, 366 or 610 nm of film gives a bright fringe.
for nm in [122.0, 366, 610] {
    expect(Optics.intensity(nm,650) > 0.999, "Red maximum at \(nm) nm")
}
for nm in [0.0, 244, 488] {
    expect(Optics.intensity(nm,650) < 0.001, "Red cancellation at \(nm) nm")
}
expect(Optics.intensity(100,533.2) > 0.99999, "Quarter wavelength in soap gives constructive interference")
expect(Optics.spectrum.first == 0xff000000, "A film of zero thickness reflects no colour")
expect(Optics.intensity(.infinity,0) == 0, "Reject undefined wavelengths")
expect(Optics.intensity(.greatestFiniteMagnitude,1) == 0, "An overflowing phase stays safe")
var run = FilmRun(seed: 0)
run.drain(.nan,blowing:false)
run.drain(-3,blowing:true)
expect(run.age == 0 && run.wear == 0, "Bad time samples do nothing")
let first = Flow(run, Surface())
expect(first.thickness(x: 0, y: -0.85) < first.thickness(x: 0, y: 0.85), "The film starts thinner at the top")
run.drain(149,blowing:false)
expect(!run.thin && !run.popped, "No premature warning")
run.drain(27,blowing:false)
let late = Flow(run,Surface())
expect(run.thin && !run.popped, "Warning during the last thirty seconds")
expect(late.thickness(x:0,y:-0.8) < 5 && late.thickness(x:0,y:0.8) > 300, "The black patch grows downward from the top")
expect(late.image(size:0) == nil && late.image(size:Int.max) == nil, "Invalid raster dimensions refused")
expect(late.image(size:57)?.width == 57, "Odd tile sizes are drawn")
var surface = Surface(mode:.ready, book:FilmBook(film:run))
surface.step(4.1,reduced:false)
expect(surface.burst == 0 && !surface.active && surface.running, "Popping begins at the lifetime limit")
surface.step(0.35,reduced:false)
expect(surface.burst > 0.5 && surface.burst < 0.6, "The opening traverses the loop")
surface.step(0.31,reduced:false)
expect(!surface.running && surface.book.best == 180, "After the droplets settle the clock stops")
surface.book.film = FilmRun(seed:0)
surface.dip = 0
surface.step(0.4,reduced:false)
expect(surface.dip == 0.5 && surface.age == 0, "Half-dipped sheet has not started its clock")
surface.step(0.4,reduced:false)
surface.windStart = 0
surface.step(12,reduced:false)
expect(surface.age == 12 && surface.film?.wear == 30, "Holding Space speeds drainage but not the clock")
surface.step(.greatestFiniteMagnitude,reduced:true)
expect(!surface.running && surface.age == 72, "Reduced motion skips rupture and caps the final age")
expect(surface.book.best == 180, "A shorter run leaves the record intact")
let turn = Eddy(x:0,y:0,turn:2.1,start:1)
expect(turn.angle(1) == 0 && turn.angle(1.5) == 2.1 && turn.angle(6) == 0, "Stir builds and settles")
let v = Vortex(x:0,y:0,radius:1,angle:.pi/2)
var x = 0.1, y = 0.0
v.pull(&x,&y)
expect(y > 0.099 && abs(x) < 0.005, "A quarter turn really transports a sample")
expect(secondsLabel(119.99) == "1m 59s" && secondsLabel(120) == "2m 0s", "Human time at a minute boundary")
expect(secondsLabel(.nan) == "0s" && secondsLabel(-10) == "0s", "No invalid clock output")
let midnight = Date(timeIntervalSince1970:1709251200) // 1 March 2024 UTC
expect(FilmStudio.interval(midnight,since:midnight.addingTimeInterval(-0.25),reduced:false) == 0.25, "Count across midnight at leap month's end")
expect(FilmStudio.interval(midnight,since:midnight.addingTimeInterval(-300),reduced:false) == 0, "Sleep time is excluded")
expect(FilmStudio.interval(midnight,since:midnight.addingTimeInterval(1),reduced:false) == 0, "An earlier system clock cannot subtract time")
var store = Journal()
expect((try? store.save(surface.book)) == nil, "No write before first read")
expect((try? store.read(nil)) == FilmBook(), "No fabricated record or film")
let live = FilmBook(best:210.5,film:run)
let saved = try? store.save(live)
expect(saved != nil, "Save a real film and record")
var restored = Journal()
expect((try? restored.read(saved)) == live, "Read the saved data back in a fresh journal")
expect((try? restored.read("85.5"))?.best == 85.5, "Earlier seconds-only data")
expect((try? restored.read(#"{"best":42}"#))?.best == 42, "Earlier record object")
for value in ["", "nan", "-1", "1e999", "{", #"{"best":5,"version":2}"#, #"{"best":0,"version":1,"film":{"age":1,"wear":0,"seed":0}}"#] {
    expect((try? restored.read(value)) == nil, "Reject damaged or incompatible history")
    expect((try? restored.save(live)) == nil, "Failed read locks writes")
}

let mid = FilmRun(seed: 0.42, age: 84, wear: 84)
var air = Surface(mode: .ready, book: FilmBook(best: 84, film: mid))
air.windStart = 83.6
let innerWave = Flow(mid, air)
air.windStart = 83.0
let outerWave = Flow(mid, air)
expect(innerWave.front < 0.2 && outerWave.front > 0.8, "A gust moves more than half a radius in six tenths")
expect(outerWave.puff == 1, "Holding Space sustains the air flow")
air.windStop = 83
expect(Flow(mid,air).puff == 0, "The wave relaxes after release")
let intact = Flow(mid, Surface())
let finalFilm = FilmRun(seed:0, age:180, wear:180)
let dark = Flow(finalFilm, Surface())
expect(dark.thickness(x:0,y:-0.5) < 5 && intact.thickness(x:0,y:-0.5) > 50, "The dark region covers at least a quarter of the diameter")
let later = FilmRun(seed:0.42, age:92, wear:92)
let drift = Flow(later,Surface())
let delta = zip(intact.vortices, drift.vortices).map { abs($0.angle - $1.angle) }
expect((delta.max() ?? 0) > 1.57, "At least a quarter-turn in eight seconds in the preview film")
expect(Flow(mid,Surface(),reduced:true).clock == Flow(later,Surface(),reduced:true).clock, "Reduce Motion freezes the drifting eddies")
var longest = FilmBook(film:FilmRun(seed:1))
longest.advance(500,blowing:false)
expect(longest.best == 235 && longest.film?.popped == true, "Even the longest undisturbed film pops before four minutes")
let afterPop = try? store.save(longest)
expect((try? restored.read(afterPop)) == longest, "A popped film stays popped after a restart")
let empty = try? restored.save(FilmBook())
expect((try? store.read(empty)) == FilmBook(), "Clearing removes both the old film and its record")
