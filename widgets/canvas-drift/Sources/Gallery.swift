import SwiftUI
import DockMagicKit

struct Work: Codable {
    let artist, title, year, url: String
    init(_ artist:String,_ title:String,_ year:String,_ url:String) {
        self.artist = artist
        self.title = title
        self.year = year
        self.url = url
    }
}
let works: [Work] = [
    Work("Claude Monet", "Stacks of Wheat (Sunset, Snow Effect)", "1890–91", "https://upload.wikimedia.org/wikipedia/commons/thumb/4/40/Claude_Monet_-_Stacks_of_Wheat_%28Sunset%2C_Snow_Effect%29_-_1922.431_-_Art_Institute_of_Chicago.jpg/1280px-Claude_Monet_-_Stacks_of_Wheat_%28Sunset%2C_Snow_Effect%29_-_1922.431_-_Art_Institute_of_Chicago.jpg"),
    Work("Vincent van Gogh", "Self-Portrait", "1887", "https://upload.wikimedia.org/wikipedia/commons/thumb/3/37/Vincent_van_Gogh_-_Self-Portrait_-_1954.326_-_Art_Institute_of_Chicago.jpg/1280px-Vincent_van_Gogh_-_Self-Portrait_-_1954.326_-_Art_Institute_of_Chicago.jpg"),
    Work("Paul Cézanne", "The Basket of Apples", "c. 1893", "https://upload.wikimedia.org/wikipedia/commons/thumb/3/38/Paul_C%C3%A9zanne_-_The_Basket_of_Apples_-_1926.252_-_Art_Institute_of_Chicago.jpg/1280px-Paul_C%C3%A9zanne_-_The_Basket_of_Apples_-_1926.252_-_Art_Institute_of_Chicago.jpg"),
    Work("Claude Monet", "On the Bank of the Seine, Bennecourt", "1868", "https://upload.wikimedia.org/wikipedia/commons/thumb/f/f8/Claude_Monet_-_On_the_Bank_of_the_Seine%2C_Bennecourt_-_1922.427_-_Art_Institute_of_Chicago.jpg/1280px-Claude_Monet_-_On_the_Bank_of_the_Seine%2C_Bennecourt_-_1922.427_-_Art_Institute_of_Chicago.jpg"),
    Work("Pierre-Auguste Renoir", "Two Sisters (On the Terrace)", "1881", "https://upload.wikimedia.org/wikipedia/commons/thumb/1/1d/Pierre-Auguste_Renoir_-_Two_Sisters_%28On_the_Terrace%29_-_1933.455_-_Art_Institute_of_Chicago.jpg/1280px-Pierre-Auguste_Renoir_-_Two_Sisters_%28On_the_Terrace%29_-_1933.455_-_Art_Institute_of_Chicago.jpg"),
    Work("Hannah Brown Skeele", "Fruit Piece", "1860", "https://upload.wikimedia.org/wikipedia/commons/thumb/8/8b/Hannah_Brown_Skeele_-_Fruit_Piece_-_2001.6_-_Art_Institute_of_Chicago.jpg/1280px-Hannah_Brown_Skeele_-_Fruit_Piece_-_2001.6_-_Art_Institute_of_Chicago.jpg"),
    Work("Claude Monet", "The Beach at Sainte-Adresse", "1867", "https://upload.wikimedia.org/wikipedia/commons/thumb/a/a3/Claude_Monet_-_The_Beach_at_Sainte-Adresse_-_1933.439_-_Art_Institute_of_Chicago.jpg/1280px-Claude_Monet_-_The_Beach_at_Sainte-Adresse_-_1933.439_-_Art_Institute_of_Chicago.jpg"),
    Work("Berthe Morisot", "Woman at Her Toilette", "1875–80", "https://upload.wikimedia.org/wikipedia/commons/thumb/9/9b/Berthe_Morisot_-_Woman_at_Her_Toilette_-_1924.127_-_Art_Institute_of_Chicago.jpg/1280px-Berthe_Morisot_-_Woman_at_Her_Toilette_-_1924.127_-_Art_Institute_of_Chicago.jpg"),
    Work("Claude Monet", "Apples and Grapes", "1880", "https://upload.wikimedia.org/wikipedia/commons/thumb/c/c8/Claude_Monet_-_Apples_and_Grapes_-_1933.1152_-_Art_Institute_of_Chicago.jpg/1280px-Claude_Monet_-_Apples_and_Grapes_-_1933.1152_-_Art_Institute_of_Chicago.jpg"),
    Work("Albert Bierstadt", "Mountain Brook", "1863", "https://upload.wikimedia.org/wikipedia/commons/thumb/e/e3/Albert_Bierstadt_-_Mountain_Brook_-_1997.365_-_Art_Institute_of_Chicago.jpg/1280px-Albert_Bierstadt_-_Mountain_Brook_-_1997.365_-_Art_Institute_of_Chicago.jpg"),
    Work("Adolphe Joseph Thomas Monticelli", "Portrait of Monsieur Rouland", "c. 1875", "https://upload.wikimedia.org/wikipedia/commons/thumb/6/60/Adolphe_Joseph_Thomas_Monticelli_-_Portrait_of_Monsieur_Rouland_-_1958.117_-_Art_Institute_of_Chicago.jpg/1280px-Adolphe_Joseph_Thomas_Monticelli_-_Portrait_of_Monsieur_Rouland_-_1958.117_-_Art_Institute_of_Chicago.jpg"),
    Work("Adolphe Joseph Thomas Monticelli", "Still Life with Fruit and Wine Jug", "1874", "https://upload.wikimedia.org/wikipedia/commons/thumb/0/08/Adolphe_Joseph_Thomas_Monticelli_-_Still_Life_with_Fruit_and_Wine_Jug_-_1988.261_-_Art_Institute_of_Chicago.jpg/1280px-Adolphe_Joseph_Thomas_Monticelli_-_Still_Life_with_Fruit_and_Wine_Jug_-_1988.261_-_Art_Institute_of_Chicago.jpg"),
    Work("William Merritt Chase", "Wind-Swept Sands", "1894", "https://upload.wikimedia.org/wikipedia/commons/thumb/8/80/William_Merritt_Chase_-_Wind-Swept_Sands_-_1991.249_-_Art_Institute_of_Chicago.jpg/1280px-William_Merritt_Chase_-_Wind-Swept_Sands_-_1991.249_-_Art_Institute_of_Chicago.jpg"),
    Work("Ammi Phillips", "Cornelius Allerton", "1821–22", "https://upload.wikimedia.org/wikipedia/commons/thumb/0/0d/Ammi_Phillips_-_Cornelius_Allerton_-_1946.394_-_Art_Institute_of_Chicago.jpg/1280px-Ammi_Phillips_-_Cornelius_Allerton_-_1946.394_-_Art_Institute_of_Chicago.jpg"),
    Work("Carducius Plantagenet Ream", "Purple Plums", "c. 1895", "https://upload.wikimedia.org/wikipedia/commons/thumb/3/32/Carducius_Plantagenet_Ream_-_Purple_Plums_-_1899.907_-_Art_Institute_of_Chicago.jpg/1280px-Carducius_Plantagenet_Ream_-_Purple_Plums_-_1899.907_-_Art_Institute_of_Chicago.jpg"),
    Work("Frederic Edwin Church", "View of Cotopaxi", "1857", "https://upload.wikimedia.org/wikipedia/commons/thumb/f/fb/Frederic_Edwin_Church_-_View_of_Cotopaxi_-_1919.753_-_Art_Institute_of_Chicago.jpg/1280px-Frederic_Edwin_Church_-_View_of_Cotopaxi_-_1919.753_-_Art_Institute_of_Chicago.jpg"),
    Work("Ammi Phillips", "Mrs. Reuben Allerton (Lois Atherton)", "1821–22", "https://upload.wikimedia.org/wikipedia/commons/thumb/4/48/Ammi_Phillips_-_Mrs._Reuben_Allerton_%28Lois_Atherton%29_-_1946.395_-_Art_Institute_of_Chicago.jpg/1280px-Ammi_Phillips_-_Mrs._Reuben_Allerton_%28Lois_Atherton%29_-_1946.395_-_Art_Institute_of_Chicago.jpg"),
    Work("De Scott Evans", "The Irish Question", "1884", "https://upload.wikimedia.org/wikipedia/commons/thumb/c/ca/De_Scott_Evans_-_The_Irish_Question_-_2004.3_-_Art_Institute_of_Chicago.jpg/1280px-De_Scott_Evans_-_The_Irish_Question_-_2004.3_-_Art_Institute_of_Chicago.jpg"),
    Work("Frédéric Bazille", "Landscape at Chailly", "1865", "https://upload.wikimedia.org/wikipedia/commons/thumb/b/bc/Fr%C3%A9d%C3%A9ric_Bazille_-_Landscape_at_Chailly_-_1973.64_-_Art_Institute_of_Chicago.jpg/1280px-Fr%C3%A9d%C3%A9ric_Bazille_-_Landscape_at_Chailly_-_1973.64_-_Art_Institute_of_Chicago.jpg"),
    Work("Anders Zorn", "Maria Sheldon Scammon", "1895", "https://upload.wikimedia.org/wikipedia/commons/thumb/3/37/Anders_Zorn_-_Maria_Sheldon_Scammon_-_1902.39_-_Art_Institute_of_Chicago.jpg/1280px-Anders_Zorn_-_Maria_Sheldon_Scammon_-_1902.39_-_Art_Institute_of_Chicago.jpg"),
    Work("Eugène Carrière", "Still Life", "c. 1875", "https://upload.wikimedia.org/wikipedia/commons/thumb/d/d2/Eug%C3%A8ne_Carri%C3%A8re_-_Still_Life_-_1967.183_-_Art_Institute_of_Chicago.jpg/1280px-Eug%C3%A8ne_Carri%C3%A8re_-_Still_Life_-_1967.183_-_Art_Institute_of_Chicago.jpg"),
    Work("George Inness", "After a Summer Shower", "1894", "https://upload.wikimedia.org/wikipedia/commons/thumb/4/42/George_Inness_-_After_a_Summer_Shower_-_1911.29_-_Art_Institute_of_Chicago.jpg/1280px-George_Inness_-_After_a_Summer_Shower_-_1911.29_-_Art_Institute_of_Chicago.jpg"),
    Work("Angelica Kauffmann", "Mrs. Hugh Morgan and Her Daughter", "c. 1771", "https://upload.wikimedia.org/wikipedia/commons/thumb/f/f9/Angelica_Kauffmann_-_Mrs._Hugh_Morgan_and_Her_Daughter_-_1960.873_-_Art_Institute_of_Chicago.jpg/1280px-Angelica_Kauffmann_-_Mrs._Hugh_Morgan_and_Her_Daughter_-_1960.873_-_Art_Institute_of_Chicago.jpg"),
    Work("Henri Fantin-Latour", "Roses in a Bowl", "1881", "https://upload.wikimedia.org/wikipedia/commons/thumb/5/54/Henri_Fantin-Latour_-_Roses_in_a_Bowl_-_1964.203_-_Art_Institute_of_Chicago.jpg/1280px-Henri_Fantin-Latour_-_Roses_in_a_Bowl_-_1964.203_-_Art_Institute_of_Chicago.jpg"),
    Work("George Inness", "Catskill Mountains", "1870", "https://upload.wikimedia.org/wikipedia/commons/thumb/3/37/George_Inness_-_Catskill_Mountains_-_1912.1623_-_Art_Institute_of_Chicago.jpg/1280px-George_Inness_-_Catskill_Mountains_-_1912.1623_-_Art_Institute_of_Chicago.jpg"),
    Work("Anne-Louis Girodet de Roussy-Trioson", "Portrait of the Katchef Dahouth, Christian Mameluke", "1804", "https://upload.wikimedia.org/wikipedia/commons/thumb/9/98/Anne-Louis_Girodet_de_Roussy-Trioson_-_Portrait_of_the_Katchef_Dahouth%2C_Christian_Mameluke_-_1987.260_-_Art_Institute_of_Chicago.jpg/1280px-Anne-Louis_Girodet_de_Roussy-Trioson_-_Portrait_of_the_Katchef_Dahouth%2C_Christian_Mameluke_-_1987.260_-_Art_Institute_of_Chicago.jpg"),
    Work("Henri Fantin-Latour", "Still Life with Flowers", "1881", "https://upload.wikimedia.org/wikipedia/commons/thumb/9/91/Henri_Fantin-Latour_-_Still_Life_with_Flowers_-_1988.260_-_Art_Institute_of_Chicago.jpg/1280px-Henri_Fantin-Latour_-_Still_Life_with_Flowers_-_1988.260_-_Art_Institute_of_Chicago.jpg"),
    Work("Eugène Louis Boudin", "La Touques near Deauville", "1883", "https://upload.wikimedia.org/wikipedia/commons/thumb/b/b7/Eug%C3%A8ne_Louis_Boudin_-_La_Touques_near_Deauville_-_1980.79_-_Art_Institute_of_Chicago.jpg/1280px-Eug%C3%A8ne_Louis_Boudin_-_La_Touques_near_Deauville_-_1980.79_-_Art_Institute_of_Chicago.jpg"),
    Work("Anton Raffael Mengs", "Portrait of Cardinal Zelada", "1773", "https://upload.wikimedia.org/wikipedia/commons/thumb/0/03/Anton_Raffael_Mengs_-_Portrait_of_Cardinal_Zelada_-_1969.2_-_Art_Institute_of_Chicago.jpg/1280px-Anton_Raffael_Mengs_-_Portrait_of_Cardinal_Zelada_-_1969.2_-_Art_Institute_of_Chicago.jpg"),
    Work("Henri Fantin-Latour", "Still Life, Corner of a Table", "1873", "https://upload.wikimedia.org/wikipedia/commons/thumb/9/90/Henri_Fantin-Latour_-_Still_Life%2C_Corner_of_a_Table_-_1951.226_-_Art_Institute_of_Chicago.jpg/1280px-Henri_Fantin-Latour_-_Still_Life%2C_Corner_of_a_Table_-_1951.226_-_Art_Institute_of_Chicago.jpg"),
    Work("Claude Joseph Vernet", "Morning", "1760", "https://upload.wikimedia.org/wikipedia/commons/thumb/d/de/Claude_Joseph_Vernet_-_Morning_-_1933.1101_-_Art_Institute_of_Chicago.jpg/1280px-Claude_Joseph_Vernet_-_Morning_-_1933.1101_-_Art_Institute_of_Chicago.jpg"),
    Work("Antonio Maria Esquivel", "Portrait of a Man", "1843", "https://upload.wikimedia.org/wikipedia/commons/thumb/7/76/Antonio_Maria_Esquivel_-_Portrait_of_a_Man_-_1956.134_-_Art_Institute_of_Chicago.jpg/1280px-Antonio_Maria_Esquivel_-_Portrait_of_a_Man_-_1956.134_-_Art_Institute_of_Chicago.jpg"),
    Work("Jean-Baptiste Oudry", "Still Life with Monkey, Fruits, and Flowers", "1724", "https://upload.wikimedia.org/wikipedia/commons/thumb/2/27/Jean-Baptiste_Oudry_-_Still_Life_with_Monkey%2C_Fruits%2C_and_Flowers_-_1977.486_-_Art_Institute_of_Chicago.jpg/1280px-Jean-Baptiste_Oudry_-_Still_Life_with_Monkey%2C_Fruits%2C_and_Flowers_-_1977.486_-_Art_Institute_of_Chicago.jpg"),
    Work("Constant Troyon", "A Clump of Trees", "c. 1860", "https://upload.wikimedia.org/wikipedia/commons/thumb/4/4f/Constant_Troyon_-_A_Clump_of_Trees_-_1894.1070_-_Art_Institute_of_Chicago.jpg/1280px-Constant_Troyon_-_A_Clump_of_Trees_-_1894.1070_-_Art_Institute_of_Chicago.jpg"),
    Work("Arthur Devis", "John Thomlinson and His Family", "1745", "https://upload.wikimedia.org/wikipedia/commons/thumb/3/32/Arthur_Devis_-_John_Thomlinson_and_His_Family_-_1956.130_-_Art_Institute_of_Chicago.jpg/1280px-Arthur_Devis_-_John_Thomlinson_and_His_Family_-_1956.130_-_Art_Institute_of_Chicago.jpg"),
    Work("John F. Francis", "Wine, Cheese, and Fruit", "1857", "https://upload.wikimedia.org/wikipedia/commons/thumb/0/05/John_F._Francis_-_Wine%2C_Cheese%2C_and_Fruit_-_1994.239_-_Art_Institute_of_Chicago.jpg/1280px-John_F._Francis_-_Wine%2C_Cheese%2C_and_Fruit_-_1994.239_-_Art_Institute_of_Chicago.jpg"),
    Work("Constant Troyon", "Pasture in Normandy", "1852", "https://upload.wikimedia.org/wikipedia/commons/thumb/2/21/Constant_Troyon_-_Pasture_in_Normandy_-_1894.1069_-_Art_Institute_of_Chicago.jpg/1280px-Constant_Troyon_-_Pasture_in_Normandy_-_1894.1069_-_Art_Institute_of_Chicago.jpg"),
    Work("Ary Scheffer", "Portrait of an Artist", "c. 1830", "https://upload.wikimedia.org/wikipedia/commons/thumb/f/f1/Ary_Scheffer_-_Portrait_of_an_Artist_-_1969.627_-_Art_Institute_of_Chicago.jpg/1280px-Ary_Scheffer_-_Portrait_of_an_Artist_-_1969.627_-_Art_Institute_of_Chicago.jpg"),
    Work("John Frederick Peto", "Lights of Other Days", "1906", "https://upload.wikimedia.org/wikipedia/commons/thumb/0/0f/John_Frederick_Peto_-_Lights_of_Other_Days_-_1956.125_-_Art_Institute_of_Chicago.jpg/1280px-John_Frederick_Peto_-_Lights_of_Other_Days_-_1956.125_-_Art_Institute_of_Chicago.jpg"),
    Work("Constant Troyon", "The Marsh", "c. 1840", "https://upload.wikimedia.org/wikipedia/commons/thumb/0/02/Constant_Troyon_-_The_Marsh_-_1996.649_-_Art_Institute_of_Chicago.jpg/1280px-Constant_Troyon_-_The_Marsh_-_1996.649_-_Art_Institute_of_Chicago.jpg"),
    Work("Baron Antoine Jean Gros", "Portrait of the Maistre Sisters", "1796", "https://upload.wikimedia.org/wikipedia/commons/thumb/e/ef/Baron_Antoine_Jean_Gros_-_Portrait_of_the_Maistre_Sisters_-_1990.110_-_Art_Institute_of_Chicago.jpg/1280px-Baron_Antoine_Jean_Gros_-_Portrait_of_the_Maistre_Sisters_-_1990.110_-_Art_Institute_of_Chicago.jpg"),
    Work("Louise Moillon", "Still Life with a Basket of Fruit and a Bunch of Asparagus", "1630", "https://upload.wikimedia.org/wikipedia/commons/thumb/c/cd/Louise_Moillon_-_Still_Life_with_a_Basket_of_Fruit_and_a_Bunch_of_Asparagus_-_1948.78_-_Art_Institute_of_Chicago.jpg/1280px-Louise_Moillon_-_Still_Life_with_a_Basket_of_Fruit_and_a_Bunch_of_Asparagus_-_1948.78_-_Art_Institute_of_Chicago.jpg"),
    Work("David Bates", "Autumn River Scene, The Brook", "1889", "https://upload.wikimedia.org/wikipedia/commons/thumb/2/2c/David_Bates_-_Autumn_River_Scene%2C_The_Brook_-_1986.1280_-_Art_Institute_of_Chicago.jpg/1280px-David_Bates_-_Autumn_River_Scene%2C_The_Brook_-_1986.1280_-_Art_Institute_of_Chicago.jpg"),
    Work("Baron François Pascal Simon Gérard", "Monsieur Tortoni", "c. 1820", "https://upload.wikimedia.org/wikipedia/commons/thumb/f/f2/Baron_Fran%C3%A7ois_Pascal_Simon_G%C3%A9rard_-_Monsieur_Tortoni_-_1961.886_-_Art_Institute_of_Chicago.jpg/1280px-Baron_Fran%C3%A7ois_Pascal_Simon_G%C3%A9rard_-_Monsieur_Tortoni_-_1961.886_-_Art_Institute_of_Chicago.jpg"),
    Work("Martin Johnson Heade", "Magnolias on Light Blue Velvet Cloth", "1885–95", "https://upload.wikimedia.org/wikipedia/commons/thumb/f/f6/Martin_Johnson_Heade_-_Magnolias_on_Light_Blue_Velvet_Cloth_-_1983.791_-_Art_Institute_of_Chicago.jpg/1280px-Martin_Johnson_Heade_-_Magnolias_on_Light_Blue_Velvet_Cloth_-_1983.791_-_Art_Institute_of_Chicago.jpg"),
    Work("Narcisse Virgile Diaz de la Peña", "Pond in the Woods", "1862", "https://upload.wikimedia.org/wikipedia/commons/thumb/0/0f/Narcisse_Virgile_Diaz_de_la_Pe%C3%B1a_-_Pond_in_the_Woods_-_1922.4455_-_Art_Institute_of_Chicago.jpg/1280px-Narcisse_Virgile_Diaz_de_la_Pe%C3%B1a_-_Pond_in_the_Woods_-_1922.4455_-_Art_Institute_of_Chicago.jpg"),
    Work("Benjamin West", "Portrait of a Man", "c. 1790", "https://upload.wikimedia.org/wikipedia/commons/thumb/5/55/Benjamin_West_-_Portrait_of_a_Man_-_1916.209_-_Art_Institute_of_Chicago.jpg/1280px-Benjamin_West_-_Portrait_of_a_Man_-_1916.209_-_Art_Institute_of_Chicago.jpg"),
    Work("Paul Cézanne", "The Plate of Apples", "c. 1877", "https://upload.wikimedia.org/wikipedia/commons/thumb/7/71/Paul_C%C3%A9zanne_-_The_Plate_of_Apples_-_1949.512_-_Art_Institute_of_Chicago.jpg/1280px-Paul_C%C3%A9zanne_-_The_Plate_of_Apples_-_1949.512_-_Art_Institute_of_Chicago.jpg"),
    Work("Eastman Johnson", "Husking Bee, Island of Nantucket", "1876", "https://upload.wikimedia.org/wikipedia/commons/thumb/4/4c/Eastman_Johnson_-_Husking_Bee%2C_Island_of_Nantucket_-_1922.444_-_Art_Institute_of_Chicago.jpg/1280px-Eastman_Johnson_-_Husking_Bee%2C_Island_of_Nantucket_-_1922.444_-_Art_Institute_of_Chicago.jpg"),
    Work("Arthur Devis", "Portrait of a Man", "1763", "https://upload.wikimedia.org/wikipedia/commons/thumb/a/a2/Arthur_Devis_-_Portrait_of_a_Man_-_1951.207_-_Art_Institute_of_Chicago.jpg/1280px-Arthur_Devis_-_Portrait_of_a_Man_-_1951.207_-_Art_Institute_of_Chicago.jpg"),
    Work("Pieter Claesz", "Still Life", "1625–30", "https://upload.wikimedia.org/wikipedia/commons/thumb/6/61/Pieter_Claesz_-_Still_Life_-_1935.300_-_Art_Institute_of_Chicago.jpg/1280px-Pieter_Claesz_-_Still_Life_-_1935.300_-_Art_Institute_of_Chicago.jpg"),
]
let themes = ["All works","Landscapes","Portraits","Still life"]
struct Hanging: Codable {
    var index = 0
    var theme = 0
    var hearts: [Int] = []
    var museum: [Int:Work]? = [:]
    var recent: [Int]? = []
    var start = 0.0

