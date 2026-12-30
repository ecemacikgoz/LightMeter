import SwiftUI

struct SettingsView: View {
    @ObservedObject var meter: CameraMeter
    @Binding var calibration: Double
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Düzeltme")
                        Spacer()
                        Text(String(format: "%+.1f EV", calibration))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $calibration, in: -3...3, step: 0.1)
                    Button("Sıfırla") { calibration = 0 }
                        .disabled(calibration == 0)
                } header: {
                    Text("Kalibrasyon")
                } footer: {
                    Text("Fotoğraf makinen ve telefonunla aynı ışıkta, aynı düz ve tek renk yüzeyi kadrajı doldurarak ölç. ISO ve diyafram aynı olsun. Uygulama makineden daha uzun süre öneriyorsa düzeltmeyi artır, daha kısa öneriyorsa azalt. Bir duraklık fark 1 EV eder.")
                }

                if let reading = meter.reading {
                    Section("Telefon kamerasının okuduğu") {
                        row("ISO", String(format: "%.0f", reading.iso))
                        row("Enstantane", String(format: "1/%.0f sn", 1 / reading.shutter))
                        row("Diyafram", String(format: "f/%.2f", reading.aperture))
                        row("Hedeften sapma", String(format: "%+.2f EV", reading.offset))
                    }
                }
            }
            .navigationTitle("Ayarlar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Bitti") { dismiss() }
                }
            }
        }
        .tint(.meterAccent)
        .preferredColorScheme(.dark)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}
