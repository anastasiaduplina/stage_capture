import Flutter
import Photos
import UIKit

public class StegoCapturePlugin: NSObject, FlutterPlugin {

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "stego_capture",
            binaryMessenger: registrar.messenger()
        )
        let instance = StegoCapturePlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {

        case "overwriteImage":
            guard
                let args = call.arguments as? [String: Any],
                let localId = args["assetId"] as? String,
                let typedData = args["bytes"] as? FlutterStandardTypedData
            else {
                result(FlutterError(code: "INVALID_ARGS",
                                    message: "assetId (String) and bytes (Uint8List) are required",
                                    details: nil))
                return
            }
            overwriteImage(localId: localId, imageData: typedData.data, result: result)

        case "canManageStorage":
            result(true)

        case "getAssetInfo":
            guard
                let args = call.arguments as? [String: Any],
                let localId = args["assetId"] as? String
            else {
                result(FlutterError(code: "INVALID_ARGS", message: "assetId required", details: nil))
                return
            }
            getAssetInfo(localId: localId, result: result)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func overwriteImage(localId: String, imageData: Data, result: @escaping FlutterResult) {
        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: [localId], options: nil)
        guard let asset = fetchResult.firstObject else {
            result("fallback")
            return
        }

        let options = PHContentEditingInputRequestOptions()
        options.isNetworkAccessAllowed = true
        options.canHandleAdjustmentData = { _ in true }

        asset.requestContentEditingInput(with: options) { input, _ in
            guard let input = input else {
                result("fallback")
                return
            }

            let output = PHContentEditingOutput(contentEditingInput: input)

            do {
                try imageData.write(to: output.renderedContentURL, options: .atomic)
            } catch {
                result("fallback")
                return
            }

            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetChangeRequest(for: asset)
                request.contentEditingOutput = output
            }) { success, _ in
                result(success ? "success" : "fallback")
            }
        }
    }

    private func getAssetInfo(localId: String, result: @escaping FlutterResult) {
        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: [localId], options: nil)
        guard let asset = fetchResult.firstObject else {
            result(nil)
            return
        }

        let resources = PHAssetResource.assetResources(for: asset)
        let photoResource = resources.first(where: { $0.type == .photo }) ?? resources.first
        let displayName = photoResource?.originalFilename ?? "screenshot.png"

        let mimeType: String
        let lower = displayName.lowercased()
        if lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg") {
            mimeType = "image/jpeg"
        } else {
            mimeType = "image/png"
        }

        result([
            "displayName": displayName,
            "relativePath": NSNull(),
            "mimeType": mimeType,
        ] as [String: Any])
    }
}