    static func restore(_ string:String?) -> Self {
        guard let string, var s = try? JSONDecoder().decode(Self.self, from: Data(string.utf8)),
              s.valid(s.index), themes.indices.contains(s.theme) else { return Self() }
        var seen = Set<Int>()
        s.hearts = s.hearts.filter { s.valid($0) && seen.insert($0).inserted }
        return s
    }
    func valid(_ id:Int) -> Bool {
        works.indices.contains(id) || (id < 0 && museum?[id] != nil)
    }
    func item(_ id:Int) -> Work {
        if works.indices.contains(id) { return works[id] }
        return museum?[id] ?? works[0]
    }
    mutating func record(_ id:Int, _ work:Work) {
        if id < 0 {
            var records = museum ?? [:]
            records[id] = work
            museum = records.filter { $0.key == id || hearts.contains($0.key) }
        }
        recent = Array(((recent ?? []) + [index]).suffix(100))
        index = id
    }
    var saved:String? { (try? JSONEncoder().encode(self)).map { String(decoding:$0,as:UTF8.self) } }
    mutating func toggle() {
        if hearts.contains(index) { hearts.removeAll { $0 == index } }
        else { hearts.append(index) }
    }
    func candidates(_ selected:Int) -> [Int] {
        let history = (recent ?? []) + [index]
        let options = works.indices.filter { $0 != index && (selected == 0 || $0%3 == selected-1) }
        return options.shuffled().sorted {
            (history.lastIndex(of:$0) ?? -1) < (history.lastIndex(of:$1) ?? -1)
        }
    }
    mutating func advance(_ steps:Int = 1) {
        let pool = works.indices.filter { theme == 0 || $0 % 3 == theme - 1 }
        let pos = pool.firstIndex(of:index) ?? -1
        index = pool[(pos + steps) % pool.count]
    }
    mutating func tick(_ now:Double) {
        guard start > 0, start <= now else { start = now; return }
        let count = floor((now-start)/10800)
        if count >= 1 {
            advance(Int(count.truncatingRemainder(dividingBy:Double(works.count))) + works.count)
            start += count * 10800
        }
    }
}

