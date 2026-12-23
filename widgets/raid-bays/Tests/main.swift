import Foundation
var p = Plan(drives:[4000,8000,4000,12000].map { Drive(gb:$0) })
expect(p.raw == 28000 && p.excess == 12000,"28 TB raw with 12 TB above smallest")
expect(p.usable(.stripe) == 16000 && p.tolerance(.stripe) == 0,"four stripes")
expect(p.usable(.mirror) == 4000 && p.tolerance(.mirror) == 3,"four copies")
expect(p.usable(.single) == 12000 && p.tolerance(.single) == 1,"single parity")
expect(p.usable(.dual) == 8000 && p.tolerance(.dual) == 2,"double parity")
expect(p.usable(.pairs) == 8000 && p.tolerance(.pairs) == 1,"two mirrored stripes")
expect(!Level.stripe.valid(1) && Level.stripe.valid(2),"stripe minimum")
expect(!Level.mirror.valid(1) && Level.mirror.valid(2),"mirror minimum")
expect(!Level.single.valid(2) && Level.single.valid(3),"parity minimum")
expect(!Level.dual.valid(3) && Level.dual.valid(4),"dual minimum")
expect(!Level.pairs.valid(2) && !Level.pairs.valid(5) && Level.pairs.valid(6),"paired count")
expect(!Plan().survives(.stripe) && Plan().smallest == 0,"empty array")
p.drives[0].out = true
expect(!p.survives(.stripe) && p.survives(.single),"one drive down")
p.drives[2].out = true
expect(p.survives(.pairs) && p.survives(.dual) && !p.survives(.single),"one loss per pair")
p.drives[2].out = false
p.drives[1].out = true
expect(!p.survives(.pairs) && p.broken == 1,"both copies lost")
expect(p.usable(.pairs) == 8000,"pull preserves nominal capacity")
expect(driveSize(" 0,512 ") == 512 && driveSize(".001") == 1,"fractional TB")
expect(driveSize("") == nil && driveSize("0") == nil && driveSize("-2") == nil,"invalid input")
expect(driveSize("1.1234") == nil && driveSize("NaN") == nil,"precision and non-numbers")
expect(driveSize(String(repeating:"9",count:10000)) == nil && driveSize("1000000") == 1000000000,"large sizes")
expect(capacity(12500) == "12.5 TB" && capacity(1000000) == "1 PB","display")
expect(tb(12000) == "12" && tb(500) == "0.5","editable sizes")
p.draft = "14."
p.edit = p.drives.first?.id
expect(Plan.read(p.encoded() ?? "") == p,"restore drives, pulled state and edit draft")
expect(Plan.read("[4000,8000]")?.raw == 12000,"legacy GB array")
expect(Plan.read("bad") == nil && Plan.read("[-1]") == nil,"reject malformed saves")

var rack = Plan(drives:[2000,4000,6000,8000].map { Drive(gb:$0) },level:.pairs)
expect(rack.lamps == [.healthy,.healthy,.healthy,.healthy],"healthy pairs all mint")
rack.drives[1].out = true
expect(rack.sequence(from:1) == [1,0],"pulled drive followed by its partner")
expect(rack.lamps == [.degraded,.failed,.healthy,.healthy],"only surviving partner amber")
rack.drives[3].out = true
expect(rack.lamps == [.degraded,.failed,.degraded,.failed],"two surviving mirrors")
rack.drives[0].out = true
expect(rack.lamps == [.failed,.failed,.degraded,.failed],"dead pair red independently of other pair")
rack.drives[3].out = false
rack.level = .single
expect(rack.lamps == [.failed,.failed,.failed,.failed],"second loss turns RAID 5 red")
rack.level = .dual
expect(rack.lamps == [.failed,.failed,.degraded,.degraded],"double parity survives two failures")
rack.drives[0].out = false
expect(rack.sequence(from:1) == [1,0,2,3],"whole set in bay order after pulled drive")
rack.level = .single
expect(rack.lamps == [.degraded,.failed,.degraded,.degraded],"single parity degraded")
rack.level = .stripe
expect(rack.lamps == [.failed,.failed,.failed,.failed],"stripe failure reaches all members")
rack.drives[1].out = false
expect(rack.lamps == [.healthy,.healthy,.healthy,.healthy],"return restores mint")
expect(rack.sequence(from:99).isEmpty,"ignore unknown bay")

expect(rack.simulation(.single) == "Ready","healthy array has no degradation warning")
rack.drives[0].out = true
expect(rack.simulation(.single) == "Degraded · 0 spare","RAID 5 cannot take another failure")
expect(rack.simulation(.dual) == "Degraded · 1 more OK","RAID 6 can take one more")
expect(rack.simulation(.mirror) == "Degraded · 2 more OK","four copies with one pulled")
expect(rack.simulation(.pairs) == "Degraded · partner critical","mirror partner at risk")
expect(rack.simulation(.stripe) == "Data lost" && rack.margin(.stripe) == nil,"lost array has no margin")
rack.drives[2].out = true
expect(rack.simulation(.dual) == "Degraded · 0 spare","RAID 6 exhausted parity")
expect(rack.simulation(.pairs) == "Degraded · partners critical","both remaining mirror partners critical")
expect(rack.simulation(.single) == "Data lost","RAID 5 exhausted beyond tolerance")
rack.drives[1].out = true
expect(rack.simulation(.pairs) == "Pair 1 lost","failed pair overrides degraded message")
expect(rack.simulation(.dual) == "Data lost","third loss defeats double parity")
expect(Plan().margin(.single) == nil && Plan().simulation(.single) == "Min 3 drives","empty array shows minimum")
