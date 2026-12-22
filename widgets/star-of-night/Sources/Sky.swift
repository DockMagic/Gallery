import Foundation
import DockMagicKit
import SwiftUI

// Schematic charts, north up and east left. Consecutive indices form strokes.
struct Plate {
    let title: String
    let points: [CGPoint]
    let strokes: [[Int]]
    init(_ title: String, _ nodes: [(Int,Int)], _ strokes: [[Int]]) {
        self.title = title
        points = nodes.map { CGPoint(x:$0.0,y:$0.1) }
        self.strokes = strokes
    }
    static let orion = Plate("Orion",[(20,4),(46,0),(65,7),(51,34),(43,38),(34,41),(26,69),(62,67)],[[0,1,2,3,4,5,0],[5,6,7,3]])
    static let leo = Plate("Leo",[(64,59),(68,41),(57,29),(55,12),(72,4),(83,12),(14,33),(0,55),(20,54)],[[5,4,3,2,1,0,8,7,6,2],[6,8]])
    static let pegasus = Plate("Pegasus",[(53,54),(57,8),(7,4),(3,49),(85,62),(96,47),(115,38),(82,0),(108,9)],[[0,1,2,3,0,4,5,6],[1,7,8]])
}

struct Beacon {
    let name: String
    let ra, dec: Double
    let years: Int
    let fact: String
    let chart: Plate
    let focus: Int
    init(_ name:String,_ ra:Double,_ dec:Double,_ years:Int,_ fact:String,_ chart:Plate,_ focus:Int = 0) {
        self.name = name
        self.ra = ra
        self.dec = dec
        self.years = years
        self.fact = fact
        self.chart = chart
        self.focus = focus
    }
    static let all: [Beacon] = [
        Beacon("Alpheratz",0.14,29,97,"It belongs to Andromeda but marks a corner of the Great Square of Pegasus.",Plate("Andromeda",[(110,51),(76,44),(54,40),(0,5),(51,21),(61,8)],[[0,1,2,3],[2,4,5]])),
        Beacon("Diphda",0.73,-18,96,"This orange giant marks the sea monster’s tail.",Plate("Cetus",[(110,64),(82,70),(65,48),(94,41),(57,35),(29,18),(20,0),(0,9),(9,25)],[[0,1,2,3,0],[2,4,5,6,7,8,5]])),
        Beacon("Hamal",2.12,23,66,"This orange giant has a planet heavier than Jupiter.",Plate("Aries",[(50,10),(82,26),(90,42),(0,0)],[[3,0,1,2]])),
        Beacon("Aldebaran",4.6,16,65,"The bull’s orange eye lies in front of the Hyades star cluster.",Plate("Taurus",[(53,40),(66,47),(76,54),(78,37),(73,26),(0,0),(4,26)],[[5,4,3,2,1,0,6]])),
        Beacon("Rigel",5.24,-8,860,"The blue supergiant at Orion’s foot lights up the Witch Head Nebula.",.orion,7),
        Beacon("Bellatrix",5.42,6,250,"Its name means female warrior in Latin.",.orion,2),
        Beacon("Saiph",5.8,-10,650,"Much of this hot supergiant’s light is ultraviolet.",.orion,6),
        Beacon("Sirius",6.75,-17,9,"The brightest star in the night sky has a faint white dwarf companion.",Plate("Canis Major",[(49,19),(31,0),(12,10),(73,29),(33,49),(19,64),(0,54),(41,75)],[[0,1,2,0,3],[0,4,5,6],[5,7]])),
        Beacon("Pollux",7.76,28,34,"The brighter of the twins has a giant planet called Thestias.",Plate("Gemini",[(0,17),(18,0),(20,32),(55,48),(87,72),(36,17),(70,26),(97,56),(67,65)],[[0,2,3,4],[3,8],[2,5,1],[5,6,7]])),
        Beacon("Alphard",9.46,-9,180,"Its Arabic name means the solitary one, a clue to the sparse sky around it.",Plate("Hydra",[(86,33),(99,17),(120,15),(130,5),(118,0),(107,4),(75,28),(66,50),(43,51),(25,65),(0,59)],[[2,3,4,5,2,1,0,6,7,8,9,10]])),
        Beacon("Regulus",10.14,12,79,"It spins so fast that its equator bulges outward.",.leo),
        Beacon("Denebola",11.82,15,36,"The tip of the lion’s tail is surrounded by a dusty debris disk.",.leo,7),
        Beacon("Spica",13.42,-11,250,"Two hot stars orbit each other here in just four days.",Plate("Virgo",[(37,48),(65,26),(88,16),(106,0),(49,7),(33,0),(13,19),(0,40),(12,59)],[[3,2,1,0,8],[1,4,5],[4,6,7]])),
        Beacon("Arcturus",14.26,19,37,"Follow the arc of the Big Dipper’s handle to this orange giant.",Plate("Boötes",[(44,63),(13,40),(7,14),(34,0),(58,20),(58,44),(78,76)],[[0,1,2,3,4,5,0,6]])),
        Beacon("Antares",16.49,-26,550,"Its reddish glow rivals Mars, inspiring its ancient Greek name.",Plate("Scorpius",[(63,24),(82,15),(92,0),(98,24),(52,38),(49,62),(25,72),(4,64),(0,48),(12,44)],[[2,1,3],[1,0,4,5,6,7,8,9]])),
        Beacon("Rasalhague",17.58,13,47,"Its name places it at the head of the serpent bearer.",Plate("Ophiuchus",[(35,0),(12,21),(0,45),(41,78),(74,62),(83,33)],[[0,1,2,3,4,5,0]])),
        Beacon("Altair",19.85,9,17,"This fast spinner completes a rotation in about nine hours.",Plate("Aquila",[(46,22),(55,11),(34,35),(78,31),(99,0),(86,66),(8,48)],[[1,0,2,3,4],[3,5],[3,6,2]])),
        Beacon("Enif",21.74,10,670,"This orange supergiant marks the winged horse’s muzzle.",.pegasus,6),
        Beacon("Fomalhaut",22.96,-30,25,"A vast ring of icy debris encircles this young star.",Plate("Piscis Austrinus",[(0,0),(34,12),(80,0),(105,8),(89,27),(55,33),(22,22)],[[0,1,2,3,4,5,6,0]])),
        Beacon("Markab",23.08,15,140,"It marks the southwestern corner of the Great Square of Pegasus.",.pegasus)
    ]
}

