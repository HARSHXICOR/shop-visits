import PhotosUI
import SwiftUI

struct PhotoSection: View {
    let viewModel: LogVisitViewModel
    @Binding var kind: PhotoKind
    @Binding var isTakingPhoto: Bool
    @Binding var cameraDenied: Bool
    @State private var picked: PhotosPickerItem?

    var body: some View {
        Section {
            ForEach(viewModel.photos) { photo in
                HStack(spacing: Spacing.m) {
                    PhotoThumbnail(id: photo.id, jpeg: photo.jpeg)
                    Text(photo.kind.rawValue)
                    Spacer()
                    Button("Remove \(photo.kind.rawValue) photo", systemImage: "trash", role: .destructive) {
                        viewModel.removePhoto(photo.id)
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .frame(minWidth: Size.minimumTarget, minHeight: Size.minimumTarget)
                }
            }
            if viewModel.photosLoading > 0 { ProgressView("Adding photo…") }
            if viewModel.canAddPhoto {
                Picker("Photo of", selection: $kind) {
                    ForEach(PhotoKind.allCases) { Label($0.rawValue, systemImage: $0.systemImage).tag($0) }
                }
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Take photo", systemImage: "camera") { Task { await openCamera() } }
                }
                // Runs outside the app, so it needs no photo library permission.
                PhotosPicker(selection: $picked, matching: .images) {
                    Label("Choose photo", systemImage: "photo.on.rectangle")
                }
                .onChange(of: picked) { _, item in
                    guard let item else { return }
                    picked = nil
                    let kind = kind
                    Task { await viewModel.addPhoto(kind) { try await item.loadTransferable(type: Data.self) } }
                }
            }
        } header: {
            Text("Photos")
        } footer: {
            Text("Up to \(VisitLimits.photos). They upload when there is signal.")
        }
    }

    private func openCamera() async {
        if await AVCaptureDevice.requestAccess(for: .video) { isTakingPhoto = true } else { cameraDenied = true }
    }
}

extension View {
    /// Attach this to the whole form. On a Section, SwiftUI repeats it for every
    /// row, and the competing presentations close the form.
    func camera(isPresented: Binding<Bool>, isDenied: Binding<Bool>, onPhoto: @escaping (UIImage) -> Void) -> some View {
        fullScreenCover(isPresented: isPresented) {
            CameraView { image in
                isPresented.wrappedValue = false
                if let image { onPhoto(image) }
            }
            .ignoresSafeArea()
        }
        .alert("Camera access is off", isPresented: isDenied) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow the camera in Settings, or choose a photo you already have.")
        }
    }
}

/// The system camera. SwiftUI has no version of its own.
private struct CameraView: UIViewControllerRepresentable {
    /// nil if it was cancelled.
    let onFinish: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let camera = UIImagePickerController()
        camera.sourceType = .camera
        camera.delegate = context.coordinator
        return camera
    }

    func updateUIViewController(_ camera: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onFinish: (UIImage?) -> Void
        init(onFinish: @escaping (UIImage?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onFinish(nil) }
    }
}

struct PhotoThumbnail: View {
    let id: UUID
    let jpeg: Data
    @State private var image: UIImage?

    var body: some View {
        Color(.systemFill)
            .overlay {
                if let image { Image(uiImage: image).resizable().scaledToFill() }
            }
            .frame(width: Spacing.xxl, height: Spacing.xxl)
            .clipShape(.rect(cornerRadius: Radius.control))
            .accessibilityHidden(true)
            .task(id: id) {
                // Decoded small, away from the main thread.
                image = await UIImage(data: jpeg)?.byPreparingThumbnail(ofSize: CGSize(width: 220, height: 220))
            }
    }
}
