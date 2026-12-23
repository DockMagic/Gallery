import Foundation
import Combine
import DockMagicKit

enum Transport: String, Codable, CaseIterable {
    case tcp = "TCP", udp = "UDP", both = "TCP + UDP"
}
enum Privacy: String, Codable, CaseIterable {
    case yes = "Usually encrypted", no = "Usually cleartext", varies = "Encryption varies"
}
struct Port: Codable, Equatable, Identifiable {
    var id: Int
    var name: String
    var transport: Transport
    var privacy: Privacy
    var purpose: String
    init(_ id:Int,_ name:String,_ transport:Transport,_ privacy:Privacy,_ purpose:String) {
        self.id = id
        self.name = name
        self.transport = transport
        self.privacy = privacy
        self.purpose = purpose
    }
    var lines: [String] {
        (transport == .both ? ["tcp","udp"] : [transport.rawValue.lowercased()]).map { "\($0)/\(id)" }
    }
    static func parse(_ input:String) -> Int? {
        let s = input.clean
        guard s.utf8.allSatisfy({ (48...57).contains($0) }), let n = Int(s), n <= 65535 else { return nil }
        return n
    }
    static func band(_ n:Int) -> String {
        switch n {
        case 0...1023: return "Well-known"
        case 1024...49151: return "Registered"
        case 49152...65535: return "Dynamic"
        default: return "Invalid port"
        }
    }
    static let wall:[Port] = [
        Port(20,"FTP Data",.tcp,.no,"Transfers file data in active FTP mode."),
        Port(21,"FTP",.tcp,.no,"Controls file transfers and directory listings."),
        Port(22,"SSH",.tcp,.yes,"Secure shell for remote login and SFTP file transfers."),
        Port(23,"Telnet",.tcp,.no,"Provides a remote text terminal."),
        Port(25,"SMTP",.tcp,.varies,"Relays mail between servers. STARTTLS can secure the connection."),
        Port(53,"DNS",.both,.no,"Resolves domain names. Uses UDP for most queries and TCP for large replies or zone transfers."),
        Port(67,"DHCP Server",.udp,.no,"Receives requests for network address leases."),
        Port(68,"DHCP Client",.udp,.no,"Receives address offers and configuration from DHCP servers."),
        Port(69,"TFTP",.udp,.no,"Starts simple file transfers for boot images or device settings."),
        Port(80,"HTTP",.tcp,.no,"Serves web pages and API requests."),
        Port(110,"POP3",.tcp,.no,"Downloads mail from a mailbox. TLS upgrade is optional."),
        Port(123,"NTP",.udp,.no,"Synchronizes network clocks."),
        Port(143,"IMAP",.tcp,.no,"Synchronizes mail folders. STARTTLS can secure the session."),
        Port(161,"SNMP",.udp,.varies,"Reads device status and counters. Version 3 supports privacy."),
        Port(162,"SNMP Trap",.udp,.varies,"Receives event alerts from monitored devices."),
        Port(389,"LDAP",.both,.varies,"Queries directories over TCP with optional STARTTLS. UDP supports connectionless lookups."),
        Port(443,"HTTPS",.both,.yes,"Delivers secure web traffic over TCP or over UDP for HTTP/3."),
        Port(445,"SMB",.tcp,.varies,"Shares files and printers. Encryption depends on share settings."),
        Port(465,"SMTPS",.tcp,.yes,"Submits outgoing mail using implicit TLS."),
        Port(514,"Syslog",.udp,.no,"Collects system logs from network devices."),
        Port(587,"Submission",.tcp,.yes,"Submits outgoing SMTP mail, typically with STARTTLS."),
        Port(636,"LDAPS",.tcp,.yes,"Queries a directory over TLS."),
        Port(853,"Secure DNS",.both,.yes,"Resolves names over TLS on TCP or QUIC on UDP."),
        Port(993,"IMAPS",.tcp,.yes,"Synchronizes mail folders using implicit TLS."),
        Port(995,"POP3S",.tcp,.yes,"Downloads mail using implicit TLS."),
        Port(3389,"RDP",.both,.yes,"Connects to a remote desktop. UDP can supplement TCP."),
        Port(5432,"PostgreSQL",.tcp,.varies,"Connects SQL clients to a database. TLS depends on configuration."),
        Port(5900,"VNC",.tcp,.varies,"Shares a remote graphical desktop. Security depends on the server."),
        Port(8080,"HTTP Alt",.tcp,.no,"Serves alternate web sites, proxies or development servers."),
        Port(8443,"HTTPS Alt",.tcp,.yes,"Serves alternate TLS web sites and administration consoles.")
    ]
}
extension String {
    var clean:String { trimmingCharacters(in:.whitespacesAndNewlines) }
}
struct Draft: Codable {
    var number = "", name = "", purpose = ""
    var transport = Transport.tcp
    var privacy = Privacy.varies
    var editing:Int?
}
struct Book: Codable {
    var custom:[Port] = []
    var stars:Set<Int> = []
    var last:Int?
    var query = ""
    var draft = Draft()
    var composing = false
    var ports:[Port] { (Port.wall + custom).sorted { $0.id < $1.id } }
    var selected:Port? { ports.first { $0.id == last } }
    func match(_ raw:String) -> Port? {
        let term = raw.clean.lowercased()
        guard !term.isEmpty else { return nil }
        if let n = Port.parse(term) { return ports.first { $0.id == n } }
        guard term.contains(where: { $0.isLetter }) else { return nil }
        let list = ports
        return list.first { $0.name.lowercased() == term }
            ?? list.first { $0.name.lowercased().hasPrefix(term) }
            ?? list.first { $0.name.lowercased().contains(term) }
            ?? list.first { $0.purpose.lowercased().contains(term) }
    }
    mutating func search(_ input:String) {
        query = input
        if let p = match(input) { last = p.id }
    }
    var problem:String? {
        guard let n = Port.parse(draft.number), n > 0 else { return "Use a port from 1 to 65535. Port 0 is reserved." }
        if ports.contains(where: { $0.id == n && n != draft.editing }) { return "That pigeonhole is already occupied." }
        if draft.name.clean.isEmpty || draft.purpose.clean.isEmpty { return "Enter a service name and purpose." }
        return nil
    }
    mutating func file() {
        guard problem == nil, let n = Port.parse(draft.number) else { return }
        if let old = draft.editing {
            custom.removeAll { $0.id == old }
            if stars.remove(old) != nil { stars.insert(n) }
        }
        custom.append(Port(n,draft.name.clean,draft.transport,draft.privacy,draft.purpose.clean))
        composing = false
        draft = Draft()
        search(String(n))
    }
    func encoded() throws -> String {
        String(decoding:try JSONEncoder().encode(self),as:UTF8.self)
    }
    init() {}
    init(from decoder:Decoder) throws {
        let c = try decoder.container(keyedBy:CodingKeys.self)
        custom = try c.decodeIfPresent([Port].self,forKey:.custom) ?? []
        stars = try c.decodeIfPresent(Set<Int>.self,forKey:.stars) ?? []
        last = try c.decodeIfPresent(Int.self,forKey:.last)
        query = try c.decodeIfPresent(String.self,forKey:.query) ?? ""
        composing = try c.decodeIfPresent(Bool.self,forKey:.composing) ?? false
        draft = try c.decodeIfPresent(Draft.self,forKey:.draft) ?? Draft()
        guard Set(ports.map(\.id)).count == ports.count,
              custom.allSatisfy({ (1...65535).contains($0.id) }),
              draft.editing == nil || custom.contains(where: { $0.id == draft.editing })
        else { throw CocoaError(.fileReadCorruptFile) }
    }
    static func read(_ raw:String) throws -> Book {
        try JSONDecoder().decode(Book.self,from:Data(raw.utf8))
    }
}
final class Mailroom: ObservableObject {
    static let shared = Mailroom()
    @Published var book = Book()
    @Published var ready = false
    @Published var failed = false
    @Published var warning = ""
    private var writing = false
    private var pending:String?
    private let key = "port-pigeonholes"
    init() { load() }
    func load() {
        failed = false
        Task { @MainActor in
            do {
                if let raw = try await DM.storageGet(key) { book = try Book.read(raw) }
                ready = true
            } catch { failed = true }
        }
    }
    func update(_ value:Book) {
        guard ready else { return }
        guard let raw = try? value.encoded(), raw.utf8.count < 480000 else {
            warning = "Storage full. Shorten your entry."
            return
        }
        book = value
        warning = ""
        pending = raw
        flush()
    }
    func flush() {
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while let raw = pending {
                do {
                    try await DM.storageSet(key,raw)
                    warning = ""
                    if pending == raw { pending = nil }
                } catch { warning = "Changes not saved."; return }
            }
        }
    }
}
