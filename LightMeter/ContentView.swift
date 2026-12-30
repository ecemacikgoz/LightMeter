import SwiftUI
import UIKit

/// Hangi değerin uygulama tarafından hesaplanacağı.
enum SolveFor: String {
    case iso, aperture, shutter
}

struct ContentView: View {
    @StateObject private var meter = CameraMeter()
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("solveFor") private var solveFor: SolveFor = .shutter
    @AppStorage("isoIndex") private var isoIndex = 12          // ISO 400
    @AppStorage("apertureIndex") private var apertureIndex = 18 // f/8
    @AppStorage("shutterIndex") private var shutterIndex = 18   // 1/125
    @AppStorage("compensationThirds") private var compensationThirds = 0
    @AppStorage("calibration") private var calibration = 0.0

    @State private var spot: CGPoint?
    @State private var showSettings = false

    // MARK: Hesap

    /// Kalibrasyon uygulanmış sahne ışığı.
    private var sceneEV: Double? {
        meter.rawEV.map { $0 + calibration }
    }

    /// Telafi artı ise daha çok ışık istenir, yani hedef EV düşer.
    private var targetEV: Double? {
        sceneEV.map { $0 - Double(compensationThirds) / 3 }
    }

    private var solvedValue: Double? {
        guard let ev = targetEV else { return nil }
        let iso = Scale.isos[isoIndex].value
        let aperture = Scale.apertures[apertureIndex].value
        let shutter = Scale.shutters[shutterIndex].value
        switch solveFor {
        case .shutter: return Exposure.shutter(aperture: aperture, iso: iso, ev100: ev)
        case .aperture: return Exposure.aperture(shutter: shutter, iso: iso, ev100: ev)
        case .iso: return Exposure.iso(aperture: aperture, shutter: shutter, ev100: ev)
        }
    }

    private var solvedScale: [Stop] {
        switch solveFor {
        case .shutter: return Scale.shutters
        case .aperture: return Scale.apertures
        case .iso: return Scale.isos
        }
    }

    private var solvedLabel: String {
        guard let value = solvedValue else { return "—" }
        if Scale.isOutOfRange(value, in: solvedScale) {
            if solveFor == .shutter, value > 30 { return Scale.longDuration(value) }
            return value < solvedScale[0].value ? "çok düşük" : "çok yüksek"
        }
        return Scale.nearest(to: value, in: solvedScale).label
    }

    private var hint: String? {
        if meter.isAtLimit { return "Kamera sınırında: ölçüm yaklaşık" }
        if let value = solvedValue, Scale.isOutOfRange(value, in: solvedScale) {
            return solveFor == .shutter && value > 30
                ? "Filmde uzun pozlama düzeltmesi gerekebilir"
                : "Bu ayarlarla doğru pozlama yok, diğer değerleri değiştir"
        }
        let shutter = solveFor == .shutter ? solvedValue : Scale.shutters[shutterIndex].value
        if let shutter, shutter > 1.0 / 40 { return "Elde titreme riski: tripod kullan" }
        return nil
    }

    // MARK: Görünüm