enum Museum {
    static let headers = ["AIC-User-Agent":"Canvas Drift/2.0 (public-domain desktop gallery)"]
    struct Page: Decodable {
        let data:[Record]
    }
    struct Record: Decodable {
        let id:Int
        let artist_title, title, date_display, image_id, artwork_type_title:String?
        let is_public_domain:Bool?
    }
    static func query(_ theme:Int, page:Int) -> String {
        let term = ["painting","landscape","portrait","still life"][theme]
        let params:[String:Any] = [
            "q":term, "page":page, "limit":50,
            "query":["bool":["filter":[["term":["is_public_domain":true]],["term":["artwork_type_id":1]]]]],
            "fields":["id","title","artist_title","date_display","image_id","artwork_type_title","is_public_domain"]
        ]
        let data = try? JSONSerialization.data(withJSONObject:params)
        let json = String(decoding:data ?? Data(),as:UTF8.self)
        return "https://api.artic.edu/api/v1/artworks/search?params=" + (json.addingPercentEncoding(withAllowedCharacters:.alphanumerics) ?? "")
    }
    static func parse(_ data:Data) -> [(Int,Work)] {
        guard let page = try? JSONDecoder().decode(Page.self,from:data) else { return [] }
        var seen = Set<Int>()
        return page.data.compactMap { r in
            guard r.id > 0, r.is_public_domain == true, r.artwork_type_title == "Painting",
                  let artist = r.artist_title, !artist.isEmpty, let title = r.title, !title.isEmpty,
                  let year = r.date_display, !year.isEmpty,
                  let image = r.image_id, UUID(uuidString:image) != nil,
                  seen.insert(r.id).inserted else { return nil }
            return (-r.id,Work(artist,title,year,"https://www.artic.edu/iiif/2/\(image)/full/1280,/0/default.jpg"))
        }
    }
}

