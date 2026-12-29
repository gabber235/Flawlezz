import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var voice: VoiceChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    FluidSpeech.shared.warmUp()
    voice = VoiceChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }
}
