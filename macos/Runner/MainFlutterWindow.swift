import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    // Open big enough for the computer layout (at least 1100 wide), centred,
    // and never so small that the side dock and tools no longer fit.
    let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    let width = min(1440, screen.width - 40), height = min(900, screen.height - 40)
    let frame = NSRect(
      x: screen.midX - width / 2, y: screen.midY - height / 2, width: width, height: height)
    self.setFrame(frame, display: true)
    self.minSize = NSSize(width: 720, height: 520)
    self.title = "MPaint Studio"

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
