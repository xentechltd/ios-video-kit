import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VideoKit

struct ContentView: View {
    @State private var selectedVideoURL: URL?
    @State private var selectedVideoName = ""

    @State private var conversionConfig = ConversionConfigUIState()
    @State private var isConverting = false
    @State private var conversionProgress: Float = 0
    @State private var conversionStatus: String?

    @State private var lastOutputFile: URL?

    @State private var uploadURL = ""
    @State private var isUploading = false
    @State private var uploadProgress: Float = 0
    @State private var uploadStatus: String?

    @State private var selectedPickerItem: PhotosPickerItem?
    @State private var isLoadingPickerItem = false
    @State private var alertMessage: String?

    private var isBusy: Bool { isConverting || isUploading || isLoadingPickerItem }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .center, spacing: 16) {
                    Text("Convert and upload with VideoKit")
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)

                    ConversionConfigSection(config: $conversionConfig, enabled: !isBusy)

                    PhotosPicker(
                        selection: $selectedPickerItem,
                        matching: .videos,
                        photoLibrary: .shared()
                    ) {
                        Text("Pick video")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isBusy)

                    if isLoadingPickerItem {
                        ProgressView("Loading video…")
                    }

                    if let selectedVideoURL {
                        Text("Selected: \(selectedVideoName.isEmpty ? selectedVideoURL.lastPathComponent : selectedVideoName)")
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if isConverting {
                            ProgressView(value: Double(conversionProgress))
                            Text("Converting… \(Int(conversionProgress * 100))%")
                                .font(.caption)
                        } else {
                            Button("Convert", action: convertSelectedVideo)
                                .buttonStyle(.borderedProminent)
                                .frame(maxWidth: .infinity)
                                .disabled(isBusy)
                        }
                    }

                    if let conversionStatus {
                        Text(conversionStatus)
                            .font(.body)
                            .foregroundStyle(.tint)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    UploadSection(
                        uploadURL: $uploadURL,
                        lastOutputFile: lastOutputFile,
                        isUploading: isUploading,
                        uploadProgress: uploadProgress,
                        uploadStatus: uploadStatus,
                        onUploadClick: uploadConvertedVideo,
                        enabled: !isBusy
                    )
                }
                .padding(16)
            }
            .navigationTitle("VideoKit Sample")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: selectedPickerItem) { newItem in
                guard let newItem else { return }
                Task { await loadSelectedVideo(from: newItem) }
            }
            .alert("VideoKit Sample", isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }

    private func loadSelectedVideo(from item: PhotosPickerItem) async {
        isLoadingPickerItem = true
        conversionStatus = nil
        conversionProgress = 0
        uploadStatus = nil
        lastOutputFile = nil

        defer { isLoadingPickerItem = false }

        do {
            guard let picked = try await item.loadTransferable(type: PickedVideoFile.self) else {
                alertMessage = "Could not load the selected video."
                selectedVideoURL = nil
                return
            }
            selectedVideoURL = picked.url
            selectedVideoName = picked.displayName
        } catch {
            alertMessage = "Failed to load video: \(error.localizedDescription)"
            selectedVideoURL = nil
        }
    }

    private func convertSelectedVideo() {
        guard let inputURL = selectedVideoURL else { return }

        Task {
            isConverting = true
            conversionStatus = nil
            conversionProgress = 0

            defer { isConverting = false }

            do {
                let outputURL = makeOutputURL()
                let result = await VideoKit().convert(
                    inputURL: inputURL,
                    outputPath: outputURL.path,
                    config: conversionConfig.toConversionConfig()
                ) { progress in
                    Task { @MainActor in
                        conversionProgress = progress
                    }
                }

                switch result {
                case .success:
                    lastOutputFile = outputURL
                    conversionStatus = "Video converted and ready to upload"
                    alertMessage = "Video converted"
                case .failure(let error):
                    try? FileManager.default.removeItem(at: outputURL)
                    conversionStatus = "Error: \(error.localizedDescription)"
                    alertMessage = "Conversion failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private func uploadConvertedVideo() {
        guard let fileURL = lastOutputFile else { return }
        let url = uploadURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !url.isEmpty else { return }

        Task {
            isUploading = true
            uploadStatus = nil
            uploadProgress = 0

            defer { isUploading = false }

            let result = await VideoKit().upload(
                filePath: fileURL.path,
                url: url,
                config: UploadConfig(contentType: "video/mp4")
            ) { progress in
                Task { @MainActor in
                    uploadProgress = progress
                }
            }

            switch result {
            case .success:
                uploadStatus = "Upload completed"
                alertMessage = "Upload completed"
            case .failure(let error):
                uploadStatus = "Upload error: \(error.localizedDescription)"
                alertMessage = "Upload failed: \(error.localizedDescription)"
            }
        }
    }

    private func makeOutputURL() -> URL {
        let outputDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("videokit", isDirectory: true)
            .appendingPathComponent("uploads", isDirectory: true)
        try? FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
        return outputDir.appendingPathComponent("videokit_\(Int(Date().timeIntervalSince1970)).mp4")
    }
}

private struct PickedVideoFile: Transferable {
    let url: URL
    let displayName: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { video in
            SentTransferredFile(video.url)
        } importing: { received in
            let fileName = received.file.lastPathComponent.isEmpty ? "video.mp4" : received.file.lastPathComponent
            let destination = FileManager.default.temporaryDirectory
                .appendingPathComponent("picked_\(UUID().uuidString)_\(fileName)")
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: received.file, to: destination)
            return PickedVideoFile(url: destination, displayName: fileName)
        }
    }
}
