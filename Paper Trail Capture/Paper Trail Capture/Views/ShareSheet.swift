//
//  ShareSheet.swift
//  Paper Trail Capture
//
//  Thin SwiftUI wrapper around `UIActivityViewController` so a session folder can
//  be shared — AirDrop to the Mac is the intended path and appears automatically
//  for file URLs. We use UIActivityViewController (rather than `ShareLink`) because
//  it reliably transfers a whole directory, not just a single file.
//

import SwiftUI
import UIKit

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
