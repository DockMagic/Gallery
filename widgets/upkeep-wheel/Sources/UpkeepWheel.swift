import DockMagicKit
import SwiftUI

struct UpkeepWheel:DockWidget {
    let id="upkeep-wheel"
    let name="Upkeep Wheel"
    let symbol="house"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing:PopupSizing {
        let s=CGSize(width:680,height:454)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var previewExamples:[String]{["History","Complete","Schedule","Calendar","Busy month","Just done","Summer"]}
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Desk(c:c) }
}

struct Display {
    var book:Book
    var today:Day
    var message:String?
    var finish:Finish?
    init(_ model:Ledger,_ preview:Bool,_ state:PreviewState?,_ example:String?){
        today=preview ? Day(2026,10,14) : model.today
        if preview {
            switch example {
            case "Calendar":today=Day(2026,4,12)
            case "Busy month":today=Day(2026,12,4)
            case "Summer":today=Day(2026,7,15)
            default:break
            }
        }
        book=preview ? Book() : model.book
        if preview {
            switch state {
            case .loading:message="Loading"
            case .failed:message="Retry"
            case .empty:break
            default:
                book.jobs=[Job(name:"Gutters",first:Day(2026,10,4),interval:12,seasonal:true),
                           Job(name:"Boiler service",first:Day(2026,11,12),interval:12,seasonal:true),
                           Job(name:"Air filter",first:Day(2026,12,3),interval:3),
                           Job(name:"Smoke alarms",first:Day(2027,1,8),interval:1),
                           Job(name:"Garden taps",first:Day(2027,4,11),interval:12,seasonal:true)]
                for (i,date,value,note) in [(2,Day(2026,9,3),2450,"Replaced upstairs filter"),(0,Day(2025,10,10),7200,"Cleared the downpipes"),(2,Day(2026,6,3),2300,"")] {
                    let j=book.jobs[i]
                    book.records.append(Record(job:j.id,name:j.name,date:date,cents:value,note:note))
                }
                if example=="Busy month" {
                    for day in 1...5 {book.jobs.append(Job(name:"Window seals · Room "+String(day),first:Day(2026,12,day),interval:12))}
                }
                for i in book.jobs.indices {
                    let id=book.jobs[i].id
                    book.jobs[i].id=UUID(uuidString:"00000000-0000-0000-0000-00000000000"+String(i)) ?? id
                    for k in book.records.indices where book.records[k].job==id {book.records[k].job=book.jobs[i].id}
                }
                if example=="Just done",let first=book.entries.first {
                    finish=Finish(entry:first)
                    book.records.append(Record(job:first.id,name:first.job.name,date:today,cents:0,note:""))
                }
                if example=="Complete" {book.draft=Draft(book.jobs[0],logging:true);book.draft?.when=today}
                if example=="Schedule" || example=="Calendar" {book.draft=Draft(book.jobs[1])}
            }
        } else if !model.ready {message=model.failure ? "Retry" : "Loading"}
        if message != nil {book=Book()} else if !preview {finish=model.finish}
    }
}
struct Face:View {
    let c:TileContext
    @ObservedObject var model=Ledger.shared
    var body:some View {
        let d=Display(model,c.isPreview,c.previewState,c.previewExample)
        let entries=d.book.entries
        let first=entries.first
        let late=(first?.due ?? d.today)<d.today
        let name=first?.job.name ?? d.message ?? "Add job"
        let short=["Air filter":"Filter","Smoke alarms":"Alarms","Boiler service":"Boiler","Garden taps":"Taps","Loading":"Wait"]
        let title=(c.size.width<105 ? short[name] : nil) ?? name
        let side=c.edge != .bottom
        let h=c.size.height,w=c.size.width
        let tiny=h<35
        let compact=side ? h<57 : h<54
        let pic=min(w-3,side ? (tiny ? h-11 : h-(compact ? 14 : 25)) : h-3)
        let detail=first.map{$0.due==d.today ? "Due today" : (late ? "Overdue" : "Due")+" · "+months[$0.due.month-1]+" \($0.due.day)"} ?? (d.message==nil ? "Home upkeep" : "Upkeep Wheel")
        let art=Wheel(entries:entries,today:d.today,turns:model.turns,finishedMonth:d.finish?.month).frame(width:pic,height:pic)
        let label=Text(title).font(.system(size:first==nil ? min(14,h*0.4) : compact ? 13 : min(side ? 13 : 25,h*0.31),weight:.bold,design:.serif)).lineLimit(1).minimumScaleFactor(compact ? 0.8 : 0.65)
        let caption=Text(side ? (first==nil ? "Upkeep" : late ? "Overdue" : detail.replacingOccurrences(of:" · ",with:" ")) : detail).font(.system(size:side || compact ? 10 : 12,weight:.semibold)).foregroundStyle(late ? Color(0xffcf95) : paper).lineLimit(1)
        Group {
            if side {
                VStack(spacing:0){
                    ZStack {
                        art
                        if compact && late {
                            Text("!").font(.system(size:10,weight:.black)).foregroundStyle(ink).frame(width:10,height:10).background(gold,in:Circle()).offset(x:pic/2+4)
                        }
                    }
                    if compact {
                        Text(first==nil && d.message==nil ? "Add" : title)
                            .font(.system(size:tiny ? 10 : 12,weight:.bold).width(.condensed))
                            .lineLimit(1).minimumScaleFactor(tiny ? 0.97 : 0.84).frame(height:tiny ? 11 : 13)
                    } else {label.frame(height:13)}
                    if !compact {caption.frame(height:10).padding(.bottom,2)}
                }
            } else {
                HStack(spacing:tiny ? 1 : 6){
                    art
                    VStack(alignment:.leading,spacing:compact ? 0 : 2){
                        if h>=62 {Text(h>84 && first != nil ? "HOME UPKEEP  ·  "+String(entries.count)+(entries.count==1 ? " JOB" : " JOBS") : "HOME UPKEEP").tracking(1.3).font(.system(size:10,weight:.bold)).foregroundStyle(gold)}
                        label
                        if tiny && first != nil {
                            Text(late ? "Overdue" : detail.replacingOccurrences(of:" · ",with:" ")).font(.system(size:10,weight:.semibold)).lineLimit(1)
                        } else if !tiny {caption}
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            }
        }
        .padding(.horizontal,side && compact ? 1 : 4)
        .frame(width:w,height:h)
        .foregroundStyle(Color.white)
        .background(LinearGradient(colors:[late ? Color(0x973721) : Color(0x216464),ink],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:h*0.25))
        .overlay(RoundedRectangle(cornerRadius:h*0.25).strokeBorder(c.isPressed ? .white : c.isPopupOpen ? gold : c.isHovered ? paper : gold.opacity(0.5),lineWidth:c.isPressed ? 3 : c.isPopupOpen || c.isHovered ? 2 : 0.8))
        .tileValue(name+" "+detail)
    }
}
