import CoreImage
import Foundation
MainActor.assumeIsolated {
let detector=CIDetector(ofType:CIDetectorTypeQRCode,context:Matrix.context,options:[CIDetectorAccuracy:CIDetectorAccuracyHigh])
let wifi=Issue(kind:.wifi,first:"A;B",second:"test:123")
let card=Issue(kind:.contact,first:"Reading, Room",third:"desk@example.org")
for var item in [Book.sample.items[0],wifi,card] {
    for ink in Ink.allCases {
        item.ink=ink
        let m=Matrix(item)!
        expect(m.dots.contains(0),"ink exists")
        let img=CIImage(data:Stamp.png(item)!)!
        let result=detector?.features(in:img).first as? CIQRCodeFeature
        expect(result?.messageString==item.payload,"decode \(item.kind) \(ink)")
    }
}
}
expectEqual(Issue(first:" example.org ").payload,"https://example.org")
expect(!Issue(first:"bad host").printable,"invalid host")
expect(!Issue(first:"file:///test").printable,"unsupported scheme")
expect(!Issue(first:"").printable,"blank")
expect(!Issue(first:"example.org/"+String(repeating:"a",count:500)).printable,"oversized")
expect(!Issue(kind:.wifi,first:"A").printable,"missing password")
expectEqual(Issue(kind:.wifi,first:"Lobby",open:true).payload,"WIFI:T:nopass;S:Lobby;;")
expectEqual(Issue(kind:.wifi,first:"A;B",second:"test:123").payload,"WIFI:T:WPA;S:A\\;B;P:test\\:123;;")
expect(!Issue(kind:.wifi,first:String(repeating:"é",count:17),open:true).printable,"ssid bytes")
expect(!Issue(kind:.contact,first:"Desk").printable,"missing contact method")
expect(Issue(kind:.contact,first:"A,B",second:"123").payload!.contains("FN:A\\,B\r\nTEL:123"),"vcard escape")
var b=Book()
for i in 0..<18 {
    b.draft=Issue(first:"example.org/\(i)")
    b.add()
}
expectEqual(b.items.count,12)
expectEqual(b.pinned?.title,"example.org/0")
let last=b.items[0]
b.draft=last
b.add()
expectEqual(b.items[0].id,last.id)
b.draft=Issue(kind:.contact,first:"Draft")
let restored=try! Book.read(b.encoded)
expectEqual(restored.draft,b.draft)
expectEqual(restored.items,b.items)
expectEqual(restored.pin,b.pin)
b.remove(b.pinned!)
expect(b.pin==nil,"no stale pin")
expect((try? Book.read("invalid"))==nil,"invalid data")
import SwiftUI
MainActor.assumeIsolated {
    let detector=CIDetector(ofType:CIDetectorTypeQRCode,context:Matrix.context,options:[CIDetectorAccuracy:CIDetectorAccuracyHigh])
    for side:CGFloat in [46,57,59,67,112] {
        let item=Book.sample.items[0]
        let renderer=ImageRenderer(content:Code(matrix:Matrix(item)!,ink:item.ink.color).frame(width:side,height:side))
        renderer.scale=2
        let img=CIImage(cgImage:renderer.cgImage!)
        let scan=detector?.features(in:img).first as? CIQRCodeFeature
        expect(scan?.messageString==item.payload,"tile at \(side)")
    }
}
