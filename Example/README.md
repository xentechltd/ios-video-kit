# VideoKit Sample App

SwiftUI demo app for exercising video conversion and presigned PUT upload.

## Run

1. Open `Example/VideoKitSample.xcodeproj` in Xcode.
2. Select the **VideoKitSample** scheme and an iOS simulator or device.
3. Press **Run** (⌘R).

The app depends on the local Swift package at the repository root (`..`).

## What it does

- Pick a video from the photo library (no extra permissions required on iOS 16+)
- Adjust conversion settings (resolution, fps, codec, portrait encoding)
- Convert with progress
- Upload the converted file to a presigned PUT URL

