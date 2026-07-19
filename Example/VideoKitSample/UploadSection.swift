import SwiftUI

struct UploadSection: View {
    @Binding var uploadURL: String
    let lastOutputFile: URL?
    let isUploading: Bool
    let uploadProgress: Float
    let uploadStatus: String?
    let onUploadClick: () -> Void
    let enabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()

            Text("Upload")
                .font(.headline)

            Text("Paste a presigned PUT URL for your storage provider.")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField("Upload URL", text: $uploadURL, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2 ... 4)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .disabled(!enabled || isUploading)

            if let lastOutputFile {
                let fileSize = (try? lastOutputFile.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
                Text("File ready: \(lastOutputFile.lastPathComponent) (\(formatFileSize(fileSize)))")
                    .font(.caption)
            } else {
                Text("Convert a video first to enable upload")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if isUploading {
                ProgressView(value: Double(uploadProgress))
                Text("Uploading… \(Int(uploadProgress * 100))%")
                    .font(.caption)
            } else {
                Button("Upload video", action: onUploadClick)
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
                    .disabled(!enabled || lastOutputFile == nil || uploadURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if let uploadStatus {
                Text(uploadStatus)
                    .font(.body)
                    .foregroundStyle(.tint)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
