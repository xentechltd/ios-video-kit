import SwiftUI

struct ConversionConfigSection: View {
    @Binding var config: ConversionConfigUIState
    let enabled: Bool

    @State private var customWidthText: String
    @State private var customHeightText: String

    init(config: Binding<ConversionConfigUIState>, enabled: Bool) {
        _config = config
        self.enabled = enabled
        _customWidthText = State(initialValue: String(config.wrappedValue.targetWidth))
        _customHeightText = State(initialValue: String(config.wrappedValue.targetHeight))
    }

    private var selectedPreset: ResolutionPreset {
        ResolutionPreset.resolve(width: config.targetWidth, height: config.targetHeight)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Conversion settings")
                .font(.headline)

            Text("Resolution")
                .font(.subheadline.weight(.semibold))

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                ForEach(ResolutionPreset.allCases) { preset in
                    Button {
                        guard enabled else { return }
                        if preset == .custom {
                            return
                        }
                        guard let width = preset.width, let height = preset.height else { return }
                        customWidthText = String(width)
                        customHeightText = String(height)
                        config.targetWidth = width
                        config.targetHeight = height
                    } label: {
                        Text(preset.label)
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(selectedPreset == preset ? Color.accentColor : Color(.systemGray5))
                            .foregroundStyle(selectedPreset == preset ? Color.white : Color.primary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(!enabled)
                }
            }

            if selectedPreset == .custom {
                TextField("Width", text: $customWidthText)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                    .disabled(!enabled)
                    .onChange(of: customWidthText) { value in
                        if let width = Int(value), width > 0 {
                            config.targetWidth = width
                        }
                    }

                TextField("Height", text: $customHeightText)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                    .disabled(!enabled)
                    .onChange(of: customHeightText) { value in
                        if let height = Int(value), height > 0 {
                            config.targetHeight = height
                        }
                    }
            } else {
                Text("Output size: \(config.targetWidth)×\(config.targetHeight)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text("Frame rate: \(formatFpsLabel(config.targetFps))")
                .font(.subheadline.weight(.semibold))

            Slider(
                value: Binding(
                    get: { Double(config.targetFps) },
                    set: { config.targetFps = Int($0.rounded()) }
                ),
                in: 0 ... 60,
                step: 1
            )
            .disabled(!enabled)

            Text("Video codec")
                .font(.subheadline.weight(.semibold))

            HStack(spacing: 8) {
                codecChip(title: "H.264", mimeType: MIME_H264)
                codecChip(title: "HEVC", mimeType: MIME_HEVC)
            }

            Divider()

            Toggle(isOn: $config.portraitEncodingEnabled) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Portrait encoding")
                        .font(.body)
                    Text("Write portrait videos with width < height and rotation 0")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .disabled(!enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func codecChip(title: String, mimeType: String) -> some View {
        Button {
            guard enabled else { return }
            config.videoMimeType = mimeType
        } label: {
            Text(title)
                .font(.subheadline)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(config.videoMimeType == mimeType ? Color.accentColor : Color(.systemGray5))
                .foregroundStyle(config.videoMimeType == mimeType ? Color.white : Color.primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}
