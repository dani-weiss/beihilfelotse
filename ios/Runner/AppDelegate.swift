import Flutter
import UIKit
import UserNotifications
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Für flutter_local_notifications: Erinnerungen auch anzeigen, während
    // die App offen ist.
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "VisionTextRecognizer") {
      VisionTextRecognizer.register(with: registrar)
    }
  }
}

/// Texterkennung mit Apples Vision-Framework, vollständig auf dem Gerät.
///
/// Auf iOS ersetzt das ML Kit: Das ML-Kit-Plugin findet bei der Einbindung
/// über Swift Package Manager seine Modelldateien nicht und stürzt ab.
/// Vision ist im System enthalten und erkennt Deutsch und Spanisch.
final class VisionTextRecognizer {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "de.beihilfelotse/vision", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "recognize",
        let args = call.arguments as? [String: Any],
        let path = args["path"] as? String
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let reply: Any
        do {
          reply = try recognize(path: path)
        } catch {
          reply = FlutterError(
            code: "vision", message: error.localizedDescription, details: nil)
        }
        DispatchQueue.main.async { result(reply) }
      }
    }
  }

  private static func recognize(path: String) throws -> [[String: Any]] {
    guard let image = UIImage(contentsOfFile: path), let cg = image.cgImage else {
      throw NSError(
        domain: "vision", code: 1,
        userInfo: [NSLocalizedDescriptionKey: "Bild kann nicht gelesen werden"])
    }
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    request.recognitionLanguages = ["de-DE", "es-ES", "en-US"]
    let handler = VNImageRequestHandler(
      cgImage: cg, orientation: orientation(of: image), options: [:])
    try handler.perform([request])

    // Vision liefert normierte Koordinaten mit Ursprung unten links.
    let width = Double(image.size.width)
    let height = Double(image.size.height)
    return (request.results ?? []).compactMap { obs in
      guard let text = obs.topCandidates(1).first?.string else { return nil }
      let box = obs.boundingBox
      return [
        "text": text,
        "top": (1 - Double(box.maxY)) * height,
        "left": Double(box.minX) * width,
        "height": Double(box.height) * height,
      ]
    }
  }

  private static func orientation(of image: UIImage) -> CGImagePropertyOrientation {
    switch image.imageOrientation {
    case .up: return .up
    case .down: return .down
    case .left: return .left
    case .right: return .right
    case .upMirrored: return .upMirrored
    case .downMirrored: return .downMirrored
    case .leftMirrored: return .leftMirrored
    case .rightMirrored: return .rightMirrored
    @unknown default: return .up
    }
  }
}
