import Combine
import Foundation
import DockMagicKit

final class Drawer: ObservableObject {
    static let shared = Drawer()
    @Published private(set) var book = Ledger()
    @Published var today = Day()
    @Published var opened = false
    @Published var readError = false
    @Published var saveError = ""
    @Published var alertError = ""
    @Published var message = ""
    @Published var filing = false
    @Published var checking = Set<UUID>()
    @Published var lastFiled: UUID?
    @Published var deleting: UUID?
    private var archive = Archive()
    private var reading = false
    private var saving = false
    private var pending:String?
    private var refreshing = false
    private var planning = false
    private var replan = false
    private var bag = Set<AnyCancellable>()
    private let key = "deeds"

    init(preview:Ledger? = nil, date:Day = Day()) {
        today = date
        if let preview {
            book = preview
            opened = true
            return
        }
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main)
                .sink { [weak self] _ in Task { @MainActor [weak self] in self?.rollDay(force:true) } }.store(in:&bag)
        }
        DM.refreshes.filter { $0 == "domain-leases" }.receive(on:RunLoop.main)
            .sink { [weak self] _ in Task { @MainActor [weak self] in await self?.refresh() } }.store(in:&bag)
        Task { await open() }
    }

    @MainActor func rollDay(force:Bool = false) {
        let day = Day()
        guard day != today || force else { return }
        today = day
        plan()
    }
    @MainActor func open() async {
        guard !reading, !opened else { return }
        reading = true
        readError = false
        defer { reading = false }
        do {
            book = try archive.read(try await DM.storageGet(key))
            opened = true
            rollDay(force:true)
        } catch { readError = true }
    }
    @MainActor @discardableResult private func replace(_ next:Ledger) -> Bool {
        guard opened, archive.ready else { return false }
        do {
            pending = try archive.write(next)
            book = next
            saveError = ""
            if !saving { Task { await flush() } }
            return true
        } catch {
            saveError = "Drawer full or invalid. Shorten your entry or remove an old deed."
            return false
        }
    }
    @MainActor func flush() async {
        guard !saving else { return }
        saving = true
        defer { saving = false }
        while let value = pending {
            pending = nil
            do {
                try await DM.storageSet(key,value)
                saveError = ""
            } catch {
                if pending == nil { pending = value }
                saveError = "Changes are in memory only. Retry saving."
                return
            }
        }
    }
    @MainActor func edit(_ draft:Draft?) {
        guard !filing else { return }
        message = ""
        var next = book
        next.draft = draft
        replace(next)
    }
    @MainActor func erase(_ id:UUID) {
        var next = book
        next.leases.removeAll { $0.id == id }
        if next.draft?.editing == id { next.draft = nil }
        if replace(next) { plan() }
    }
    @MainActor func file() async {
        guard let draft = book.draft, !filing else { return }
        rollDay()
        if let error = draft.error(book.leases,today:today) { message = error; return }
        guard let name = draft.name else { return }
        filing = true
        message = ""
        defer { filing = false }
        let old = book.leases.first { $0.id == draft.editing }
        let record:Record
        if draft.byHand, let expiry = draft.expires {
            record = Record(expires:expiry,created:draft.created,registrar:draft.registrar.trimmed,
                            status:draft.status.trimmed,servers:draft.servers.trimmed)
        } else if let old, old.name == name, !old.manual {
            record = old.record
        } else {
            let result = await fetch(name)
            guard let found = result.0 else { message = result.1 + " Retry or enter by hand."; return }
            record = found
        }
        var next = book
        let sameTerm = old?.name == name && old?.record.expires == record.expires
        let lease = Lease(id:old?.id ?? UUID(),name:name,client:draft.client.trimmed,cents:Money.parse(draft.cost),
                          record:record,issue:record == old?.record && !draft.byHand ? old?.issue : nil,
                          remindersFrom:sameTerm ? old?.remindersFrom : Day())
        next.leases.removeAll { $0.id == lease.id }
        next.leases.append(lease)
        next.draft = nil
        if replace(next) {
            lastFiled = lease.id
            plan()
        }
    }
    @MainActor private func fetch(_ name:String) async -> (Record?,String) {
        guard let url = Domain.address(name) else { return (nil,"Check the domain.") }
        do {
            let result = try await DM.http(url)
            if result.status == 404 { return (nil,"No public record found.") }
            guard result.status == 200, !result.truncated,
                  let record = Record.parse(Data(result.text.utf8),domain:name,now:Date()) else {
                return (nil,"Registry data unavailable.")
            }
            return (record,"")
        } catch DMError.offline { return (nil,"Offline.") }
        catch DMError.permissionDenied { return (nil,"Registry access is off.") }
        catch { return (nil,"Lookup failed.") }
    }
    @MainActor func refresh(forced:Bool = false) async {
        rollDay()
        guard opened, !refreshing else { return }
        refreshing = true
        defer { refreshing = false }
        plan()
        var retry = false
        let targets = book.sorted.filter {
            guard let checked = $0.record.checked else { return false }
            return forced || $0.issue != nil || Date().timeIntervalSince(checked) >= 3600
        }
        checking = Set(targets.map(\.id))
        for item in targets {
            defer { checking.remove(item.id) }
            guard book.leases.contains(where: { $0.id == item.id && $0.name == item.name && !$0.manual }) else { continue }
            let (new,error) = await fetch(item.name)
            var next = book
            guard let index = next.leases.firstIndex(where:{ $0.id == item.id && $0.name == item.name && !$0.manual }) else { continue }
            if let new {
                if new.expires != next.leases[index].record.expires {
                    next.leases[index].remindersFrom = Day()
                }
                next.leases[index].record = new
                next.leases[index].issue = nil
            } else {
                next.leases[index].issue = error
                if error != "No public record found." && !error.contains("access") { retry = true }
            }
            replace(next)
        }
        plan()
        if retry { DM.retryRefresh("domain-leases") }
    }
    @MainActor func toggleAlerts() {
        var next = book
        next.muted = !(next.muted ?? false)
        if next.muted == false {
            for i in next.leases.indices { next.leases[i].remindersFrom = Day() }
        }
        if replace(next) { plan() }
    }
    @MainActor func plan() {
        guard opened, archive.ready else { return }
        replan = true
        guard !planning else { return }
        planning = true
        Task {
            while replan {
                replan = false
                await syncReminders()
            }
            planning = false
        }
    }
    @MainActor private func syncReminders() async {
        let now = Date()
        let plan = ReminderPlan(book,now:now)
        var saved = plan.saved
        var problem = ""
        for id in plan.cancel {
            do {
                try await DM.cancelNotification(id:id)
                saved[id] = nil
            } catch { problem = "Could not cancel some alerts." }
        }
        for target in plan.pending where saved[target.key] == nil {
            if replan { break }
            let body = "Expiry date is \(target.lease.record.expires.label). Check renewal with the registrar."
            do {
                let current = Date()
                if target.date <= current {
                    try await DM.notify(title:target.title(on:Day(current)),body:body,sound:true)
                } else {
                    try await DM.scheduleNotification(id:target.key,title:target.title(on:Day(target.date)),body:body,at:target.date)
                }
                saved[target.key] = target.date
            } catch DMError.permissionDenied { problem = "Reminders off. Allow notifications."; break }
            catch { problem = "Some alerts are pending. Retry."; break }
        }
        if saved != book.scheduled {
            var next = book
            next.scheduled = saved
            replace(next)
        }
        alertError = problem
    }
}

