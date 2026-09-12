Pod::Spec.new do |spec|
  spec.name             = "VideoKit"
  spec.version          = "1.0.2"
  spec.summary          = "Convert videos to target parameters and upload them to a server."
  spec.description      = <<-DESC
    VideoKit is a Swift library for iOS that converts local video files
    to configurable output parameters and uploads them to a remote endpoint.
  DESC
  spec.homepage         = "https://github.com/xentechltd/ios-video-kit"
  spec.license          = { :type => "Apache License, Version 2.0", :file => "LICENSE" }
  spec.author           = { "Xentech" => "https://github.com/xentechltd" }
  spec.source           = { :git => "https://github.com/xentechltd/ios-video-kit.git", :tag => spec.version.to_s }

  spec.ios.deployment_target = "15.0"
  spec.swift_version = "5.9"

  spec.source_files = "Sources/VideoKit/**/*.swift"
  spec.frameworks = "AVFoundation"
end
