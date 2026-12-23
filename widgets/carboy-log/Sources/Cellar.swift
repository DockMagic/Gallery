import Foundation
import Combine
import DockMagicKit

enum Day {
 static var cal: Calendar { Calendar(identifier: .gregorian) }
 static var epoch:Date {cal.date(from:DateComponents(year:1970,month:1,day:1,hour:12)) ?? Date(timeIntervalSince1970:43200)}
 static func index(_ date: Date) -> Int {
  cal.dateComponents([.day], from: cal.startOfDay(for: epoch), to: cal.startOfDay(for: date)).day ?? 0
 }
 static var today: Int { index(Date()) }
 static func date(_ day:Int) -> Date { cal.date(byAdding:.day,value:day,to:epoch) ?? Date() }
 static func label(_ day:Int,_ format:String = "MMM d, yyyy")->String {
  let f = DateFormatter()
  f.locale = Locale(identifier:"en_US_POSIX")
  f.dateFormat = format
  return f.string(from:date(day))
 }
}
func decimal(_ raw:String)->Double? {
 let s = raw.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
 guard s.count <= 20, s.allSatisfy({"0123456789.-+".contains($0)}), let d = Double(s), d.isFinite else {return nil}
 return d
}
func percent(_ v:Double)->String { String(format:"%.1f%%",v) }
struct Reading: Codable, Identifiable {
 var id = UUID()
 var day:Int
 var gravity:Int
 var temp:Double
 var note:String?
 var sg:String { String(format:"%.3f",Double(gravity)/1000) }
 var valid:Bool { (-25567...100000).contains(day) && (900...1300).contains(gravity) && (-40...120).contains(temp) }
}
struct Batch:Codable,Identifiable {
 var id = UUID()
 var name:String
 var original:Reading
 var readings:[Reading]
 var finished:Int?
 var all:[Reading] { [original]+readings.sorted{$0.day < $1.day} }
 var last:Reading { all.last ?? original }
 var valid:Bool {
  original.valid && original.gravity>1000 && readings.allSatisfy{$0.valid && $0.day>=original.day} && Set(all.map(\.id)).count == all.count && (finished.map{ $0 >= last.day && $0 <= 100000 } ?? true)
 }
 var drop:Int { original.gravity-last.gravity }
 var abv:String { drop < 0 ? "—" : percent(Double(drop)*0.13125) }
 var attenuation:String { drop < 0 ? "—" : percent(100*Double(drop)/Double(original.gravity-1000)) }
 func age(_ today:Int)->String { "Day \(max(0,(finished ?? today)-original.day)+1)" }
 var stable:Bool {
  let end = last
  var lo=end.gravity, hi=lo
  for r in all.reversed() {
   lo=min(lo,r.gravity); hi=max(hi,r.gravity)
   if hi-lo>1 {return false}
   if end.day-r.day>=2 {return true}
  }
  return false
 }
 var activity:Double {
  if stable {return 0}
  let a=all
  guard let x=a.dropLast().last,let y=a.last else{return 0.4}
  return min(1, Double(abs(x.gravity-y.gravity))/Double(max(1,y.day-x.day))/6)
 }
 var period:Double {12-8.4*activity}
}
struct Draft:Codable {
 var batch:UUID?
 var reading:UUID?
 var name=""
 var day=Day.today
 var gravity=""
 var temp=""
 var note=""
 var initial:Bool=false
 init(_ b:Batch?=nil,_ r:Reading?=nil) {
  batch=b?.id; reading=r?.id; name=b?.name ?? ""
  initial=b==nil || r?.id==b?.original.id
  if let r {day=r.day;gravity=r.sg;temp=String(r.temp);note=r.note ?? ""}
 }
 var points:Int? {
  guard let d=decimal(gravity),(0.9...1.3).contains(d),abs(d*1000-(d*1000).rounded())<0.000001 else{return nil}
  return Int((d*1000).rounded())
 }
 func issue(_ b:Batch?)->String? {
  if initial && name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {return "Give this batch a name."}
  guard let p=points, !initial || p>1000 else{return initial ? "Original gravity must be 1.001–1.300." : "Use 0.900–1.300 with up to three decimal places."}
  guard let t=decimal(temp),(-40...120).contains(t) else{return "Enter a temperature from −40 to 120 °C."}
  if day>Day.today || day < -25567 {return "Choose a date from 1900 through today."}
  if let b {
   if initial && b.readings.contains(where: { $0.gravity > p }) {
    return "Original gravity cannot be below an existing reading."
   }
   if !initial && p > b.original.gravity {
    return "Reading cannot exceed original gravity (\(b.original.sg))."
   }
   if initial && day > (b.readings.map(\.day).min() ?? Day.today) {return "Start on or before the first reading."}
   if !initial && day<b.original.day {return "Choose a date on or after the start."}
   if day > (b.finished ?? Day.today) {return "Choose a date before or on the finish date."}
  }
  return nil
 }
}
struct Book:Codable {
 var batches:[Batch]=[]
 var draft:Draft?
 var active:Batch? {batches.first{$0.finished==nil}}
 mutating func commit()->UUID? {
  guard let d=draft,d.issue(batches.first{$0.id==d.batch})==nil,let g=d.points,let t=decimal(d.temp) else{return nil}
  let r=Reading(id:d.reading ?? UUID(),day:d.day,gravity:g,temp:t,note:d.note)
  if let id=d.batch {
   guard let i=batches.firstIndex(where:{$0.id==id}) else{return nil}
   if d.initial { batches[i].original=r;batches[i].name=d.name }
   else if let j=batches[i].readings.firstIndex(where:{$0.id==r.id}) {batches[i].readings[j]=r}
   else {batches[i].readings.append(r)}
  } else {batches.insert(Batch(name:d.name,original:r,readings:[]),at:0)}
  draft=nil
  return d.batch ?? active?.id
 }
 static func decode(_ data:Data)throws->Book {
  let decoder=JSONDecoder()
  let b:Book
  if let legacy=try? decoder.decode([Batch].self,from:data) {b=Book(batches:legacy)}
  else {b=try decoder.decode(Book.self,from:data)}
  guard b.batches.allSatisfy(\.valid),Set(b.batches.map(\.id)).count==b.batches.count,(-25567...100000).contains(b.draft?.day ?? 0) else {throw CocoaError(.coderReadCorrupt)}
  return b
 }
 static var fast:Batch? {
  var b=sample.active
  b?.readings.removeLast(2)
  b?.readings.append(Reading(day:Day.today-4,gravity:1014,temp:18.5))
  return b
 }
 static let sample:Book = {
  func r(_ ago:Int,_ gravity:Int,_ note:String="")->Reading { Reading(day:Day.today-ago,gravity:gravity,temp:18.5,note:note) }
  return Book(batches:[Batch(name:"Orchard",original:r(8,1056),readings:[r(7,1052),r(5,1031),r(4,1020),r(2,1011),r(0,1010,"Crisp apple, light floral finish.")]),Batch(name:"Amber ale",original:r(40,1050),readings:[r(22,1012)],finished:Day.today-20)])
 }()
}
@MainActor final class Cellar:ObservableObject {
 static let shared=Cellar()
 @Published private(set) var today = Day.today
 private var clockChanges: AnyCancellable?

