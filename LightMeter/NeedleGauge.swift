import SwiftUI

/// Eski pozometreler gibi ibreli EV göstergesi.
struct NeedleGauge: View {
    let ev: Double?

    static let range: ClosedRange<Double> = -4...20
    private static let sweep = 48.0
    private static let topInset: CGFloat = 12

    static func angle(for ev: Double) -> Double {
        let clamped = min(max(ev, range.lowerBound), range.upperBound)
        let fraction = (clamped - range.lowerBound) / (range.upperBound - range.lowerBound)
        return -sweep + fraction * 2 * sweep
    }

    /// Yayın merkezi görünümün altında kalır; `radius` merkezden uzaklıktır.
    static func point(angle: Double, inset: CGFloat, in size: CGSize) -> CGPoint {
        let arcRadius = size.width * 0.6
        let radians = angle * .pi / 180
        let radius = arcRadius - inset
        return CGPoint(
            x: size.width / 2 + radius * CGFloat(sin(radians)),
            y: topInset + arcRadius - radius * CGFloat(cos(radians))
        )
    }

    var body: some View {
        ZStack {
            Canvas { context, size in
                for value in Int(Self.range.lowerBound)...Int(Self.range.upperBound) {
                    let isMajor = value % 4 == 0
                    let angle = Self.angle(for: Double(value))
                    var tick = Path()
                    tick.move(to: Self.point(angle: angle, inset: 0, in: size))
                    tick.addLine(to: Self.point(angle: angle, inset: isMajor ? 14 : 8, in: size))
                    context.stroke(
                        tick,
                        with: .color(.white.opacity(isMajor ? 0.9 : 0.4)),
                        lineWidth: isMajor ? 2 : 1
                    )
                    if isMajor {
                        context.draw(
                            Text("\(value)")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.75)),
                            at: Self.point(angle: angle, inset: 26, in: size)
                        )
                    }
                }
            }

            Needle(angle: Self.angle(for: ev ?? Self.range.lowerBound))
                .stroke(Color.meterAccent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .opacity(ev == nil ? 0.3 : 1)
                .animation(.spring(duration: 0.35), value: ev)
        }
        .clipped()
        .accessibilityElement()
        .accessibilityLabel("Işık değeri")
        .accessibilityValue(ev.map { String(format: "EV %.1f", $0) } ?? "Ölçülüyor")
    }
}

private struct Needle: Shape {
    var angle: Double

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: NeedleGauge.point(angle: angle, inset: rect.width * 0.35, in: rect.size))
        path.addLine(to: NeedleGauge.point(angle: angle, inset: 2, in: rect.size))
        return path
    }
}

extension Color {
    static let meterAccent = Color(red: 1.0, green: 0.62, blue: 0.2)
    static let meterBackground = Color(red: 0.07, green: 0.07, blue: 0.08)
    static let meterPanel = Color(red: 0.13, green: 0.13, blue: 0.15)
}
