import Foundation

enum Demo {
    static let city = Network(id: "local", city: "Portland", country: "US", name: "City cycle network")
    static let cities = ["Amsterdam","Barcelona","Bordeaux","Brussels","Chicago","Copenhagen","Dublin","London"].enumerated().map { i, city in
        Network(id: String(i), city: city, country: ["NL","ES","FR","BE","US","DK","IE","GB"][i], name: "City cycle network")
    }
    static func watch(_ example: String?) -> Watch {
        let items = [
            Station(id: "1", name: "Market Square", latitude: 45.52, longitude: -122.68,
                    bikes: example == "Low bikes" ? 2 : example == "Large station" ? 107 : 12, slots: example == "Large station" ? 35 : 8),
            Station(id: "2", name: "Waterfront Park", latitude: 45.511, longitude: -122.672, bikes: 6, slots: 11),
            Station(id: "3", name: "Union Station", latitude: 45.528, longitude: -122.677, bikes: 17, slots: 2)
        ]
        if example == "Last reading" { return Watch(network: city, saved: [Station(id:"1", name:"Railway Station & South Entrance, Market Square", latitude:45, longitude:-120, bikes:10, slots:nil)]) }
        return Watch(network: city, saved: items, checked: Date(), morningID: "1", enabled: true)
    }
    static var stops: [Station] {
        var rows = watch(nil).saved
        for i in 1...80 {
            let a = Double(i)*2.4
            let r = sqrt(Double(i))*0.003
            rows.append(Station(id: "s\(i)", name: "Park Avenue & \(i) Street", latitude: 45.52 + r*sin(a), longitude: -122.68 + r*2*cos(a), bikes: i%20, slots: 20-i%20))
        }
        return rows
    }
}