extension Ledger {
    static let sampleDay = Day(2026,12,24)
    static func sample(_ example:String?) -> Ledger {
        let day = sampleDay
        var result = Ledger()
        let samples = [("copperlane.net","Copper Lane Studio",8,1899),
                       ("fieldwork.co","Fieldwork Press",37,3200),
                       ("juniperhill.com","Juniper Hill",124,1450)]
        for (i,row) in samples.enumerated() {
            let record = Record(expires:day.plus(row.2),created:Day(2019,4,12),registrar:"Example Registry",
                                status:"client transfer prohibited",servers:"ns1.example.net, ns2.example.net",
                                checked:i == 1 ? nil : day.date)
            result.leases.append(Lease(name:row.0,client:row.1,cents:row.3,record:record))
        }
        if example == "Offline" {
            result.leases[0].issue = "Offline."
            result.leases[0].record.checked = day.plus(-2).date
        } else if example == "Manual entry" || example == "Calendar" {
            result.draft = Draft(result.leases[1])
        } else if example == "Long names" {
            result.leases[0].name = "copperlane-artisan-printworks.net"
            result.leases[1].name = "copperlane-artisan-printworks.org"
            result.leases[0].client = "Copper Lane Studio and the Collective of Independent Printmakers"
            result.leases[0].cents = 7
            result.leases[0].record.expires = day.plus(150)
            result.leases[1].record.expires = day.plus(180)
            result.leases[2].record.expires = day.plus(290)
            result.leases.append(Lease(name:"northlight.org",client:"",cents:nil,record:Record(expires:day.plus(302))))
        } else if example == "Past expiry" {
            result.leases = Array(result.leases.prefix(1))
            result.leases[0].record.expires = day.plus(-1)
        }
        return result
    }
}
