import Foundation

struct Guest: Codable, Equatable, Sendable {
    let start: Int
    let to: Int
    let bags: Int
    init(_ start: Int, _ to: Int, _ bags: Int) {
        self.start = start
        self.to = to
        self.bags = bags
    }
}

struct Hotel: Equatable, Sendable {
    static let floors = 1...6
    static let capacity = 5
    let guests: [Guest]

    init?(_ guests: [Guest]) {
        guard (1...6).contains(guests.count), guests.allSatisfy({
            Self.floors.contains($0.start) && Self.floors.contains($0.to) &&
            $0.start != $0.to && (1...Self.capacity).contains($0.bags)
        }) else { return nil }
        self.guests = guests
    }

    static func day(_ date: Date, zone: TimeZone = .current) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let d = calendar.dateComponents([.year,.month,.day], from: date)
        return (d.year ?? 0) * 10000 + (d.month ?? 0) * 100 + (d.day ?? 0)
    }

    init(day: Int) {
        // Fixed generator and ordering so old saves still describe the same puzzle.
        var seed = UInt64(truncatingIfNeeded: day)
        func draw(_ count: Int) -> Int {
            seed &+= 0x9e3779b97f4a7c15
            var z = seed
            z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
            z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
            return Int((z ^ (z >> 31)) % UInt64(count))
        }
        var weights = [1, 1 + draw(3), 2, 2 + draw(2), 3, 3]
        guests = Self.floors.map { f in
            let choices = Self.floors.filter { abs(f - $0) >= 2 }
            return Guest(f, choices[draw(choices.count)], weights.remove(at: draw(weights.count)))
        }
    }

    var initial: Stop { Stop(floor: 1, places: guests.map(\.start), distance: 0) }

    // Collapse all free changes at a stop. Each guest is at one of six
    // physical floors, including riders. A base-six digit represents the car
    // and one more digit per guest represents that guest's floor.
    func minimum() -> Int? {
        var stride = 6, start = 0, goal = 0
        var shifts = [0], loads = [0]
        for g in guests {
            start += (g.start - 1) * stride
            goal += (g.to - 1) * stride
            shifts += shifts.map { $0 + stride }
            loads += loads.map { $0 + g.bags }
            stride *= 6
        }

        // A long trip splits into unit edges with the same riders. Conversely
        // any subset at this floor can be selected by unloading before boarding.
        // BFS first reaches a goal at the least possible travelled distance.
        var seen = [Bool](repeating: false, count: stride)
        var queue = [start], head = 0, distance = 0
        seen[start] = true
        while head < queue.count {
            let end = queue.count
            while head < end {
                let state = queue[head]
                head += 1
                let car = state % 6
                if state - car == goal { return distance }
                var digits = state / 6, available = 0
                for i in guests.indices {
                    if digits % 6 == car && guests[i].to != car + 1 { available |= 1 << i }
                    digits /= 6
                }
                var mask = available
                while true {
                    if loads[mask] <= Self.capacity {
                        let delta = shifts[mask] + 1
                        if car > 0 && !seen[state - delta] {
                            seen[state - delta] = true
                            queue.append(state - delta)
                        }
                        if car < 5 && !seen[state + delta] {
                            seen[state + delta] = true
                            queue.append(state + delta)
                        }
                    }
                    if mask == 0 { break }
                    mask = (mask - 1) & available
                }
            }
            distance += 1
        }
        return nil
    }
}

struct Stop: Codable, Equatable, Sendable {
    let floor: Int
    var places: [Int] // Zero means aboard.
    let distance: Int

    func valid(_ hotel: Hotel) -> Bool {
        Hotel.floors.contains(floor) && places.count == hotel.guests.count &&
        places.allSatisfy { (0...6).contains($0) } && load(hotel) <= Hotel.capacity &&
        distance >= floor - 1 && distance % 2 == (floor - 1) % 2
    }
    func waiting(on landing: Int, in hotel: Hotel, excluding moving: Int? = nil) -> [Int] {
        guard Hotel.floors.contains(landing), places.count == hotel.guests.count else { return [] }
        return places.indices.filter {
            places[$0] == landing && hotel.guests[$0].to != landing && $0 != moving
        }
    }
    func load(_ hotel: Hotel) -> Int {
        zip(places, hotel.guests).reduce(0) { $0 + ($1.0 == 0 ? $1.1.bags : 0) }
    }
    func done(_ hotel: Hotel) -> Bool { places == hotel.guests.map(\.to) }
    func toggle(_ i: Int, in hotel: Hotel) -> Stop? {
        guard valid(hotel), places.indices.contains(i), places[i] != hotel.guests[i].to,
              places[i] == floor || places[i] == 0 else { return nil }
        var result = self
        result.places[i] = places[i] == 0 ? floor : 0
        return result.load(hotel) <= Hotel.capacity ? result : nil
    }
    func go(_ f: Int, in hotel: Hotel) -> Stop? {
        guard valid(hotel), !done(hotel), Hotel.floors.contains(f), f != floor else { return nil }
        let (sum, overflow) = distance.addingReportingOverflow(abs(floor - f))
        return overflow ? nil : Stop(floor: f, places: places, distance: sum)
    }
}

struct Record: Codable, Equatable {
    var version: Int? = 1
    var stop: Stop
    var previous: Stop?
    var personal: Int?

    mutating func apply(_ next: Stop, hotel: Hotel) {
        previous = stop
        stop = next
        if stop.done(hotel) { personal = min(personal ?? stop.distance, stop.distance) }
    }
}

enum ArchiveError: Error { case unreadable, locked }

struct Archive {
    private(set) var readable = false
    mutating func read(_ raw: String?, hotel: Hotel) throws -> Record? {
        readable = false
        guard let raw else {
            readable = true
            return nil
        }
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        let record: Record
        if let r = try? decoder.decode(Record.self, from: data) {
            record = r
        } else if let old = try? decoder.decode(Stop.self, from: data),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String:Any],
                  object["version"] == nil {
            record = Record(stop: old)
        } else { throw ArchiveError.unreadable }
        guard (record.version ?? 1) == 1, record.stop.valid(hotel),
              record.previous?.valid(hotel) != false, (record.personal ?? 0) >= 0
        else { throw ArchiveError.unreadable }
        readable = true
        return record
    }

    func save(_ record: Record, hotel: Hotel) throws -> String {
        guard readable, record.stop.valid(hotel), record.previous?.valid(hotel) != false
        else { throw ArchiveError.locked }
        return String(decoding: try JSONEncoder().encode(record), as: UTF8.self)
    }
}
