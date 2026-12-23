import SwiftUI
import DockMagicKit

struct Crease {
    let a,b,d: CGFloat
    init(_ a: CGFloat,_ b: CGFloat,_ d: CGFloat = 0){ self.a=a; self.b=b; self.d=d }
    func side(_ p: CGPoint)->CGFloat { a*p.x+b*p.y-d }
    func flip(_ p: CGPoint,_ fraction: CGFloat = 1)->CGPoint {
        let k=2*side(p)*fraction/(a*a+b*b)
        return CGPoint(x:p.x-k*a,y:p.y-k*b)
    }
    func clip(_ polygon:[CGPoint])->[CGPoint] {
        var result=[CGPoint]()
        guard var last=polygon.last else {return []}
        for p in polygon {
            let x=side(last), y=side(p)
            if x*y < 0 {
                let t=x/(x-y)
                result.append(CGPoint(x:last.x+t*(p.x-last.x),y:last.y+t*(p.y-last.y)))
            }
            if y >= 0 {result.append(p)}
            last=p
        }
        return result
    }
}
struct Puzzle {
    let n:Int
    let folds:[Crease]
    let polygons:[[CGPoint]]
    let punch:Int
    init(_ level:Int,_ seed:Int){
        let l=min(9,max(0,level))
        n=l<3 ? 4 : l<5 ? 6 : 8
        let h=CGFloat(n)/2
        let left=Crease(-1,0,-h),top=Crease(0,-1,-h),diag=Crease(1,-1)
        let bottom=Crease(0,1,h),right=Crease(1,0,h),anti=Crease(-1,-1,-2*h)
        switch l {
        case 0: folds=[left,top]
        case 1: folds=[bottom,right]
        case 2,4: folds=l==2 ? [diag,anti] : [anti,Crease(-1,1)]
        case 3: folds=[right,top]
        case 5: folds=[top,Crease(0,-1,-h/2)]
        case 6: folds=[bottom,left,Crease(0,1,h*1.5)]
        case 7: folds=[left,top,diag]
        case 8: folds=[diag,anti,right]
        default: folds=[anti,Crease(-1,1),bottom]
        }
        var shapes=[[CGPoint.zero,CGPoint(x:h*2,y:0),CGPoint(x:h*2,y:h*2),CGPoint(x:0,y:h*2)]]
        let lines=folds
        for line in lines {shapes.append(line.clip(shapes.last ?? []))}
        polygons=shapes
        let width=n
        let options=(0..<width*width).filter { i in
            let p=Self.point(i,width)
            return lines.allSatisfy{$0.side(p)>0}
        }
        punch=options.isEmpty ? 0 : options[Int(seed.magnitude % UInt(options.count))]
    }
    static func point(_ i:Int,_ n:Int)->CGPoint { CGPoint(x:CGFloat(i%n)+0.5,y:CGFloat(i/n)+0.5) }
    func point(_ i:Int)->CGPoint {Self.point(i,n)}
    func holes(_ depth:Int=0)->[CGPoint] {
        var points=[point(punch)]
        for line in folds.dropFirst(max(0,depth)).reversed(){points += points.map{line.flip($0)}}
        return points
    }
    var answer:Set<Int>{Set(holes().map{Int($0.y)*n+Int($0.x)})}
}

