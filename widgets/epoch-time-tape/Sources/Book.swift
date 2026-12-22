import Foundation
import Combine
import DockMagicKit

enum Units:String,Codable,CaseIterable {
    case auto = "Auto", seconds = "Seconds", milliseconds = "Milliseconds"
}

struct Record:Codable,Equatable {
    var raw:String = ""
    var unit:Units = .auto
    var recent:[Int64] = []
    static let bounds:Int64 =  -11676096000000 // 1600
    static let last:Int64 = 253402300799999
    var millis:Int64? {
        let str = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        if unit != .milliseconds && str.contains(".") {
            let parts = str.split(separator:".",omittingEmptySubsequences:false)
            guard parts.count == 2, let whole = Int64(parts[0]),
                  (Self.bounds/1000...Self.last/1000).contains(whole),
                  (1...3).contains(parts[1].count), parts[1].allSatisfy({ $0.isNumber }),
                  let fraction = Int64((String(parts[1])+"00").prefix(3)) else { return nil }
            let result = whole*1000 + (str.hasPrefix("-") ? -fraction : fraction)
            return (Self.bounds...Self.last).contains(result) ? result : nil
        }
        guard let n = Int64(str) else { return nil }
        let ms = unit == .milliseconds || (unit == .auto && n.magnitude >= 100000000000)
        guard ms || (Self.bounds/1000...Self.last/1000).contains(n) else { return nil }
        let value = ms ? n : n*1000
        return (Self.bounds...Self.last).contains(value) ? value : nil
    }
    mutating func remember(_ value:Int64) {
        recent = [value]+recent.filter{$0 != value}.prefix(2)
    }
    static func seconds(_ value:Int64)->String {
        let fraction = value.magnitude%1000
        return (value < 0 ? "-" : "") + String(value.magnitude/1000) + (fraction == 0 ? "" : String(format:".%03d",Int(fraction)))
    }
    static func stamp(_ value:Int64,zone:TimeZone = .autoupdatingCurrent)->String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.calendar = Calendar(identifier:.gregorian)
        f.timeZone = zone
        f.dateFormat = "MMM d, yyyy  HH:mm:ss"
        let whole = Int64(floor(Double(value)/1000))
        return f.string(from:Date(timeIntervalSince1970:Double(whole))) + String(format:".%03d",Int(value-whole*1000))
    }
    static func relative(_ ms:Int64,now:Date)->String {
        let delta = Double(ms)/1000-now.timeIntervalSince1970
        let s = Int(abs(delta))
        for (length,unit) in [(31536000,"year"),(86400,"day"),(3600,"hour"),(60,"minute"),(1,"second")] where s >= length {
            let n = s/length
            let label = String(n)+" "+unit+(n == 1 ? "" : "s")
            return delta < 0 ? label+" ago" : "in "+label
        }
        return "Just now"
    }
}

final class TapeBook:ObservableObject {
    static let shared = TapeBook()
    @Published var record = Record()
    @Published var ready = false
    @Published var error = false
    @Published var copied = 0
    var bag = Set<AnyCancellable>()
    var pending:Task<Void,Never>?
    var writer:Task<Void,Never>?
    let key = "epoch-tape.v1"
    private init() {
        DM.tileActions.filter{$0.widget == "epoch-tape" && $0.action == "copy"}
            .receive(on:RunLoop.main).sink { [weak self] _ in
                let n = Int(Date().timeIntervalSince1970)
                Task { @MainActor [weak self] in
                    do { try await DM.copy(String(n)); self?.copied = n } catch { DM.log("Copy failed") }
                }
            }.store(in:&bag)
        Task { await load() }
    }
    @MainActor func load() async {
        do {
            if let json = try await DM.storageGet(key) {
                record = try JSONDecoder().decode(Record.self,from:Data(json.utf8))
            }
            ready = true
            error = false
        } catch { self.error = true }
    }
    func save() {
        guard ready, let data = try? JSONEncoder().encode(record) else { return }
        let previous = writer
        writer = Task { @MainActor in
            await previous?.value
            do {
                try await DM.storageSet(key,String(decoding:data,as:UTF8.self))
                self.error = false
            } catch { self.error = true }
        }
    }
    func edit(_ raw:String,_ unit:Units) {
        guard ready else { return }
        pending?.cancel()
        record.raw = String(raw.prefix(100))
        record.unit = unit
        save()
        guard let value = record.millis else { return }
        pending = Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(700))
            guard !Task.isCancelled else { return }
            record.remember(value)
            save()
        }
    }
    func clear() {
        pending?.cancel()
        record = Record()
        save()
    }
}
