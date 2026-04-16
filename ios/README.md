# iOS Eggplant Detector

This is a native iOS version of the eggplant disease detector in Swift.

It uses:

- `AVFoundation` for the live camera
- `TensorFlowLiteSwift` for inference
- your bundled `model.tflite`
- your `labels.txt`

## Files you care about

- `EggplantDetector/MainViewController.swift`
- `EggplantDetector/TFLiteClassifier.swift`
- `EggplantDetector/CameraService.swift`

## Open on a Mac

This project was scaffolded on Windows, so it was not built here. To run it on iPhone or the iOS Simulator:

1. Install `xcodegen` if you do not already have it.
2. From the `ios` folder, run:

```bash
xcodegen generate
pod install
open EggplantDetector.xcworkspace
```

3. In Xcode, pick an iPhone or iOS simulator and run.

## Notes

- TensorFlow's iOS docs recommend adding the native Swift TensorFlow Lite library with CocoaPods and bundling the `.tflite` model in the app.
- This app assumes your model input is `224 x 224 x 3` float32 and your output is 6 class scores.
- If your training pipeline used different normalization, update `TFLiteClassifier.swift`.
