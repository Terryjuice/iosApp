import SwiftUI
import AVFoundation

struct CameraPreviewView: UIViewControllerRepresentable {
    @ObservedObject var cameraManager: CameraManager
    var onPhotoCaptured: (UIImage) -> Void
    
    func makeUIViewController(context: Context) -> CameraViewController {
        let controller = CameraViewController()
        controller.cameraManager = cameraManager
        controller.onPhotoCaptured = onPhotoCaptured
        return controller
    }
    
    func updateUIViewController(_ uiViewController: CameraViewController, context: Context) {
        // Update UI when needed
    }
}

class CameraViewController: UIViewController {
    var cameraManager: CameraManager?
    var onPhotoCaptured: ((UIImage) -> Void)?
    
    private let previewLayer = AVCaptureVideoPreviewLayer()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupPreview()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        cameraManager?.startSession()
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        cameraManager?.stopSession()
    }
    
    private func setupPreview() {
        guard let cameraManager = cameraManager else { return }
        
        view.layer.addSublayer(previewLayer)
        previewLayer.session = cameraManager.captureSession
        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.connection?.videoOrientation = .portrait
    }
    
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer.frame = view.bounds
        previewLayer.connection?.videoOrientation = interfaceOrientationToVideoOrientation(
            UIApplication.shared.connectedScenes.first as? UIWindowScene
        )
    }
    
    private func interfaceOrientationToVideoOrientation(_ windowScene: UIWindowScene?) -> AVCaptureVideoOrientation {
        switch windowScene?.windows.first?.windowScene?.interfaceOrientation ?? .portrait {
        case .portrait:
            return .portrait
        case .portraitUpsideDown:
            return .portraitUpsideDown
        case .landscapeLeft:
            return .landscapeLeft
        case .landscapeRight:
            return .landscapeRight
        case .unknown:
            return .portrait
        @unknown default:
            return .portrait
        }
    }
}
