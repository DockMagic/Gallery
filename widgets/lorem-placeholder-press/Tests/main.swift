for kind in Kind.allCases {
    for flavor in Flavor.allCases {
        for seed in [0,1,9,999999] {
            for count in [1,2,20] {
                let b = Batch(kind:kind,flavor:flavor,count:count,seed:seed)
                guard let saved = try? b.saved() else {
                    expect(false, "Could not encode batch")
                    continue
                }
                expectEqual(Batch.read(saved), b)
                expectEqual(Set([b, Batch.read(saved)]).count, 1)
                expectEqual(b.output.components(separatedBy:kind == .paragraphs ? "\n\n":"\n").count,count)
                expect(Set(b.items).count == count,"Unique \(kind) \(flavor) \(seed)")
                for item in b.items {
                    switch kind {
                    case .emails: expect(item.hasSuffix("@example.invalid"),"Domain")
                    case .addresses: expect(item.contains("Nowhereland"),"Place")
                    case .names: expect(item.split(separator:" ").count == 2 && !item.hasSuffix("fiction"),"Name")
                    case .paragraphs: expectEqual(item.filter{$0 == "."}.count,3)
                    case .sentences: expectEqual(item.filter{$0 == "."}.count,1)
                    case .headlines: expect(!item.contains("."),"Headline")
                    }
                }
            }
        }
    }
}
for bad in ["","{", #"{"seed":45,"count":4,"flavor":"Nature","kind":"Emails"}"# + "broken"] {
    expectEqual(Batch.read(bad),Batch())
}
for invalid in [Batch(count:0),Batch(count:21),Batch(seed:Int.max),Batch(seed:-1)] {
    guard let saved = try? invalid.saved() else {
        expect(false, "Could not encode invalid fixture")
        continue
    }
    expectEqual(Batch.read(saved), Batch())
}
expectEqual(Batch.read(#"{"seed":45,"count":4,"flavor":"Nature","kind":"Emails"}"#),
            Batch(kind:.emails, flavor:.nature, count:4, seed:45))

for flavor in Flavor.allCases {
    let names = Batch(kind:.names, flavor:flavor, count:20).items
    let emails = Batch(kind:.emails, flavor:flavor, count:20).items
    expectEqual(Set(names.compactMap { $0.split(separator:" ").last }).count,20)
    expectEqual(names.map { $0.lowercased().replacingOccurrences(of:" ", with:".")+"@example.invalid" },emails)
    let streets = Batch(kind:.addresses, flavor:flavor, count:20).items
    expect(Set(streets.compactMap { $0.split(separator:",").first?.split(separator:" ").last }).count >= 6,"Street variety")
    expect(streets.allSatisfy { !$0.contains("paper Lane") && $0.hasSuffix("Nowhereland 00000") },"Invented addresses")
}
expectEqual(CutPhase(time:0).progress,0)
expectEqual(CutPhase(time:0.56).progress,1)
expectEqual(CutPhase(time:0.56).landing(0),0)
expect(CutPhase(time:0.7).landing(0) > CutPhase(time:0.7).landing(1),"Stagger")
expectEqual(CutPhase(time:1.1).landing(19),1)
