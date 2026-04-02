import SwiftUI

/**
 * Example showing how to integrate the camera system with Compose Multiplatform
 * This demonstrates the full flow of camera operations
 */

/// Container view that combines Swift camera UI with Compose
struct CameraScreenContainer: View {
    @StateObject private var cameraManager = CameraManager()
    @StateObject private var bridge = CameraViewControllerBridge()
    @State private var showCapturedImage = false
    
    var body: some View {
        ZStack {
            // Camera preview
            CameraPreviewView(cameraManager: cameraManager) { image in
                showCapturedImage = true
            }
            .ignoresSafeArea()
            
            // Overlay controls (can be replaced by Compose)
            VStack {
                // Top bar
                HStack {
                    Text("Анализ повреждений")
                        .font(.headline)
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    // Flash button
                    Button(action: bridge.toggleFlash) {
                        Image(systemName: bridge.isFlashOn ? "bolt.fill" : "bolt.slash")
                            .foregroundColor(bridge.isFlashOn ? .yellow : .white)
                    }
                    .padding()
                }
                .background(Color.black.opacity(0.5))
                
                Spacer()
                
                // Bottom controls
                HStack(spacing: 40) {
                    // Gallery button
                    Button(action: {}) {
                        Image(systemName: "photo.on.rectangle")
                            .font(.system(size: 28))
                            .foregroundColor(.white)
                    }
                    
                    // Capture button
                    Button(action: {
                        bridge.capturePhoto { _ in }
                    }) {
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 70, height: 70)
                            .overlay(
                                Image(systemName: "camera.fill")
                                    .font(.system(size: 28))
                                    .foregroundColor(.white)
                            )
                    }
                    
                    // Camera switch button
                    Button(action: bridge.switchCamera) {
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.system(size: 28))
                            .foregroundColor(.white)
                    }
                }
                .padding()
                .background(Color.black.opacity(0.7))
            }
        }
        .onAppear {
            bridge.startCamera()
        }
        .onDisappear {
            bridge.stopCamera()
        }
        .sheet(isPresented: $showCapturedImage) {
            if let image = cameraManager.capturedImage {
                CapturedImageView(image: image)
            }
        }
    }
}

/// Shows the captured image with analysis options
struct CapturedImageView: View {
    let image: UIImage
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Button("Отмена") {
                    dismiss()
                }
                
                Spacer()
                
                Text("Фотография")
                    .font(.headline)
                
                Spacer()
                
                Button("Использовать") {
                    // Send to analysis
                    dismiss()
                }
                .foregroundColor(.blue)
            }
            .padding()
            
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .padding()
            
            Spacer()
        }
        .background(Color(.systemBackground))
    }
}

#Preview {
    CameraScreenContainer()
}