final class Gallery: ObservableObject {
    static let shared = Gallery()
    static let sample = Gallery()
    @Published var state = Hanging()
    @Published var large: [Int:NSImage] = [:]
    @Published var failed = Set<Int>()
    @Published var ready = false
    @Published var busy = false
    var loading = false
    private var pools = [Int:[(Int,Work)]]()
    private var retryAfter = Date.distantPast
    let key = "drift-v1"
    private var writer:Task<Void,Never>?
    @MainActor func favourite() {
        let id = state.index
        state.toggle()
        save()
        guard !(0..<9).contains(id) else { return }
        let name = "thumb-\(id).jpg"
        if !state.hearts.contains(id) {
            Task { try? await DM.dataSet(name,nil) }
        } else if let image = large[id] {
            let scale = 320 / max(1,max(image.size.width,image.size.height))
            let size = CGSize(width:image.size.width*scale,height:image.size.height*scale)
            let thumb = NSImage(size:size)
            thumb.lockFocus()
            image.draw(in:CGRect(origin:.zero,size:size))
            thumb.unlockFocus()
            if let data = thumb.tiffRepresentation,
               let jpg = NSBitmapImageRep(data:data)?.representation(using:.jpeg,properties:[.compressionFactor:0.65]) {
                Task { try? await DM.dataSet(name,jpg) }
            }
        }
    }
    @MainActor func save() {
        let previous = writer
        let snapshot = state.saved
        writer = Task {
            await previous?.value
            if let snapshot { try? await DM.storageSet(key,snapshot) }
        }
    }
    @MainActor func refresh() async {
        guard !loading, !busy else { return }
        loading = true
        defer { loading = false }
        if !ready {
            state = Hanging.restore(try? await DM.storageGet(key))
            if state.index >= 9 || state.index < 0 {
                large[state.index] = await cached(state.index)
                if large[state.index] == nil { state.index = max(0,state.theme-1) }
            }
        }
        let old = state.start
        var next = state
        next.tick(Date().timeIntervalSince1970)
        state.start = next.start
        ready = true
        if old != state.start {
            save()
            pools.removeAll()
            if old > 0 && old < state.start {
                await change(theme:state.theme)
                return
            }
        }
        await detail(state.index)
    }

