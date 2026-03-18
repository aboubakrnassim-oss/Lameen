import Flutter
import UIKit
import PhotosUI

public class MultiVideoPickerPlugin: NSObject, FlutterPlugin, PHPickerViewControllerDelegate {
  private var resultCallback: FlutterResult?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "multi_video_picker", binaryMessenger: registrar.messenger())
    let instance = MultiVideoPickerPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "pickVideos":
      if resultCallback != nil {
        result(FlutterError(code: "ALREADY_ACTIVE", message: "Une sélection est déjà en cours.", details: nil))
        return
      }
      resultCallback = result
      presentPicker()
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func presentPicker() {
    var configuration = PHPickerConfiguration()
    configuration.filter = .videos
    configuration.selectionLimit = 0 // 0 = illimité

    let picker = PHPickerViewController(configuration: configuration)
    picker.delegate = self

    guard let rootVC = UIApplication.shared.keyWindow?.rootViewController else {
      resultCallback?(nil)
      resultCallback = nil
      return
    }

    rootVC.present(picker, animated: true, completion: nil)
  }

  public func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true, completion: nil)

    guard let callback = resultCallback else { return }
    resultCallback = nil

    if results.isEmpty {
      callback(nil)
      return
    }

    var uris: [String] = []
    let group = DispatchGroup()

    for item in results {
      if item.itemProvider.hasItemConformingToTypeIdentifier("public.movie") {
        group.enter()
        item.itemProvider.loadFileRepresentation(forTypeIdentifier: "public.movie") { url, error in
          if let fileUrl = url {
            uris.append(fileUrl.absoluteString)
          }
          group.leave()
        }
      }
    }

    group.notify(queue: .main) {
      callback(uris)
    }
  }
}
