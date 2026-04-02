import Foundation
import AVFoundation
import UIKit

class CameraManager: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate {

    // MARK: - Published State
    @Published var isAuthorized = false
    @Published var isCameraReady = false
    @Published var capturedImage: UIImage?
    @Published var cameraPosition: AVCaptureDevice.Position = .back
    @Published var isFlashEnabled = false

    // MARK: - Internal (accessible for CameraPreviewView)
    let captureSession = AVCaptureSession()

    // MARK: - Private
    private let photoOutput = AVCapturePhotoOutput()
    private let sessionQueue = DispatchQueue(label: "com.cardamageai.camera.session", qos: .userInitiated)
    private var videoCaptureDevice: AVCaptureDevice?
    private var photoCompletion: ((UIImage?) -> Void)?
    private var isSessionConfigured = false

    override init() {
        super.init()
        checkCameraAuthorization()
    }

    // MARK: - Authorization

    private func checkCameraAuthorization() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            DispatchQueue.main.async { self.isAuthorized = true }
            setupCamera()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.isAuthorized = granted
                    if granted {
                        self?.setupCamera()
                    }
                }
            }
        case .denied, .restricted:
            DispatchQueue.main.async { self.isAuthorized = false }
        @unknown default:
            break
        }
    }

    // MARK: - Setup

    func setupCamera() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.configureSession()
        }
    }

    private func configureSession() {
        // Убедимся что работаем на sessionQueue
        captureSession.beginConfiguration()

        if captureSession.canSetSessionPreset(.photo) {
            captureSession.sessionPreset = .photo
        }

        // Найти устройство камеры
        let deviceTypes: [AVCaptureDevice.DeviceType] = [
            .builtInWideAngleCamera,
            .builtInDualCamera,
            .builtInTrueDepthCamera
        ]

        let discoverySession = AVCaptureDevice.DiscoverySession(
            deviceTypes: deviceTypes,
            mediaType: .video,
            position: cameraPosition
        )

        guard let device = discoverySession.devices.first else {
            captureSession.commitConfiguration()
            print("⚠️ CameraManager: Камера недоступна (симулятор или нет разрешения)")
            // В симуляторе — разрешаем UI продолжить без реальной камеры
            #if targetEnvironment(simulator)
            DispatchQueue.main.async { self.isCameraReady = true }
            #endif
            return
        }

        // Добавить input
        do {
            let input = try AVCaptureDeviceInput(device: device)
            if captureSession.canAddInput(input) {
                captureSession.addInput(input)
                videoCaptureDevice = device
            }
        } catch {
            captureSession.commitConfiguration()
            print("❌ CameraManager: Ошибка input: \(error)")
            return
        }

        // Добавить output
        if captureSession.canAddOutput(photoOutput) {
            captureSession.addOutput(photoOutput)
        }

        captureSession.commitConfiguration()
        isSessionConfigured = true

        // Стартовать сессию только если есть реальные inputs
        if !captureSession.inputs.isEmpty {
            captureSession.startRunning()
        }

        DispatchQueue.main.async { self.isCameraReady = true }
    }

    // MARK: - Session Lifecycle

    func startSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            guard !self.captureSession.isRunning else { return }
            // Запускаем только если сессия реально настроена с inputs
            guard !self.captureSession.inputs.isEmpty else {
                print("⚠️ CameraManager: startSession пропущен — нет inputs")
                return
            }
            self.captureSession.startRunning()
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self = self, self.captureSession.isRunning else { return }
            self.captureSession.stopRunning()
        }
    }

    // MARK: - Camera Controls

    func switchCamera() {
        let newPosition: AVCaptureDevice.Position = cameraPosition == .back ? .front : .back

        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            self.captureSession.beginConfiguration()
            defer { self.captureSession.commitConfiguration() }

            self.captureSession.inputs
                .compactMap { $0 as? AVCaptureDeviceInput }
                .forEach { self.captureSession.removeInput($0) }

            let deviceTypes: [AVCaptureDevice.DeviceType] = [
                .builtInWideAngleCamera,
                .builtInTrueDepthCamera
            ]
            let discovery = AVCaptureDevice.DiscoverySession(
                deviceTypes: deviceTypes,
                mediaType: .video,
                position: newPosition
            )

            guard let device = discovery.devices.first else { return }

            do {
                let input = try AVCaptureDeviceInput(device: device)
                if self.captureSession.canAddInput(input) {
                    self.captureSession.addInput(input)
                    self.videoCaptureDevice = device
                    DispatchQueue.main.async { self.cameraPosition = newPosition }
                }
            } catch {
                print("❌ CameraManager: switchCamera error: \(error)")
            }
        }
    }

    func toggleFlash() {
        guard let device = videoCaptureDevice, device.hasFlash else { return }
        do {
            try device.lockForConfiguration()
            isFlashEnabled.toggle()
            device.torchMode = isFlashEnabled ? .on : .off
            device.unlockForConfiguration()
        } catch {
            print("❌ CameraManager: Flash error: \(error)")
        }
    }

    // MARK: - Photo Capture

    func capturePhoto(completion: @escaping (UIImage?) -> Void) {
        guard isCameraReady else {
            completion(nil)
            return
        }
        photoCompletion = completion

        #if targetEnvironment(simulator)
        // В симуляторе — создаём тестовое изображение
        let mockImage = createMockImage()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.capturedImage = mockImage
            completion(mockImage)
            self?.photoCompletion = nil
        }
        return
        #endif

        let settings = AVCapturePhotoSettings()
        if let device = videoCaptureDevice, device.hasFlash {
            settings.flashMode = isFlashEnabled ? .on : .off
        }
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    #if targetEnvironment(simulator)
    private func createMockImage() -> UIImage {
        let size = CGSize(width: 1080, height: 1920)
        UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
        defer { UIGraphicsEndImageContext() }
        UIColor.darkGray.setFill()
        UIRectFill(CGRect(origin: .zero, size: size))
        let text = "📷 Simulator\nCamera Mock" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.white,
            .font: UIFont.systemFont(ofSize: 60, weight: .bold)
        ]
        let textSize = text.size(withAttributes: attrs)
        let rect = CGRect(
            x: (size.width - textSize.width) / 2,
            y: (size.height - textSize.height) / 2,
            width: textSize.width,
            height: textSize.height
        )
        text.draw(in: rect, withAttributes: attrs)
        return UIGraphicsGetImageFromCurrentImageContext() ?? UIImage()
    }
    #endif

    // MARK: - AVCapturePhotoCaptureDelegate

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        if let error = error {
            print("❌ CameraManager: Photo capture error: \(error)")
            photoCompletion?(nil)
            return
        }
        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            photoCompletion?(nil)
            return
        }
        DispatchQueue.main.async { [weak self] in
            self?.capturedImage = image
            self?.photoCompletion?(image)
            self?.photoCompletion = nil
        }
    }

    deinit {
        if captureSession.isRunning {
            captureSession.stopRunning()
        }
    }
}
