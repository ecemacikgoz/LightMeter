import Foundation

/// Pozlama formülleri. EV100 = log2(N² / t) − log2(ISO / 100)
enum Exposure {
    static func ev100(aperture n: Double, shutter t: Double, iso: Double) -> Double {
        log2(n * n / t) - log2(iso / 100)
    }

    static func shutter(aperture n: Double, iso: Double, ev100: Double) -> Double {
        n * n / (pow(2, ev100) * iso / 100)
    }

    static func aperture(shutter t: Double, iso: Double, ev100: Double) -> Double {
        (t * pow(2, ev100) * iso / 100).squareRoot()
    }

    static func iso(aperture n: Double, shutter t: Double, ev100: Double) -> Double {
        100 * n * n / (t * pow(2, ev100))
    }
}

/// Makinede yazan etiket ile hesapta kullanılan gerçek değer.
/// Örnek: "1/125" etiketi aslında 1/128 saniyedir.
struct Stop {
    let label: String
    let value: Double
}

/// Üçte bir duraklık standart değer listeleri.
enum Scale {
    static let apertures: [Stop] = [
        "1.0", "1.1", "1.2", "1.4", "1.6", "1.8", "2", "2.2", "2.5", "2.8", "3.2", "3.5",
        "4", "4.5", "5", "5.6", "6.3", "7.1", "8", "9", "10", "11", "13", "14",
        "16", "18", "20", "22", "25", "29", "32"
    ].enumerated().map { i, label in
        Stop(label: "f/" + label, value: pow(2, Double(i) / 6))
    }

    static let shutters: [Stop] = [
        "1/8000", "1/6400", "1/5000", "1/4000", "1/3200", "1/2500", "1/2000", "1/1600", "1/1250",
        "1/1000", "1/800", "1/640", "1/500", "1/400", "1/320", "1/250", "1/200", "1/160",
        "1/125", "1/100", "1/80", "1/60", "1/50", "1/40", "1/30", "1/25", "1/20",
        "1/15", "1/13", "1/10", "1/8", "1/6", "1/5", "1/4", "0.3 sn", "0.4 sn",
        "0.5 sn", "0.6 sn", "0.8 sn", "1 sn", "1.3 sn", "1.6 sn", "2 sn", "2.5 sn", "3.2 sn",
        "4 sn", "5 sn", "6 sn", "8 sn", "10 sn", "13 sn", "15 sn", "20 sn", "25 sn", "30 sn"
    ].enumerated().map { i, label in
        Stop(label: label, value: pow(2, Double(i) / 3 - 13))
    }

    static let isos: [Stop] = [
        "25", "32", "40", "50", "64", "80", "100", "125", "160", "200", "250", "320",
        "400", "500", "640", "800", "1000", "1250", "1600", "2000", "2500", "3200",
        "4000", "5000", "6400", "8000", "10000", "12800"
    ].enumerated().map { i, label in
        Stop(label: label, value: 100 * pow(2, Double(i) / 3 - 2))
    }

    /// Listedeki en yakın değer. Karşılaştırma durak (log2) cinsinden yapılır.
    static func nearest(to value: Double, in scale: [Stop]) -> Stop {
        scale.min { abs(log2($0.value / value)) < abs(log2($1.value / value)) }!
    }

    /// Değer listenin iki ucunun dışında mı?
    static func isOutOfRange(_ value: Double, in scale: [Stop]) -> Bool {
        let margin = pow(2, 1.0 / 3)
        return value < scale.first!.value / margin || value > scale.last!.value * margin
    }

    /// 30 saniyeden uzun pozlamalar için okunur süre.
    static func longDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds < 86_400 else { return "—" }
        let total = Int(seconds.rounded())
        if total < 60 { return "\(total) sn" }
        if total < 3600 { return "\(total / 60) dk \(total % 60) sn" }
        return "\(total / 3600) sa \(total % 3600 / 60) dk"
    }
}
