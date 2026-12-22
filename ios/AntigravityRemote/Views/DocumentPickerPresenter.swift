import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// iOS 16-safe UIDocumentPickerViewController wrapper presented directly from UIKit.
/// Avoids SwiftUI `.fileImporter` silent no-op bugs when selecting files (especially with
/// `allowsMultipleSelection: true`, extensionless files, or alongside `.sheet`/`.alert` modifiers).
struct DocumentPickerPresenter: UIViewControllerRepresentable {
    @Binding var isPresented: Bool
    var contentTypes: [UTType] = [.item]
    var allowsMultipleSelection: Bool = true
    let onCompletion: (Result<[URL], Error>) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIViewController(context: Context) -> HostViewController {
        HostViewController()
    }

    func updateUIViewController(_ uiViewController: HostViewController, context: Context) {
        context.coordinator.parent = self
        if isPresented {
            guard !context.coordinator.isPresenting else { return }
            context.coordinator.isPresenting = true
            DispatchQueue.main.async {
                guard context.coordinator.parent.isPresented,
                      context.coordinator.activePicker == nil else {
                    context.coordinator.isPresenting = false
                    return
                }
                guard let presenter = Self.topViewController(from: uiViewController) else {
                    context.coordinator.isPresenting = false
                    context.coordinator.parent.isPresented = false
                    return
                }

                let picker = UIDocumentPickerViewController(
                    forOpeningContentTypes: contentTypes,
                    asCopy: true
                )
                picker.allowsMultipleSelection = allowsMultipleSelection
                picker.shouldShowFileExtensions = true
                picker.delegate = context.coordinator
                picker.presentationController?.delegate = context.coordinator
                context.coordinator.activePicker = picker

                presenter.present(picker, animated: true)
            }
        } else if let activePicker = context.coordinator.activePicker {
            context.coordinator.activePicker = nil
            context.coordinator.isPresenting = false
            if !activePicker.isBeingDismissed {
                activePicker.dismiss(animated: true)
            }
        }
    }

    private static func topViewController(from anchor: UIViewController) -> UIViewController? {
        var root: UIViewController? = anchor.view.window?.rootViewController ?? anchor
        while let presented = root?.presentedViewController, !presented.isBeingDismissed {
            root = presented
        }
        return root
    }

    final class HostViewController: UIViewController {
        override func loadView() {
            let v = UIView()
            v.backgroundColor = .clear
            v.isUserInteractionEnabled = false
            self.view = v
        }
    }

    final class Coordinator: NSObject, UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
        var parent: DocumentPickerPresenter
        var isPresenting = false
        weak var activePicker: UIDocumentPickerViewController?

        init(_ parent: DocumentPickerPresenter) {
            self.parent = parent
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            activePicker = nil
            isPresenting = false
            parent.isPresented = false
            parent.onCompletion(.success(urls))
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            activePicker = nil
            isPresenting = false
            parent.isPresented = false
        }

        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
            activePicker = nil
            isPresenting = false
            parent.isPresented = false
        }
    }
}
