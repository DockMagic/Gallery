import Foundation
import Combine
import DockMagicKit

@MainActor
final class PowerModel: ObservableObject {
    static let shared = PowerModel()
    @Published var book = Book()
    @Published var loading = true
    @Published var issue: String?
    @Published var notice: String?
    @Published var scheduling = false
    private var started = false
    private var restoring = false
    private var active = Set<Market>()
    private var saving = false
    private var pending: String?
    private let storageKey = "power-hours.v1"
    private let notificationID = "power-hours.start"

    func refresh(force: Bool = false) async {
        if !started {
            guard !restoring else { return }
            restoring = true
            if let saved = try? await DM.storageGet(storageKey) { book = Book.restore(saved) }
            restoring = false
            started = true
        }
        let market = book.market
        guard !active.contains(market) else { return }
        let now = Date()
        if !force, let last = book.fetched[market], issue == nil,
           now.timeIntervalSince(last) < 900, market.calendar.isDate(last, inSameDayAs: now) {
            loading = false
            return
        }
        active.insert(market)
        loading = true
        issue = nil
        defer {
            active.remove(market)
            if book.market == market { loading = false }
        }
        do {
            let response = try await DM.http(market.url(now))
            guard response.status == 200, !response.truncated else { throw Feed.Failure.invalid }
            let hours = market.days(now).flatMap { $0 }
            let prices = try Feed.parse(Data(response.text.utf8), hours: hours)
            guard !prices.isEmpty else {
                failed(market, "No prices published")
                return
            }
            let current = hours.last(where: { $0 <= now })!
            if prices[current] == nil && book.prices[market]?[current] != nil { throw Feed.Failure.invalid }
            book.prices[market] = prices
            book.fetched[market] = now
            save()
            if prices[current] == nil { failed(market, "Current hour missing") }
        } catch DMError.permissionDenied {
            if book.market == market { issue = "Network permission off" }
        } catch DMError.offline {
            failed(market, "Offline")
        } catch {
            failed(market, "Update failed")
        }
    }

    private func failed(_ market: Market, _ reason: String) {
        guard book.market == market else { return }
        issue = reason
        DM.retryRefresh("power-hours")
    }

    func choose(_ market: Market) {
        guard market != book.market else { return }
        book.market = market
        book.start = nil
        issue = nil
        loading = true
        save()
        Task { await refresh() }
    }

    // Coalesce edits while the previous snapshot is being written.
    func save() {
        pending = try? book.encoded()
        guard !saving else { return }
        saving = true
        Task {
            while let value = pending {
                pending = nil
                do { try await DM.storageSet(storageKey, value) }
                catch { notice = "Could not save changes" }
            }
            saving = false
        }
    }

    func remind(_ plan: AlertPlan?) async {
        guard !scheduling else { return }
        scheduling = true
        defer { scheduling = false }
        do {
            if let plan {
                guard plan.start > Date() else { notice = "Choose a later start"; return }
                let duration = "\(plan.length)-hour"
                try await DM.scheduleNotification(id: notificationID, title: "Power Hours",
                    body: "Start your \(duration) run now (\(plan.market.rawValue)).", at: plan.start)
            } else {
                try await DM.cancelNotification(id: notificationID)
            }
            book.reminder = plan
            notice = nil
            save()
        } catch {
            notice = plan == nil ? "Could not cancel reminder" : "Reminder off · Check notifications"
        }
    }
}

extension Book {
    static let sampleNow = Date(timeIntervalSince1970: 1797924600)
    static func sample(_ state: PreviewState, _ example: String?) -> Book {
        var book = Book()
        switch state {
        case .empty, .loading, .failed: return book
        default: break
        }
        let days = book.market.days(sampleNow)
        let prices = [8.1,7.5,6.7,6.1,7.4,10.2,14.3,19.5,18.1,15.3,11.2,8.4,5.2,3.1,2.6,4.5,9.1,14.5,21.3,22.1,18.3,15.7,12.5,10.3,
                      7.4,6.2,5.1,4.4,5.6,8.8,12.4,15.6,17.3,16.1,11.3,7.7,6.3,5.9,5.8,7.9,12.1,17.4,19.5,16.5,14.2,10.5,9.1,7.3]
        book.prices[.germany] = Dictionary(uniqueKeysWithValues: zip(days.flatMap { $0 },prices))
        book.fetched[.germany] = sampleNow.addingTimeInterval(-900)
        book.tariff = Tariff(extra: "4.20", tax: "19")
        if example == "Overnight · cached" {
            book.start = days[0][23]
            book.fetched[.germany] = sampleNow.addingTimeInterval(-7200)
        } else if example != nil {
            for date in days[1] { book.prices[.germany]?[date] = nil }
            book.prices[.germany]?[days[0][8]] = -15.4
            book.reminder = AlertPlan(market: .germany, start: days[0][13], length: 3)
        }
        return book
    }
}
