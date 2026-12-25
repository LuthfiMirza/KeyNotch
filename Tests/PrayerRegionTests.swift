import Foundation

@main
struct PrayerRegionTests {
    static func main() {
        let list = PrayerRegions.parseList(Data(#"""
            {"status":true,"data":[
            {"id":"1204","lokasi":"KAB. BOGOR"},{"id":"1222","lokasi":"KOTA BOGOR"},
            {"id":"1225","lokasi":"KOTA DEPOK"},{"id":"1301","lokasi":"KOTA JAKARTA"}]}
            """#.utf8))
        precondition(list.count == 4)
        precondition(PrayerRegions.parseList(Data("bukan json".utf8)).isEmpty)

        func id(_ q: String) -> String? { PrayerRegions.match(q, in: list)?.id }
        precondition(id("Depok") == "1225" && id("  kota depok ") == "1225")
        precondition(id("Depok City") == "1225", "nama dari geocoder bahasa Inggris")
        precondition(id("Kab. Bogor") == "1204" && id("Kabupaten Bogor") == "1204" && id("Bogor Regency") == "1204")
        precondition(id("Bogor") == "1222", "tanpa jenis: kota dulu")
        precondition(id("Jakarta") == "1301" && id("Jakarta Selatan") == "1301" && id("South Jakarta City") == "1301")
        precondition(id("Kabupaten Depok") == nil, "jenis yang salah tidak diganti diam-diam")
        precondition(id("Cibinong") == nil && id("") == nil)

        // Weather geocoding only knows the bare place name
        precondition(PrayerRegions.placeName("Kab. Bogor") == "Bogor")
        precondition(PrayerRegions.placeName("Kota Depok") == "Depok")
        precondition(PrayerRegions.placeName("Kabupaten Bandung Barat") == "Bandung Barat")
        precondition(PrayerRegions.placeName("Jakarta") == "Jakarta" && PrayerRegions.placeName("Kota") == "Kota")

        precondition(PrayerRegions.displayName(list[0]) == "Kab. Bogor")
        precondition(PrayerRegions.displayName(list[2]) == "Kota Depok")

        let ok = #"{"status":true,"data":{"jadwal":{"imsak":"04:05","subuh":"04:15","dzuhur":"11:56","ashar":"15:23","maghrib":"18:11","isya":"19:27"}}}"#
        let t = PrayerRegions.timings(fromSchedule: Data(ok.utf8))!
        precondition(t["Fajr"] == "04:15" && t["Dhuhr"] == "11:56" && t["Asr"] == "15:23")
        precondition(t["Maghrib"] == "18:11" && t["Isha"] == "19:27" && t["Imsak"] == "04:05")
        // A missing or broken time rejects the whole schedule, so the fallback is used
        precondition(PrayerRegions.timings(fromSchedule: Data(ok.replacingOccurrences(of: "18:11", with: "-").utf8)) == nil)
        precondition(PrayerRegions.timings(fromSchedule: Data(#"{"status":false}"#.utf8)) == nil)

        print("PrayerRegionTests passed")
    }
}
