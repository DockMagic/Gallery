import SwiftUI
import DockMagicKit
import ImageIO

struct Grid {
    let w,h:Double
    let cols:Int
    var side:Double { w / Double(cols) }
    var rows:Int { Int(ceil(h/side - 1e-10)) }
    var count:Int { rows*cols }
    func label(_ i:Int)->String { String(Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")[i%cols])+String(i/cols+1) }
    func lines(_ horizontal:Bool)->[Double] {
        (1..<(horizontal ? rows : cols)).map{Double($0)*side} + [horizontal ? h:w]
    }
    func rect(_ i:Int)->CGRect {
        let y = Double(i/cols)*side
        return CGRect(x:Double(i%cols)*side,y:y,width:side,height:min(side,h-y))
    }
    static func number(_ s:String)->Double? {
        let t=s.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:",",with:".")
        guard t.count<=16,t.allSatisfy({"0123456789.".contains($0)}),let n=Double(t),(1...10000).contains(n) else{return nil}
        return n
    }
    init?(_ width:String,_ height:String,_ columns:String){
        guard let a=Self.number(width),let b=Self.number(height),let n=Int(columns),(1...26).contains(n),b*Double(n)/a<=36.0000000001, max(a/b,b/a)<=10 else{return nil}
        w=a;h=b;cols=n
    }
    static func fmt(_ x:Double)->String {
        String(format:"%.5f",x).replacingOccurrences(of:"\\.?0+$",with:"",options:.regularExpression)
    }
}
struct Sheet:Codable {
    var width="60",height="45",columns="6",unit="cm"
    var draft:[String]?
    var file:String?
    var done:Set<Int>=[]
    var focus:Int?
    var inverted:Bool?
    var grid:Grid? { Grid(width,height,columns) }
    var fields:[String]{draft ?? [width,height,columns,unit]}
    var proposal:Grid? { Grid(fields[0],fields[1],fields[2]) }
    mutating func apply(){
        guard let p=proposal else{return}
        let a=fields
        if grid?.cols != p.cols || abs((grid.map{$0.h/$0.w} ?? 0)-p.h/p.w)>1e-10 {reset()}
        width=a[0];height=a[1];columns=a[2];unit=a[3];draft=nil
    }
    mutating func reset(){ done=[];focus=nil;inverted=nil }
    mutating func tick(){
        guard let i=focus,let g=grid,(0..<g.count).contains(i) else{return}
        if done.contains(i){done.remove(i)}else{done.insert(i)}
    }
    static func read(_ s:String)throws->Sheet{
        var a=try JSONDecoder().decode(Self.self,from:Data(s.utf8))
        guard let g=a.grid,["cm","in"].contains(a.unit),[nil,"gridA","gridB"].contains(a.file) else{throw Failure.invalid}
        if a.draft?.count != 4 {a.draft=nil}
        a.done=a.done.filter{(0..<g.count).contains($0)}
        if let i=a.focus, !(0..<g.count).contains(i){a.focus=nil}
        return a
    }
    enum Failure:Error{case invalid}
    func saved()throws->String{String(decoding:try JSONEncoder().encode(self),as:UTF8.self)}
}
func photoData(_ data:Data)throws->Data{
    guard let src=CGImageSourceCreateWithData(data as CFData,nil) else{throw Sheet.Failure.invalid}
    for size in [3200,2100,1400] {
        let opts:[CFString:Any]=[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:size]
        if let im=CGImageSourceCreateThumbnailAtIndex(src,0,opts as CFDictionary),
           let d=NSBitmapImageRep(cgImage:im).representation(using:.jpeg,properties:[.compressionFactor:0.9]),d.count<4900000{return d}
    }
    throw Sheet.Failure.invalid
}
@MainActor final class Studio:ObservableObject {
    static let live=Studio()
    @Published var sheet=Sheet()
    @Published var photo:NSImage?
    @Published var busy=true
    @Published var error=""
    @Published var blocked=false
    var writing=false
    var pending=false
    let key="transfer.v1"
    init(preview:Bool=false){
        if !preview {Task{await load()}}
    }
    func load()async{
        busy=true
        defer{busy=false}
        do{
            if let s=try await DM.storageGet(key){sheet=try Sheet.read(s)}
            if let f=sheet.file {
                guard let data=try await DM.dataGet(f),let im=NSImage(data:data) else{throw Sheet.Failure.invalid}
                photo=im
            }
            blocked=false;error=""
        }catch{blocked=true;self.error="Couldn’t open the saved print."}
    }
    func change(_ edit:(inout Sheet)->Void){
        var next=sheet;edit(&next);sheet=next;pending=true
        if !writing {writing=true;Task{await flush()}}
    }
    func flush()async{
        defer{writing=false}
        while pending{
            pending=false
            do{try await DM.storageSet(key,sheet.saved());error=""}
            catch{self.error="Changes aren’t saved.";return}
        }
    }
    func replace(delete:Bool=false, pick: () async throws -> Data = { try await DM.pickFile().data })async{
        guard !busy else{return}
        busy=true
        defer{busy=false}
        while writing{await Task.yield()}
        var next=sheet
        let old=next.file
        next.reset();next.file=nil
        var im:NSImage?
        do{
            if !delete{
                let raw=try await pick()
                let data=try await Task.detached{try photoData(raw)}.value
                guard let image=NSImage(data:data) else{throw Sheet.Failure.invalid}
                im=image
                let slot=old=="gridA" ? "gridB":"gridA"
                try await DM.dataSet(slot,data)
                next.file=slot
            }
            try await DM.storageSet(key,next.saved())
            sheet=next;photo=im;error="";blocked=false
            if let old {try await DM.dataSet(old,nil)}
        }catch DMError.cancelled { return }
        catch{self.error="File operation failed. Check access or try another image."}
    }
}
