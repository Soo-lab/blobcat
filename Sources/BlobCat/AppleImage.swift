import Foundation
import ImagePlayground
import PetCore

/// Text to pixel art with Apple's on-device Image Playground.
enum AppleImage {
    enum Failure: LocalizedError {
        case oldSystem, unsupported, notReady, background, language, failed(String)

        var errorDescription: String? {
            switch self {
            case .oldSystem:
                return "Apple image generation needs macOS 15.4 or later."
            case .unsupported:
                return "Apple image generation is not available. If this Mac supports Apple Intelligence, "
                    + "turn it on in System Settings > Apple Intelligence & Siri."
            case .notReady:
                return "Image Playground is not ready yet. Its model may still be downloading; try again later."
            case .background:
                return "Keep BlobCat in front while the picture is generated, then try again."
            case .language:
                return "Image Playground does not support this language."
            case .failed(let reason):
                return "Could not generate the picture: \(reason)"
            }
        }
    }

    @MainActor static func generate(_ prompt: String) async throws -> PixelCanvas {
        guard #available(macOS 15.4, *) else { throw Failure.oldSystem }
        do {
            let creator = try await ImageCreator()
            // On-device styles only. Never the external provider, which sends the text over the network.
            let onDevice: [ImagePlaygroundStyle] = [.illustration, .animation, .sketch]
            guard let style = onDevice.first(where: creator.availableStyles.contains) else {
                throw Failure.unsupported
            }
            // Flat colors and big features survive being shrunk to pixel art.
            let wording = "\(prompt). Cute chibi mascot sticker, big head and big eyes, flat solid colors, "
                + "bold simple shapes, whole body visible, facing right, plain white background."
            for try await created in creator.images(for: [.text(wording)], style: style, limit: 1) {
                guard let canvas = Pixelator.pixelate(ArtFile.canvas(created.cgImage), scale: 2) else {
                    throw Failure.failed("no character found in the picture. Try another description.")
                }
                return canvas
            }
            throw Failure.failed("no picture came back.")
        } catch let error as ImageCreator.Error {
            switch error {
            case .notSupported: throw Failure.unsupported
            case .unavailable: throw Failure.notReady
            case .backgroundCreationForbidden: throw Failure.background
            case .unsupportedLanguage: throw Failure.language
            default: throw Failure.failed(error.localizedDescription)
            }
        }
    }
}
