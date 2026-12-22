for kind in Kind.allCases {
    for flavor in Flavor.allCases {
        for seed in [0,1,9,999999] {
            for count in [1,2,20] {
                let b = Batch(kind:kind,flavor:flavor,count:count,seed:seed)
                expectEqual(Batch.read(b.saved), b)
                expectEqual(b.output.components(separatedBy:kind == .paragraphs ? "\n\n":"\n").count,count)
                expect(Set(b.items).count == count,"Unique \(kind) \(flavor) \(seed)")
                for item in b.items {
                    switch kind {
                    case .emails: expect(item.hasSuffix("@example.invalid"),"Domain")
                    case .addresses: expect(item.contains("Nowhereland"),"Place")
                    case .names: expect(item.hasSuffix("fiction"),"Name")
                    case .paragraphs: expectEqual(item.filter{$0 == "."}.count,3)
                    case .sentences: expectEqual(item.filter{$0 == "."}.count,1)
                    case .headlines: expect(!item.contains("."),"Headline")
                    }
                }
            }
        }
    }
}
for bad in ["","{",Batch(count:0).saved,Batch(count:21).saved,Batch(seed:Int.max).saved,Batch(seed:-1).saved] {
    expectEqual(Batch.read(bad),Batch())
}
