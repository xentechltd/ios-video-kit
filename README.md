# VideoKit

iOS library for working with video, currently supports convertion and upload to the server.

## Requirements

- iOS 15.0+
- Xcode 15+

## Usage

Add the package in Xcode: **File → Add Package Dependencies…**

```
https://github.com/xentechltd/ios-video-kit
```

Or add to `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/xentechltd/ios-video-kit.git", from: "1.0.1"),
],
```

Convert a video:

```swift
import VideoKit

let result = await VideoKit().convert(
    inputURL: inputURL,
    outputPath: outputPath,
    config: .default,
    onProgress: { progress in /* 0.0–1.0 */ }
)
```

Upload a converted file to a presigned URL (S3-compatible storage):

```swift
import VideoKit

let result = await VideoKit().upload(
    filePath: outputPath,
    url: presignedPutUrl,
    config: UploadConfig(contentType: "video/mp4"),
    onProgress: { progress in /* 0.0–1.0 */ }
)
```

Convert and upload in one call (combined progress: 0–50% convert, 50–100% upload):

```swift
let result = await VideoKit().convertAndUpload(
    inputURL: inputURL,
    uploadURL: presignedPutUrl,
    conversionConfig: .default,
    uploadConfig: UploadConfig(contentType: "video/mp4"),
    onProgress: { progress in /* 0.0–1.0 */ }
)
```

`outputPath` is optional in `convertAndUpload`. When omitted, the file is written to the app caches directory as `converted_{original_name}` (e.g. `converted_holiday.mp4`).

## Sample app

Open `Example/VideoKitSample.xcodeproj` in Xcode and run the **VideoKitSample** scheme on a simulator or device.

The sample app lets you adjust conversion settings, convert a video, and upload it to a presigned PUT URL.

See [Example/README.md](Example/README.md) for details.

## License

Copyright 2026 Xentech

Licensed under the Apache License, Version 2.0. See [LICENSE](LICENSE) for details.
