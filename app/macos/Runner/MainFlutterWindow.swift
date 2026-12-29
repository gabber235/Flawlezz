import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var voice: VoiceChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.contentMinSize = NSSize(width: 420, height: 520)
    openWhereItWas()

    RegisterGeneratedPlugins(registry: flutterViewController)
    FluidSpeech.shared.warmUp()
    voice = VoiceChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  /// At the size and place the learner left it. The first time it leaves some
  /// of the screen free, also on a small one.
  private func openWhereItWas() {
    let name = "Flawlezz"
    if !setFrameUsingName(name) {
      let room = (screen ?? NSScreen.main)?.visibleFrame.size ?? NSSize(width: 1280, height: 800)
      setContentSize(
        NSSize(width: min(1200, room.width * 0.9), height: min(820, room.height * 0.9)))
      center()
    }
    setFrameAutosaveName(name)
  }
}
