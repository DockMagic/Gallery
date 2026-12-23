import Foundation
expect(Grid("","2","3")==nil,"empty width")
expect(Grid("1","-2","3")==nil,"negative height")
expect(Grid("nan","2","3")==nil,"nonfinite")
expect(Grid("1","2",String(repeating:"9",count:400))==nil,"overflow")
expect(Grid("10001","2000","1")==nil,"size limit")
expect(Grid("10","10","27")==nil,"alphabet limit")
expect(Grid("10","20","19")==nil,"row limit")
expect(Grid("10","10","0")==nil,"zero columns")
expectEqual(Grid.number(" 3,75 "),3.75)
expectEqual(Grid.fmt(10),"10")
expectEqual(Grid.fmt(10.125),"10.125")
if let g=Grid("60","45","6"){
    expectEqual(g.rows,5)
    expectEqual(g.rect(29).height,5)
    expectEqual(g.label(29),"F5")
    expectEqual(g.lines(true),[10,20,30,40,45])
    expectEqual(g.lines(false),[10,20,30,40,50,60])
}else{expect(false,"standard grid")}
expectEqual(Grid("10","10","7")?.rows,7)
var s=Sheet()
s.focus=5;s.tick()
expectEqual(s.done,[5])
s.tick();expect(s.done.isEmpty,"undo")
s.tick();s.draft=["120","90","6","in"];s.apply()
expectEqual(s.done,[5])
do{
    let data=try s.saved()
    let restored=try Sheet.read(data)
    expectEqual(restored.done,s.done)
    expectEqual(restored.unit,"in")
    let old=try Sheet.read(#"{"width":"10","height":"10","columns":"2","unit":"cm","done":[0,-1,4],"focus":8}"#)
    expectEqual(old.done,[0])
    expect(old.focus==nil,"obsolete selection")
}catch{expect(false,"round trip")}
s.draft=["12","12","4","cm"];s.apply()
expect(s.done.isEmpty,"grid changed")
expect((try? Sheet.read("{}"))==nil,"reject corrupt save")
expect((try? photoData(Data()))==nil,"reject empty file")

import DockMagicKit
let studio = Studio(preview:true)
studio.busy=false
await studio.replace(pick:{ throw DMError.cancelled })
expect(studio.error.isEmpty && studio.sheet.file == nil && !studio.busy,"cancel first photo")
studio.sheet.file="gridA"
studio.sheet.done=[2,5]
studio.sheet.focus=3
await studio.replace(pick:{ throw DMError.cancelled })
expectEqual(studio.sheet.file,"gridA")
expectEqual(studio.sheet.done,[2,5])
expectEqual(studio.sheet.focus,3)
expect(studio.error.isEmpty && !studio.busy,"cancel replacement")
