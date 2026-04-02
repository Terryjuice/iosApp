import Foundation
import AVFoundation
import UIKit

class CameraManager: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate {
    @Published var isAuthorized = false
    @Published var isCameraReady = false
    @Published var capturedImage: UIImage?
    @Published var cameraPosition: AVCaptureDevice.Position = .back
    @Published var isFlashEnabled = false
    
    private let captureSession = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let sessionQueue = DispatchQueue(label: "camera.session.queue")
    
    private var videoCaptureDevice: AVCaptureDevice?
    private var photoCompletion: ((UIImage?) -> Void)?
    
    override init() {
        super.init()
        checkCameraAuthorization()
    }
    
    // MARK: - Authorization
    
    private func checkCameraAuthorization() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            DispatchQueue.main.async {
                self.isAuthorized = true
            }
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
            DispatchQueue.main.async {
                self.isAuthorized = false
            }
        @unknown default:
            break
        }
    }
    
    // MARK: - Setup
    
    func setupCamera() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            
            self.captureSession.beginConfiguration()
            
            // Set session preset
            if self.captureSession.canSetSessionPreset(.photo) {
                self.captureSession.sessionPreset = .photo
            }
            
            // Configure camera input
            do {
                let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera,
                                                          for: .video,
                                                          position: .back)
                guard let videoDevice = videoDevice else {
                    print("No camera available")
                    return
                }
                
                let videoInput = try AVCaptureDeviceInput(device: videoDevice)
                
                if self.captureSession.canAddInput(videoInput) {
                    self.captureSession.addInput(videoInput)
                    self.videoCaptureDevice = videoDevice
                }
            } catch {
                print("Error setting up camera input: \(error)")
                return
            }
            
            // Configure photo output
            if self.captureSession.canAddOutput(self.photoOutput) {
                self.captureSession.addOutput(self.photoOutput)
                
                // Enable high resolution photo capture
                if self.photoOutput.availablePhotoCodecTypes.contains(.jpeg) {
                    self.photoOutput.availablePhotoCodecTypes.forEach { codecType in
                        if codecType == .jpeg {
                            let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: codecType])
                            settings.isHighResolutionPhotoEnabled = true
                            self.photoOutput.photoSettings = settings
                        }
                    }
                }
            }
            
            self.captureSession.commitConfiguration()
            
            // Start session
            if !self.captureSession.isRunning {
                self.captureSession.startRunning()
            }
            
            DispatchQueue.main.async {
                self.isCameraReady = true
            }
        }
    }
    
    // MARK: - Camera Controls
    
    func switchCamera() {
        let newPosition: AVCaptureDevice.Position = cameraPosition == .back ? .front : .back
        switchCamera(to: newPosition)
    }
    
    private func switchCamera(to position: AVCaptureDevice.Position) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            
            self.captureSession.beginConfiguration()
            defer { self.captureSession.commitConfiguration() }
            
            // Remove current input
            if let inputs = self.captureSession.inputs as? [AVCaptureDeviceInput] {
                for input in inputs {
                    self.captureSession.removeInput(input)
                }
            }
            
            // Add new input
            do {
                guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera,
                                                               for: .video,
                                                               position: position) else {
                    return
                }
                
                let videoInput = try AVCaptureDeviceInput(device: videoDevice)
                if self.captureSession.canAddInput(videoInput) {
                    self.captureSession.addInput(videoInput)
                    self.videoCaptureDevice = videoDevice
                    
                    DispatchQueue.main.async {
                        self.cameraPosition = position
                    }
                }
            } catch {
                print("Error switching camera: \(error)")
            }
        }
    }
    
    func toggleFlash() {
        guard let device = videoCaptureDevice else { return }
        
        if device.hasFlash {
            do {
                try device.lockForConfiguration()
                isFlashEnabled.toggle()
                device.torchMode = isFlashEnabled ? .on : .off
                device.unlockForConfiguration()
            } catch {
                print("Error toggling flash: \(error)")
            }
        }
    }
    
    // MARK: - Photo Capture
    
    func capturePhoto(completion: @escaping (UIImage?) -> Void) {
        guard isCameraReady else {
            completion(nil)
            return
        }
        
        photoCompletion = completion
        
        let settings = AVCapturePhotoSettings()
        settings.isHighResolutionPhotoEnabled = true
        
        // Configure flash
        if videoCaptureDevice?.hasFlash ?? false {
            settings.flashMode = isFlashEnabled ? .on : .off
        }
        
        photoOutput.capturePhoto(with: settings, delegate: self)
    }
    
    // MARK: - AVCapturePhotoCaptureDelegate
    
    func photoOutput(_ output: AVCapturePhotoOutput,
                    didFinishProcessingPhoto photo: AVCapturePhoto,
                    error: Error?) {
        guard error == nil else {
            print("Error capturing photo: \(error?.localizedDescription ?? "Unknown")")
            photoCompletion?(nil)
            return
        }
        
        guard let imageData = photo.fileDataRepresentation(),
              let image = UIImage(data: imageData) else {
            photoCompletion?(nil)
            return
        }
        
        DispatchQueue.main.async { [weak self] in
            self?.capturedImage = image
            self?.photoCompletion?(image)
            self?.photoCompletion = nil
        }
    }
    
    // MARK: - Session Management
    
    func startSession() {
        sessionQueue.async { [weak self] in
            if !(self?.captureSession.isRunning ?? false) {
                self?.captureSession.startRunning()
            }
        }
    }
    
    func stopSession() {
        sessionQueue.async { [weak self] in
            if self?.captureSession.isRunning ?? false {
                self?.captureSession.stopRunning()
            }
        }
    }
    
    deinit {
        stopSession()
    }
}
