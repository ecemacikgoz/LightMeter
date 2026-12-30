import AVFoundation
import Combine

/// Arka kamerayı çalıştırır ve otomatik pozlama değerlerinden sahnenin EV100'ünü okur.
final class CameraMeter: ObservableObject {
    enum Status {
        case starting, running, denied, unavailable, demo
    }

    struct Reading {
        var iso: Double
        var shutter: Double
        var aperture: Double
        var offset: Double
    }

    @Published private(set) var status: Status = .starting
    /// Yumuşatılmış, kalibrasyon uygulanmamış EV100.
    @Published private(set) var rawEV: Double?
    @Published private(set) var reading: Reading?
    /// Kamera sınırına dayandı; ölçüm güvenilir değil.
    @Published private(set) var isAtLimit = false
    @Published var isLocked = false

    let session = AVCaptureSession()

    private let queue = DispatchQueue(label: "lightmeter.camera")
    /// Yalnızca `queue` üzerinde kullanılır; oturumun iki kez kurulmasını önler.
    private var configuredCamera: AVCaptureDevice?
    /// Yalnızca ana iş parçacığında kullanılır.
    private var device: AVCaptureDevice?
    private var timer: Timer?

    // MARK: Başlat / durdur

    func start() {
        #if targetEnvironment(simulator)
        status = .demo
        rawEV = 12
        #else
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.startSession()
                    } else {
                        self?.status = .denied
                    }
                }
            }
        default:
            status = .denied
        }
        #endif
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        queue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func startSession() {
        queue.async { [weak self] in
            guard let self else { return }
            let camera = self.configuredCamera ?? self.configureSession()
            self.configuredCamera = camera
            if camera != nil, !self.session.isRunning {
                self.session.startRunning()
            }
            DispatchQueue.main.async {
                guard let camera else {
                    self.status = .unavailable
                    return
                }
                self.device = camera
                self.status = .running
                self.startTimer()
            }
        }
    }

    private func configureSession() -> AVCaptureDevice? {
        guard
            let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let input = try? AVCaptureDeviceInput(device: camera),
            session.canAddInput(input)
        else { return nil }

        session.beginConfiguration()
        session.sessionPreset = .photo
        session.addInput(input)
        session.commitConfiguration()

        applyMeteringPoint(CGPoint(x: 0.5, y: 0.5), to: camera)
        return camera
    }

    // MARK: Ölçüm noktası

    /// Nokta, kameranın koordinat sistemindedir (0...1).
    func meter(at point: CGPoint) {
        isLocked = false
        guard let device else { return }
        queue.async { [weak self] in
            self?.applyMeteringPoint(point, to: device)
        }
    }

    func resetMeteringPoint() {
        meter(at: CGPoint(x: 0.5, y: 0.5))
    }

    private func applyMeteringPoint(_ point: CGPoint, to camera: AVCaptureDevice) {
        guard (try? camera.lockForConfiguration()) != nil else { return }
        defer { camera.unlockForConfiguration() }
        if camera.isExposurePointOfInterestSupported {
            camera.exposurePointOfInterest = point
        }
        if camera.isExposureModeSupported(.continuousAutoExposure) {
            camera.exposureMode = .continuousAutoExposure
        }
    }

    // MARK: Okuma

    private func startTimer() {
        timer?.invalidate()
        let newTimer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.sample()
        }
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    private func sample() {
        guard !isLocked, let device else { return }

        let shutter = device.exposureDuration.seconds
        let iso = Double(device.iso)
        let aperture = Double(device.lensAperture)
        let offset = Double(device.exposureTargetOffset)
        guard shutter.isFinite, shutter > 0, iso > 0, aperture > 0, offset.isFinite else { return }

        // offset: kameranın hedef pozlamadan sapması. Karanlıkta kamera sınırına
        // dayandığında negatif olur ve kalan farkı hesaba katmamızı sağlar.
        let ev = Exposure.ev100(aperture: aperture, shutter: shutter, iso: iso) + offset

        reading = Reading(iso: iso, shutter: shutter, aperture: aperture, offset: offset)
        isAtLimit = abs(offset) > 1.5 && !device.isAdjustingExposure

        if let previous = rawEV {
            // Büyük değişimde hızlı, küçük titremelerde yavaş tepki ver.
            let weight = abs(ev - previous) > 1 ? 0.6 : 0.2
            rawEV = previous + (ev - previous) * weight
        } else {
            rawEV = ev
        }
    }
}