struct Night {
    let star: Beacon
    let year: Int
    let hour: Double
    init(_ date: Date, zone: TimeZone = .current, sample: Int? = nil) {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        let evening = cal.component(.hour,from:date) < 12 ? cal.date(byAdding:.day,value:-1,to:date)! : date
        year = cal.component(.year,from:evening)
        let day = cal.ordinality(of:.day,in:.year,for:evening)!
        let serial = cal.ordinality(of:.day,in:.era,for:evening)!
        // Approximate local sidereal time at 10 pm, anchored at the March equinox.
        let meridian = (10 + Double(day-80)*24/365.2422 + 24).truncatingRemainder(dividingBy:24)
        func offset(_ s:Beacon) -> Double {
            (s.ra-meridian+36).truncatingRemainder(dividingBy:24)-12
        }
        let list = Beacon.all
        let start = list.firstIndex { $0.ra >= meridian } ?? 0
        let index = (start + list.count - 2 + serial%4)%list.count
        let pick = list[sample ?? index]
        star = pick
        hour = 22 + offset(pick)
    }
    func guide(south:Bool) -> String {
        let rad = Double.pi/180
        let lat = (south ? -40.0 : 40.0)*rad
        let dec = star.dec*rad
        let delay = max(20, hour.rounded()) - hour
        let ha = delay*15*rad
        let angle = asin(sin(lat)*sin(dec)+cos(lat)*cos(dec)*cos(ha))/rad
        let bearing = atan2(-sin(ha),tan(dec)*cos(lat)-sin(lat)*cos(ha))/rad
        let directions = ["north","northeast","east","southeast","south","southwest","west","northwest"]
        let direction = directions[(Int((bearing/45).rounded())+8)%8]
        let time = (Int(max(20,hour.rounded())) + 24)%24
        let clock = time == 0 ? "midnight" : "\(time > 12 ? time-12 : time) \(time >= 12 ? "pm" : "am")"
        return "At 40°\(south ? "S" : "N"), face \(direction) around \(clock) local solar time. Look about \(Int(angle.rounded()))° above the horizon."
    }
    static let events = [
        (1163,"Work began on the great cathedral in Paris."),
        (1350,"The Black Death was sweeping through Europe."),
        (1377,"Korean printers used metal type to print the Jikji."),
        (1476,"William Caxton set up a printing press in Westminster."),
        (1776,"Thirteen colonies declared independence in North America."),
        (1846,"Astronomers identified Neptune through a telescope."),
        (1886,"The Statue of Liberty was dedicated in New York."),
        (1930,"Clyde Tombaugh discovered Pluto."),
        (1947,"A pilot broke the sound barrier in level flight."),
        (1961,"A human orbited Earth for the first time."),
        (1979,"Two spacecraft flew past Jupiter."),
        (1989,"The Berlin Wall opened."),
        (1992,"Astronomers confirmed planets orbiting a pulsar."),
        (2001,"The first space tourist visited the space station."),
        (2009,"Astronomers found water in debris from a lunar impact."),
        (2017,"Observers recorded two neutron stars merging."),
        (2019,"Astronomers unveiled the first image of a black hole."),
        (2023,"Samples from asteroid Bennu arrived on Earth.")
    ]
    var history:String {
        let then = year-star.years
        let event = Self.events.min { abs($0.0-then) < abs($1.0-then) }!
        if event.0 == then { return "Around \(then) · \(event.1)" }
        return "Around \(then) · \(event.1) (\(event.0))"
    }
}

@MainActor final class Journal: ObservableObject {
    static let shared = Journal()
    @Published var seen = Set<String>()
    @Published var south = false
    @Published var ready = false
    @Published var failed = false
    let key:String
    var read: (String) async throws -> String? = { try await DM.storageGet($0) }
    var write: (String,String) async throws -> Void = { try await DM.storageSet($0,$1) }
    var pending: Task<Void,Never>?
    init(_ key:String = "tonights-star.v1") { self.key = key }
    func load() async {
        guard !ready else { return }
        do {
            let parts = (try await read(key) ?? "").components(separatedBy:"|")
            seen = Set(parts).intersection(Beacon.all.map(\.name))
            south = parts.first == "south"
            ready = true
            failed = false
        } catch { failed = true }
    }
    func save() {
        let value = ([south ? "south":"north"] + seen.sorted()).joined(separator:"|")
        let previous = pending
        pending = Task {
            await previous?.value
            do {
                try await write(key,value)
                failed = false
            } catch { failed = true }
        }
    }
    func toggle(_ star:Beacon) {
        if !seen.insert(star.name).inserted { seen.remove(star.name) }
        save()
    }
    func select(_ value:Bool) {
        south = value
        save()
    }
}