 init() {
  let center = NotificationCenter.default
  clockChanges = Publishers.Merge3(
   center.publisher(for: .NSCalendarDayChanged),
   center.publisher(for: .NSSystemTimeZoneDidChange),
   center.publisher(for: .NSSystemClockDidChange)
  )
  .receive(on: DispatchQueue.main)
  .sink { [weak self] _ in self?.refreshDay() }
 }

 func refreshDay(at date: Date = Date()) {
  let day = Day.index(date)
  if today != day { today = day }
 }
 @Published var loading=true
 @Published var failed=false
 @Published var unsaved=false
 @Published var book=Book() {didSet{if !loading {save()}}}
 private var reading=false
 private var writing=false,dirty=false
 let key="carboy-log.json"
 func load() async {
  refreshDay()
  guard !reading, loading || failed else{return}
  reading=true;defer{reading=false}
  failed=false;loading=true
  do {
   if let data=try await DM.dataGet(key) {book=try Book.decode(data)}
  } catch {failed=true}
  loading=false
 }
 func save(){
  dirty=true
  guard !writing else{return}
  writing=true
  Task {
   while dirty {
    dirty=false
    do {try await DM.dataSet(key,JSONEncoder().encode(book));unsaved=false}
    catch {unsaved=true}
   }
   writing=false
  }
 }
}

// One calendar scale for the curve, the date labels and the latest marker.
// Days arrive in the same chronological order as Batch.all.
struct GravityAxis {
 let width: CGFloat
 let positions: [CGFloat]
 let labels: [(day: Int, x: CGFloat)]

 init(days: [Int], viewport: CGFloat, labelSpacing: CGFloat) {
  let first = days.first ?? 0
  let span = CGFloat((days.last ?? first) - first)
  let left = labelSpacing / 2
  let right: CGFloat = 66 // room for a same-day offset and the value tag
  let scale = max(24, (viewport - left - right) / max(1, span))
  width = max(viewport, left + span * scale + right)
  var points: [CGFloat] = []
  var dates: [(day: Int, x: CGFloat)] = []
  var start = 0
  while start < days.count {
   let day = days[start]
   var end = start + 1
   while end < days.count && days[end] == day { end += 1 }
   let center = left + CGFloat(day - first) * scale
   dates.append((day,center))
   let gaps = CGFloat(end - start - 1)
   let separation = min(12, 16 / max(1,gaps))
   for index in start..<end {
    points.append(center + (CGFloat(index - start) - gaps / 2) * separation)
   }
   start = end
  }
  positions = points

  // Reserve both ends, then fit intermediate labels into the remaining space.
  var visible: [(day: Int, x: CGFloat)] = []
  if let last = dates.last {
   for date in dates.dropLast() {
    if last.x - date.x < labelSpacing { break }
    if let prior = visible.last, date.x - prior.x < labelSpacing { continue }
    visible.append(date)
   }
   visible.append(last)
  }
  labels = visible
 }
}