    @MainActor func choose(theme:Int? = nil, work:Int? = nil) {
        guard !busy else { return }
        Task { await change(theme:theme ?? state.theme, selected:work) }
    }
    @MainActor func change(theme:Int, selected:Int? = nil) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        if let selected {
            if large[selected] == nil, let data = try? await DM.dataGet("thumb-\(selected).jpg"),
               let thumb = NSImage(data:data) {
                large[selected] = thumb
                failed.insert(selected)
            }
            await detail(selected)
            if selected < 0 || selected >= 9 {
                guard large[selected] != nil else { return }
            }
            state.record(selected,state.item(selected))
            save()
            return
        }
        let recent = (state.recent ?? []) + [state.index]
        if Date() >= retryAfter {
            if pools[theme]?.isEmpty != false {
                let url = Museum.query(theme,page:Int.random(in:1...4))
                if let r = try? await DM.http(url,headers:Museum.headers), r.status == 200, !r.truncated {
                    pools[theme] = Museum.parse(r.body).shuffled()
                }
                if pools[theme]?.isEmpty != false { retryAfter = Date().addingTimeInterval(10800) }
            }
            while let (id,work) = pools[theme]?.popLast() {
                if recent.contains(id) || work.title == state.item(state.index).title { continue }
                if await fetch(id,work) {
                    state.theme = theme
                    state.record(id,work)
                    save()
                    return
                }
                retryAfter = Date().addingTimeInterval(10800)
                break
            }
        }
        let ordered = state.candidates(theme)
        var attempts = 0
        for id in ordered {
            if id >= 9 {
                if attempts >= 3 { continue }
                attempts += 1
                guard await fetch(id,works[id]) else { continue }
            }
            state.theme = theme
            state.record(id,works[id])
            save()
            if id < 9 { await detail(id) }
            return
        }
    }
    @MainActor func cached(_ id:Int) async -> NSImage? {
        guard let data = try? await DM.dataGet("painting-\(id).jpg") else { return nil }
        return NSImage(data:data)
    }
    @MainActor func detail(_ id:Int) async {
        if !(await fetch(id,state.item(id))) {
            failed.insert(id)
            if state.index == id { DM.retryRefresh("canvas-drift") }
        }
    }
    @MainActor func fetch(_ id:Int,_ work:Work) async -> Bool {
        if large[id] != nil && !failed.contains(id) { return true }
        if let image = await cached(id) {
            large[id] = image
        } else {
            let headers = id < 0 ? Museum.headers:[:]
            var response = try? await DM.http(work.url,headers:headers)
            if id < 0 && (response?.truncated == true || response?.status == 400) {
                let smaller = work.url.replacingOccurrences(of:"/1280,/",with:"/843,/")
                response = try? await DM.http(smaller,headers:headers)
            }
            guard let r = response, r.status == 200, !r.truncated,
                  let im = NSImage(data:r.body) else { return false }
            large[id] = im
            try? await DM.dataSet("painting-\(id).jpg",r.body)
            if let files = try? await DM.dataNames() {
                let images = files.filter { $0.hasPrefix("painting-") }
                let keep = Set(([id,state.index]+state.hearts.suffix(12)).map { "painting-\($0).jpg" })
                for file in images.filter({ !keep.contains($0) }).prefix(max(0,images.count-20)) {
                    try? await DM.dataSet(file,nil)
                }
            }
        }
        failed.remove(id)
        if large.count > 7 {
            large = large.filter { $0.key == state.index || $0.key == id }
        }
        return true
    }
}
