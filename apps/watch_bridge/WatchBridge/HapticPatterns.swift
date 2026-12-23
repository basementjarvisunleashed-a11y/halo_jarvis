import WatchKit
enum HapticPatterns {
  static func answerLanded() { WKInterfaceDevice.current().play(.success) }
  static func error() { WKInterfaceDevice.current().play(.failure) }
  static func promiseDue() { WKInterfaceDevice.current().play(.notification) }
}
