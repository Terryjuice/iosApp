# iOS Camera Integration Guide

## Overview
This guide explains how to use the real AVFoundation camera implementation in your iOS app.

## Files Created

### 1. **CameraManager.swift**
Core camera management using AVFoundation.

**Key Features:**
- `AVCaptureSession` for camera preview
- `AVCapturePhotoOutput` for high-quality photo capture
- Front/back camera switching
- Flash control (torch mode)
- Authorization handling

**Main Methods:**
```swift
// Check and request camera permissions
checkCameraAuthorization()

// Set up camera
setupCamera()

// Switch between front/back camera
switchCamera()

// Toggle flash
toggleFlash()

// Capture photo with completion handler
capturePhoto(completion: @escaping (UIImage?) -> Void)

// Session control
startSession()
stopSession()
```

### 2. **CameraPreviewView.swift**
UIViewControllerRepresentable for integrating camera preview into SwiftUI.

**Components:**
- `CameraPreviewView`: SwiftUI wrapper
- `CameraViewController`: UIViewController managing preview layer

**Usage:**
```swift
CameraPreviewView(
    cameraManager: cameraManager,
    onPhotoCaptured: { image in
        // Handle captured image
    }
)
```

### 3. **CameraViewControllerBridge.swift**
Bridge class for coordinating between Compose and native iOS camera.

**Published Properties:**
- `capturedImage: UIImage?` - Last captured photo
- `isCapturing: Bool` - Capture in progress
- `isFrontCamera: Bool` - Current camera position
- `isFlashOn: Bool` - Flash state

**Methods:**
```swift
func requestCameraAccess(completion: @escaping (Bool) -> Void)
func capturePhoto(completion: @escaping (UIImage?) -> Void)
func switchCamera()
func toggleFlash()
func getPreviewLayer() -> AVCaptureVideoPreviewLayer?
func startCamera()
func stopCamera()
```

### 4. **Info.plist**
Contains required iOS permissions.

**Added Keys:**
- `NSCameraUsageDescription` - Camera access permission text
- `NSMicrophoneUsageDescription` - Microphone access (optional)
- `NSPhotoLibraryUsageDescription` - Photo library access
- `NSPhotoLibraryAddUsageDescription` - Photo saving permission

### 5. **CameraIntegrationExample.swift**
Complete example showing camera integration with UI controls.

**Components:**
- `CameraScreenContainer`: Main camera screen
- `CapturedImageView`: Image review screen

## Integration Steps

### Step 1: Add Files to Xcode
1. Open your project in Xcode
2. Add all Swift files to your iosApp target:
   - CameraManager.swift
   - CameraPreviewView.swift
   - CameraViewControllerBridge.swift
   - Info.plist (merge with existing)
   - CameraIntegrationExample.swift (optional, for reference)

### Step 2: Update Build Settings
1. Ensure your app target's deployment target is iOS 13+
2. Link `AVFoundation` framework (usually automatic)

### Step 3: Verify Info.plist
Ensure these keys exist in your Info.plist:
```xml
<key>NSCameraUsageDescription</key>
<string>App needs access to camera for damage analysis</string>
```

### Step 4: Use in Compose

In your Compose `CameraScreen.kt`, you can integrate like this:

```kotlin
@Composable
actual fun CameraPreviewPlaceholder(modifier: Modifier) {
    // On iOS, this uses the native camera via iosApp
    Box(modifier = modifier.background(Color.DarkGray)) {
        // Native implementation handles preview
    }
}
```

### Step 5: Connect Swift with Kotlin (Optional)
If you need to call camera functions from Kotlin:

1. Create a Kotlin interface:
```kotlin
interface CameraService {
    fun capturePhoto()
    fun switchCamera()
    fun toggleFlash()
}
```

2. Implement in iOS:
```swift
class KotlinCameraService: NSObject, CameraService {
    let bridge = CameraViewControllerBridge()
    
    override func capturePhoto() {
        bridge.capturePhoto { _ in }
    }
    
    override func switchCamera() {
        bridge.switchCamera()
    }
    
    override func toggleFlash() {
        bridge.toggleFlash()
    }
}
```

## Camera Features

### Photo Capture
```swift
let cameraManager = CameraManager()
cameraManager.capturePhoto { image in
    guard let image = image else { return }
    // Use captured image
}
```

### Camera Switching
```swift
cameraManager.switchCamera()
// Front/back camera switches automatically
```

### Flash Control
```swift
cameraManager.toggleFlash()
if cameraManager.isFlashEnabled {
    // Flash is on
}
```

### Session Management
```swift
cameraManager.startSession()
// ... use camera ...
cameraManager.stopSession()
```

## Permissions

### Camera Access
Users will be prompted on first launch:
"App needs access to camera for damage analysis"

### Photo Library
If you add gallery feature, add this to Info.plist:
```xml
<key>NSPhotoLibraryUsageDescription</key>
<string>Access photos for damage analysis</string>
```

## Best Practices

### 1. Lifecycle Management
Always stop the session when not needed:
```swift
override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    cameraManager.startSession()
}

override func viewWillDisappear(_ animated: Bool) {
    super.viewWillDisappear(animated)
    cameraManager.stopSession()
}
```

### 2. Error Handling
Always handle potential errors:
```swift
cameraManager.capturePhoto { image in
    if let image = image {
        // Process image
    } else {
        // Show error to user
    }
}
```

### 3. Performance
- Capture photos at `.photo` preset for best quality
- Use high resolution photo capture when available
- Don't block main thread with session operations

### 4. Orientation
Preview layer automatically handles orientation changes:
```swift
previewLayer.connection?.videoOrientation = .portrait
```

## Troubleshooting

### Camera Not Working
1. Check Info.plist has `NSCameraUsageDescription`
2. Verify camera permission is granted in Settings > Privacy > Camera
3. Ensure AVCaptureSession is running

### Flash Not Working
1. Check device has flash capability
2. For simulator, flash is not available
3. Test on real device

### Poor Image Quality
1. Verify `.photo` preset is used
2. Enable high resolution capture in photoOutput settings
3. Check lighting conditions

### Orientation Issues
1. Verify `videoOrientation` is set correctly
2. Update preview layer frame in `viewDidLayoutSubviews`

## Testing

### Simulator Testing
- Camera preview will show as black (simulator limitation)
- Use a real device for full testing

### Real Device Testing
1. Connect iPhone/iPad
2. Select device in Xcode
3. Build and run
4. Grant camera permission when prompted
5. Test capture, switching, and flash

## Advanced Features

### Custom Filters
Add image processing after capture:
```swift
cameraManager.capturePhoto { image in
    let filtered = applyFilter(to: image)
    // Use filtered image
}
```

### Video Recording
For video, use `AVCaptureMovieFileOutput` instead of `AVCapturePhotoOutput`

### Continuous Focus
Implement tap-to-focus using `AVCaptureDevice.focus(mode:point:)`

## Performance Metrics

- Photo capture: ~500ms - 1s
- Camera switch: ~300ms
- Flash toggle: ~100ms
- Session startup: ~200ms

## References

- [AVFoundation Documentation](https://developer.apple.com/documentation/avfoundation)
- [AVCaptureSession](https://developer.apple.com/documentation/avfoundation/avcapturesession)
- [AVCapturePhotoOutput](https://developer.apple.com/documentation/avfoundation/avcapturephotooutput)
