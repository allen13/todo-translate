//
//  CloudSharingView.swift
//  ohana-note
//
//  Created by Claude Code
//

import CloudKit
import SwiftUI

/// SwiftUI wrapper for UICloudSharingController
struct CloudSharingView: UIViewControllerRepresentable {
    let share: CKShare
    let container: CKContainer
    @Binding var isPresented: Bool

    func makeUIViewController(context: Context) -> UICloudSharingController {
        let controller = UICloudSharingController(
            share: share,
            container: container
        )

        controller.availablePermissions = [
            .allowPrivate,    // Only invited people (not public link)
            .allowReadWrite   // Can edit todos
        ]

        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: UICloudSharingController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    class Coordinator: NSObject, UICloudSharingControllerDelegate {
        let parent: CloudSharingView

        init(parent: CloudSharingView) {
            self.parent = parent
        }

        func cloudSharingController(
            _ controller: UICloudSharingController,
            failedToSaveShareWithError error: Error
        ) {
            print("Failed to save share: \(error)")
            parent.isPresented = false
        }

        func cloudSharingControllerDidSaveShare(_ controller: UICloudSharingController) {
            print("Share saved successfully")
            parent.isPresented = false
        }

        func cloudSharingControllerDidStopSharing(_ controller: UICloudSharingController) {
            print("Stopped sharing")
            parent.isPresented = false
        }

        func itemTitle(for controller: UICloudSharingController) -> String? {
            return "Family Todo List"
        }

        func itemThumbnailData(for controller: UICloudSharingController) -> Data? {
            // Optional: Return SF Symbol as thumbnail
            let config = UIImage.SymbolConfiguration(pointSize: 60, weight: .regular)
            let image = UIImage(systemName: "checklist", withConfiguration: config)
            return image?.pngData()
        }

        func itemType(for controller: UICloudSharingController) -> String? {
            return "Family Todo List"
        }
    }
}

/// Sheet presentation helper for CloudSharingView
struct CloudSharingSheet: ViewModifier {
    @Binding var isPresented: Bool
    let share: CKShare?
    let container: CKContainer

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                if let share = share {
                    CloudSharingView(
                        share: share,
                        container: container,
                        isPresented: $isPresented
                    )
                }
            }
    }
}

extension View {
    func cloudSharingSheet(
        isPresented: Binding<Bool>,
        share: CKShare?,
        container: CKContainer = CKContainer(identifier: "iCloud.polarisai.ohana-note")
    ) -> some View {
        modifier(CloudSharingSheet(
            isPresented: isPresented,
            share: share,
            container: container
        ))
    }
}
