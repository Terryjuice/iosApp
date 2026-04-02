import SwiftUI
import Combine

/// Bridge between Compose and native iOS camera
/// This handles the full lifecycle of camera operations
class CameraViewControllerBridge: NSObject, ObservableObject {
    @Published var capturedImage: UIImage?
    @Published var isCapturing: Bool = false
    @Published var isFrontCamera: Bool = false
    @Published var isFlashOn: Bool = false
    
    private let cameraManager = CameraManager()
    
    override init() {
        super.init()
        setupBindings()
    }
    
    private func setupBindings() {
        // Bind camera manager states to published properties
        cameraManager.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async {
                self?.objectWillChange.send()
            }
        }.store(in: &cancellables)
    }
    
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Camera Control Methods
    
    func requestCameraAccess(completion: @escaping (Bool) -> Void) {
        completion(cameraManager.isAuthorized)
    }
    
    func capturePhoto(completion: @escaping (UIImage?) -> Void) {
        isCapturing = true
        cameraManager.capturePhoto { [weak self] image in
            DispatchQueue.main.async {
                self?.capturedImage = image
                self?.isCapturing = false
                completion(image)
            }
        }
    }
    
    func switchCamera() {
        cameraManager.switchCamera()
        DispatchQueue.main.async {
            self.isFrontCamera = self.cameraManager.cameraPosition == .front
        }
    }
    
    func toggleFlash() {
        cameraManager.toggleFlash()
        DispatchQueue.main.async {
            self.isFlashOn = self.cameraManager.isFlashEnabled
        }
    }
    
    func getPreviewLayer() -> AVCaptureVideoPreviewLayer? {
        let layer = AVCaptureVideoPreviewLayer(session: cameraManager.captureSession)
        layer.videoGravity = .resizeAspectFill
        return layer
    }
    
    func startCamera() {
        cameraManager.startSession()
    }
    
    func stopCamera() {
        cameraManager.stopSession()
    }
}
