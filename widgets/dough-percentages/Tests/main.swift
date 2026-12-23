import Foundation
var loaf = Recipe(name:"White",count:"2",weight:"960",water:"70",salt:"2",starter:"20")
expect(loaf.mix?.grams == [1000,700,20,200],"1920 g divided into 192 parts")
expect(loaf.mix?.flour == 1100,"equal parts starter adds 100 g flour")
expect(loaf.mix?.water == 800,"equal parts starter adds 100 g water")
expect(loaf.mix?.label == "72.7%","800 divided by 1100")
loaf.strength = "50"
loaf.starter = "15"
loaf.weight = "935"
expect(loaf.mix?.water == 750,"150 g stiff starter supplies 50 g water")
expect(loaf.mix?.label == "68.2%","750 divided by 1100")
loaf.extras = [Extra(name:"Seeds",percent:"5")]
loaf.weight = "960"
expect(loaf.mix?.grams == [1000,700,20,150,50],"seeds contribute to total")
expect(loaf.mix?.balanced == true,"weights add up")
loaf.starter = "0"
expect(loaf.mix?.label == "70%","no starter")
loaf.count = "0"
expect(loaf.mix == nil,"zero loaves")
loaf.count = "1.5"
expect(loaf.mix == nil,"whole loaves only")
loaf.count = "1000"
loaf.weight = "100000"
expect(loaf.mix?.total == 100000000,"largest batch")
loaf.weight = String(repeating:"9",count:500)
expect(loaf.mix == nil,"huge number")
expect(amount("NaN") == nil && amount("-1") == nil,"invalid percentages")
expect(amount("2,5") == 2.5,"decimal comma")
loaf.weight = "500"
loaf.strength = "0"
expect(loaf.mix == nil,"zero starter hydration")
loaf.strength = "100"
loaf.extras = [Extra(name:"salt",percent:"1")]
expect(loaf.mix == nil,"duplicate ingredient")
loaf.extras = []
var ledger = Ledger()
expect(ledger.active == nil,"empty ledger")
let midnight = Date(timeIntervalSince1970:1709251200)
loaf.edited = midnight.addingTimeInterval(-1)
loaf.ticks = ["Water"]
ledger.put(loaf)
let restored = try? Ledger.read(ledger.encode())
expect(restored?.active == loaf,"formula and checklist round trip")
expect(restored?.active?.edited?.addingTimeInterval(1) == midnight,"leap February into March at midnight UTC")
expect((try? Ledger.read(#"{"recipes":[]}"#))?.recipes.isEmpty == true,"old ledger")
expect((try? Ledger.read("broken")) == nil,"protect malformed data")
ledger.remove(loaf.id)
expect(ledger.active == nil && ledger.recipes.isEmpty,"deleted loaf disappears")
var batch = Recipe(name:"Seeded",weight:"1770",water:"70",salt:"2",extras:[Extra(name:"Seeds",percent:"5")],ticks:["Flour","Seeds"])
let start = ScaleReading(batch)
batch.revise { $0.extras?.insert(Extra(),at:0) }
expect(batch.mix?.grams == [1000,700,20,0,50],"skip blank extra even before another ingredient")
expect(batch.rowWeights["Seeds"] == 50 && batch.names.count == 5,"correct named weight and count after blank row")
expect(batch.ticks == ["Flour","Seeds"],"inserting blank row preserves checks")
expect(ScaleReading(batch) == start,"empty row has no effect on the scale")
batch.revise { $0.extras?[1].name = "Sunflower" }
expect(batch.ticks == ["Flour","Sunflower"],"tick follows renamed ingredient")
batch.revise { $0.extras?[0].name = "Honey" }
expect(batch.mix == nil && batch.ticks?.count == 2,"unfinished entry retains ticks")
let oneMissing = ScaleReading(batch)
batch.revise { $0.weight = "" }
expect(abs(ScaleReading(batch).rest) > abs(oneMissing.rest) && oneMissing.rest != 0,"more missing fields increase resting tilt")
ledger.put(batch)
batch = (try? Ledger.read(ledger.encode()))?.active ?? Recipe()
batch.revise { $0.weight = "1770"; $0.extras?[0].percent = "0" }
expect(batch.ticks == ["Flour","Sunflower"],"unchanged weights retained across unfinished save and restore")
batch.revise { $0.water = "70.00" }
expect(batch.ticks?.count == 2,"equivalent numeric input keeps ticks")
batch.ticks = []
expect(ScaleReading(batch) == start,"ticks do not change vessel levels or tilt")
batch.ticks = ["Flour","Sunflower"]
batch.revise { $0.water = "72" }
let wetter = ScaleReading(batch)
expect(batch.ticks?.isEmpty == true,"new weights clear affected checks")
expect(wetter.deflection(from:start) > 0 && wetter.rest == 0,"water increase lowers jug then settles level")
expect(start.deflection(from:wetter) < 0,"more flour lowers sack")
batch.revise { $0.water = "95" }
let wettest = ScaleReading(batch)
expect(wettest.deflection(from:start) > wetter.deflection(from:start),"larger change swings farther")
expect(wettest.sack < wetter.sack && wettest.jug > wetter.jug,"sack drops and jug rises for wetter dough")
expect(wettest.deflection(from:wettest) == 0,"unchanged recipe has no swing")
ledger.current = nil
expect(ledger.invitation == "Pick loaf" && Ledger().invitation == "Add loaf","finished ledger offers saved loaves")
