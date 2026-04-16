# Eggplant Detector in Kotlin

This is a small Android app in Kotlin that does live camera classification with TensorFlow Lite, similar to the short you linked.

## What is included

- CameraX live preview
- Frame-by-frame TensorFlow Lite inference
- Your class labels:
  - `healthy`
  - `leaf_spot`
  - `mosaic`
  - `pest`
  - `white_mold`
  - `wilt`

## Important model note

Your workspace currently contains `eggplant_model.h5`, not a `.tflite` file.

If you already have the `.tflite`, copy it to:

`app/src/main/assets/model.tflite`

If not, convert the Keras model first:

```powershell
python convert_to_tflite.py
```

Then move the generated file to:

`app/src/main/assets/model.tflite`

## Open in Android Studio

Open this folder as an Android project and let Gradle sync.

## If predictions look wrong

The app currently assumes:

- input shape is `[1, height, width, 3]`
- RGB input
- float models expect values normalized to `0..1`
- output is one score per label

If your model was trained with a different preprocessing pipeline, adjust `TFLiteImageClassifier.kt`.
