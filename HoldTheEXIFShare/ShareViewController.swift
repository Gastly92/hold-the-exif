import SwiftUI
import UIKit

/// The Share extension: opens the photo
/// another app shares in the app's own
/// screens (`ScreenHost`), and closes when
/// Done is tapped. iOS starts it in its own
/// process, which tests can't, so this file
/// is in .github/untested.txt; everything
/// it shows is the app's code, tested
/// there.
final class ShareViewController:
  UIViewController {
  override func viewDidLoad() {
    super.viewDidLoad()
    // Copies left from the last share.
    Exports().clear()
    Videos.clear()
    let items = extensionContext?
      .inputItems
      .compactMap { $0 as? NSExtensionItem }
    let session = Session()
    session.open(
      SharedPhoto(items: items ?? [])
    )
    let context = extensionContext
    let close: ScreenHost.Done = { _ in
      context?.completeRequest(
        returningItems: nil
      )
    }
    let host = UIHostingController(
      rootView: ScreenHost(
        session: session, done: close
      )
    )
    addChild(host)
    host.view.frame = view.bounds
    host.view.autoresizingMask = [
      .flexibleWidth, .flexibleHeight,
    ]
    view.addSubview(host.view)
    host.didMove(toParent: self)
  }
}
