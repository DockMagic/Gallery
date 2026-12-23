import Foundation

enum MealState:String {
    case fed = "Fed", missed = "Missed", due = "Due", later = "Later"
    var symbol:String {
        switch self {
        case .fed: return "checkmark.circle.fill"
        case .missed: return "xmark.circle.fill"
        case .due: return "circle"
        case .later: return "clock"
        }
    }
}

extension Kitchen {
    func state(_ entry:Serving, at now:Date) -> MealState {
        if entry.at != nil { return .fed }
        if entry.start > now { return .later }
        return entry.start == start(now) ? .due : .missed
    }
    func weekDays(_ now:Date) -> [Date] {
        let cal = Calendar.current
        return (-6...0).compactMap { cal.date(byAdding:.day,value:$0,to:cal.startOfDay(for:now)) }
    }
    func history(_ now:Date) -> [Serving] {
        let days = weekDays(now)
        var result = log.filter { $0.start >= (days.first ?? now) && $0.start <= now }
        guard !people.isEmpty, !pets.isEmpty, let current = start(now) else { return result }
        let since = trackedFrom ?? now
        for day in days {
            for slot in slots(day) where slot >= since || slot == current {
                for pet in pets where !result.contains(where:{ $0.start == slot && $0.pet == pet }) {
                    result.append(Serving(pet:pet,start:slot))
                }
            }
        }
        return result
    }
    mutating func beginTracking(_ now:Date) {
        trackedFrom = now
        guard let active = start(now), Calendar.current.isDate(active,inSameDayAs:now) else { return }
        trackedFrom = active
    }
    // Preserve completed slots under the old schedule before changing it.
    mutating func archive(_ now:Date) {
        let current = start(now)
        log = history(now).filter { $0.start < now && $0.start != current && $0.at == nil && $0.treats == 0 } +
            log.filter { $0.at != nil || $0.treats > 0 }
        trackedFrom = now
    }
}