    var body: some View {
        VStack(spacing: 14) {
            preview
            readout
            NeedleGauge(ev: sceneEV)
                .frame(height: 135)
                .frame(maxWidth: 400)
            columns
            compensationRow
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background(Color.meterBackground.ignoresSafeArea())
        .tint(.meterAccent)
        .onChange(of: scenePhase, initial: true) { _, phase in
            switch phase {
            case .active: meter.start()
            case .background: meter.stop()
            default: break
            }
        }
        .sensoryFeedback(.impact, trigger: meter.isLocked)
        .sheet(isPresented: $showSettings) {
            SettingsView(meter: meter, calibration: $calibration)
        }
    }

    private var preview: some View {
        ZStack {
            CameraPreview(session: meter.session) { devicePoint, viewPoint in
                meter.meter(at: devicePoint)
                spot = viewPoint
            }

            if let spot {
                Circle()
                    .stroke(Color.meterAccent, lineWidth: 2)
                    .frame(width: 44, height: 44)
                    .position(spot)
                    .allowsHitTesting(false)
            }

            statusMessage
        }
        .overlay(alignment: .topTrailing) {
            Button { showSettings = true } label: {
                Image(systemName: "slider.horizontal.3")
                    .padding(12)
                    .background(.black.opacity(0.5), in: Circle())
            }
            .accessibilityLabel("Ayarlar")
            .padding(10)
        }
        .overlay(alignment: .bottomLeading) {
            if spot != nil {
                Button("Genel ölçüme dön") {
                    spot = nil
                    meter.resetMeteringPoint()
                }
                .font(.footnote.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.black.opacity(0.5), in: Capsule())
                .padding(10)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .frame(maxHeight: .infinity)
    }

    @ViewBuilder
    private var statusMessage: some View {
        switch meter.status {
        case .denied:
            VStack(spacing: 12) {
                Text("Ölçüm için kamera izni gerekiyor.")
                Button("Ayarları aç") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        case .unavailable:
            Text("Arka kamera açılamadı.")
        case .demo:
            Text("Simülatörde kamera yok.\nÖrnek değer: EV 12")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        case .starting, .running:
            EmptyView()
        }
    }

    private var readout: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(sceneEV.map { String(format: "EV %.1f", $0) } ?? "EV —")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(hint ?? "ISO 100'e göre ışık değeri")
                    .font(.footnote)
                    .foregroundStyle(hint == nil ? Color.secondary : Color.meterAccent)
                    .lineLimit(2)
            }
            Spacer()
            Button {
                meter.isLocked.toggle()
            } label: {
                Label(meter.isLocked ? "Kilitli" : "Kilitle",
                      systemImage: meter.isLocked ? "lock.fill" : "lock.open")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(meter.isLocked ? Color.meterAccent : Color.meterPanel, in: Capsule())
                    .foregroundStyle(meter.isLocked ? Color.black : Color.white)
            }
        }
    }

    private var columns: some View {
        HStack(spacing: 10) {
            StopColumn(title: "ISO", scale: Scale.isos, index: $isoIndex,
                       solvedLabel: solveFor == .iso ? solvedLabel : nil) { solve(.iso) }
            StopColumn(title: "Diyafram", scale: Scale.apertures, index: $apertureIndex,
                       solvedLabel: solveFor == .aperture ? solvedLabel : nil) { solve(.aperture) }
            StopColumn(title: "Enstantane", scale: Scale.shutters, index: $shutterIndex,
                       solvedLabel: solveFor == .shutter ? solvedLabel : nil) { solve(.shutter) }
        }
        .frame(height: 150)
    }

    /// Mod değişirken, son hesaplanan değeri eski sütunda seçili bırakır.
    private func solve(_ new: SolveFor) {
        guard new != solveFor else { return }
        if let value = solvedValue {
            let label = Scale.nearest(to: value, in: solvedScale).label
            if let index = solvedScale.firstIndex(where: { $0.label == label }) {
                switch solveFor {
                case .iso: isoIndex = index
                case .aperture: apertureIndex = index
                case .shutter: shutterIndex = index
                }
            }
        }
        solveFor = new
    }

    private var compensationLabel: String {
        compensationThirds == 0 ? "0" : String(format: "%+.1f", Double(compensationThirds) / 3)
    }

    private var compensationRow: some View {
        Stepper(value: $compensationThirds, in: -9...9) {
            HStack {
                Text("Pozlama telafisi")
                Spacer()
                Text(compensationLabel)
                    .monospacedDigit()
                    .foregroundStyle(compensationThirds == 0 ? Color.secondary : Color.meterAccent)
            }
            .font(.subheadline)
        }
    }
}

/// Tek bir değer sütunu: ya tekerlekle seçilir ya da hesaplanan sonucu gösterir.
private struct StopColumn: View {
    let title: String
    let scale: [Stop]
    @Binding var index: Int
    let solvedLabel: String?
    let onSolve: () -> Void

    private var isSolved: Bool { solvedLabel != nil }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onSolve) {
                HStack(spacing: 4) {
                    Text(title)
                    if isSolved { Image(systemName: "function") }
                }
                .font(.footnote.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 40)
                .contentShape(Rectangle())
            }
            .foregroundStyle(isSolved ? Color.black.opacity(0.7) : Color.meterAccent)
            .accessibilityHint("Bu değeri uygulama hesaplasın")

            if let solvedLabel {
                Text(solvedLabel)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Picker(title, selection: $index) {
                    ForEach(scale.indices, id: \.self) { i in
                        Text(scale[i].label).tag(i)
                    }
                }
                .pickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
        }
        .background(isSolved ? Color.meterAccent : Color.meterPanel)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