struct Record: Codable {
    var total=0, wins=0, roundWins=0, seed=0
    var marks=Set<Int>(), days=Set<String>()
    var started=false, checked=false
    var index:Int {max(0,total-(checked ? 1 : 0))%10}
    var puzzle:Puzzle {Puzzle(index,seed)}
    var accuracy:String {total==0 ? "Play" : "\(Int((100*Double(wins)/Double(total)).rounded()))%"}
    static func day(_ time:Date,_ calendar:Calendar = .current)->String {
        let c=calendar.dateComponents([.era,.year,.month,.day],from:time)
        return "\(c.era ?? 0)-\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }
    mutating func start(_ number:Int){
        guard !started || checked else{return}
        if total%10==0 {roundWins=0}
        seed=number; marks=[]; started=true; checked=false
    }
    mutating func toggle(_ i:Int){
        let n=puzzle.n
        guard started,!checked,(0..<n*n).contains(i) else{return}
        if !marks.insert(i).inserted {marks.remove(i)}
    }
    mutating func submit(_ time:Date)->Bool {
        guard started,!checked,!marks.isEmpty,total<Int.max else{return false}
        if marks==puzzle.answer {wins+=1;roundWins+=1}
        total+=1;checked=true;days.insert(Self.day(time))
        return true
    }
    func encode() throws -> String {String(decoding:try JSONEncoder().encode(self),as:UTF8.self)}
    static func decode(_ string:String?) throws -> Self {
        guard let string else{return Self()}
        let data=Data(string.utf8)
        guard var obj=try JSONSerialization.jsonObject(with:data) as? [String:Any],
              obj["total"] != nil,obj["wins"] != nil else{throw CocoaError(.fileReadCorruptFile)}
        let defaults=try JSONSerialization.jsonObject(with:JSONEncoder().encode(Self())) as? [String:Any] ?? [:]
        obj.merge(defaults){old,_ in old}
        let r=try JSONDecoder().decode(Self.self,from:JSONSerialization.data(withJSONObject:obj))
        guard r.total>=0,r.wins>=0,r.wins<=r.total,(0...10).contains(r.roundWins),
              !r.checked || (r.started && r.total>0),
              r.marks.allSatisfy({(0..<r.puzzle.n*r.puzzle.n).contains($0)}) else{throw CocoaError(.fileReadCorruptFile)}
        return r
    }
}

@MainActor final class Studio: ObservableObject {
    static let shared=Studio()
    @Published var book=Record()
    @Published var ready=false; @Published var error=false; @Published var busy=false
    @Published var depth:CGFloat=0; @Published var cut:CGFloat=0
    private var loading=false, saving=false, dirty=false
    func load() async {
        guard !ready,!loading else{return}
        loading=true
        defer{loading=false}
        do {
            book=try Record.decode(try await DM.storageGet("fold-punch"))
            depth=book.checked ? 0 : CGFloat(book.puzzle.folds.count)
            cut=book.started ? 1 : 0
            ready=true;error=false
        } catch {self.error=true}
    }
    func save(){
        dirty=true
        guard !saving else{return}
        saving=true
        Task {
            while dirty {
                dirty=false
                do {try await DM.storageSet("fold-punch",try book.encode());error=false}
                catch {self.error=true;break}
            }
            saving=false
        }
    }
    func replay(_ reduce:Bool){
        guard !busy else{return}
        if !reduce {play(book.checked,false);return}
        let p=book.puzzle
        depth=CGFloat(p.nextDepth(Int(depth),opening:book.checked))
        cut=book.checked || Int(depth)==p.folds.count ? 1 : 0
    }
    func play(_ reverse:Bool,_ reduce:Bool){
        guard !busy else{return}
        busy=true
        let end=CGFloat(book.puzzle.folds.count)
        depth=reverse ? end : 0;cut=reverse ? 1 : 0
        if reduce {depth=reverse ? 0 : end;cut=1;busy=false;return}
        Task {
            try? await Task.sleep(for:.milliseconds(320))
            withAnimation(.linear(duration:Double(end)*0.78)){depth=reverse ? 0 : end}
            try? await Task.sleep(for:.milliseconds(Int(end)*780))
            if !reverse {
                withAnimation(.easeOut(duration:0.28)){cut=1}
                try? await Task.sleep(for:.milliseconds(300))
            }
            busy=false
        }
    }
}

extension Puzzle {
    // Each reflection appends a copy of all preceding holes.
    func origin(_ index:Int)->Int {
        index <= 0 ? 0 : Int.bitWidth-index.leadingZeroBitCount
    }
    func nextDepth(_ current:Int, opening:Bool)->Int {
        let last=folds.count
        if opening {return current<=0 || current>last ? last : current-1}
        return current<0 || current>=last ? 0 : current+1
    }
    func segments(_ index:Int)->[[CGPoint]] {
        guard folds.indices.contains(index) else{return []}
        let edge=polygons[index+1].filter{folds[index].side($0)==0}
        guard edge.count==2 else{return []}
        var parts=[edge]
        for previous in folds.prefix(index).reversed(){
            parts += parts.map { pair in pair.map{previous.flip($0)} }
        }
        return parts
    }
}
extension Crease {
    func arrow(opening:Bool)->String {
        let x=opening ? -a : a,y=opening ? -b : b
        if x==0 {return y>0 ? "↓" : "↑"}
        if y==0 {return x>0 ? "→" : "←"}
        if y>0 {return x>0 ? "↘" : "↙"}
        return x>0 ? "↗" : "↖"
    }
}
