import Foundation
import CoreGraphics

struct GestureControlEngine {
    struct Config {
        var minimumDistance: CGFloat = 46
        var dominantAxisRatio: CGFloat = 1.18
    }

    enum Intent: Equatable {
        case command(TVCommand)
        case playPause
    }

    let config: Config

    init(config: Config = Config()) {
        self.config = config
    }

    func swipeIntent(translation: CGSize) -> Intent? {
        let dx = translation.width
        let dy = translation.height
        let absX = abs(dx)
        let absY = abs(dy)

        guard max(absX, absY) >= config.minimumDistance else {
            return nil
        }

        if absX > absY * config.dominantAxisRatio {
            return dx < 0 ? .command(.back) : .command(.right)
        }

        if absY > absX * config.dominantAxisRatio {
            return dy < 0 ? .command(.home) : .command(.menu)
        }

        return nil
    }

    func twoFingerTapIntent() -> Intent {
        .playPause
    }
}
