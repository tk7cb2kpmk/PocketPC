import Combine
import Foundation
import QuartzCore

@MainActor
final class FramePacer: ObservableObject {
    @Published private(set) var currentFPS: Double = 0

    private var displayLink: CADisplayLink?
    private var proxy: DisplayLinkProxy?
    private var lastTimestamp: CFTimeInterval = 0
    private var frameCount: Int = 0
    private var targetFPS: Int = 60

    func start(targetFPS: Int) {
        stop()
        self.targetFPS = targetFPS
        lastTimestamp = 0
        frameCount = 0

        let proxy = DisplayLinkProxy { [weak self] link in
            self?.handleTick(link)
        }
        self.proxy = proxy

        let link = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.tick(_:)))
        applyFrameRateRange(to: link, fps: targetFPS)
        link.add(to: .main, forMode: .common)
        self.displayLink = link
    }

    func updateTargetFPS(_ fps: Int) {
        targetFPS = fps
        if let link = displayLink {
            applyFrameRateRange(to: link, fps: fps)
        }
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        proxy = nil
        lastTimestamp = 0
        frameCount = 0
        currentFPS = 0
    }

    private func applyFrameRateRange(to link: CADisplayLink, fps: Int) {
        if fps <= 0 {
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 120, preferred: 120)
        } else {
            let clamped = Float(max(15, min(120, fps)))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: clamped, maximum: clamped, preferred: clamped)
        }
    }

    private func handleTick(_ link: CADisplayLink) {
        let now = link.timestamp
        if lastTimestamp == 0 {
            lastTimestamp = now
            return
        }
        frameCount += 1
        let elapsed = now - lastTimestamp
        if elapsed >= 0.5 {
            currentFPS = Double(frameCount) / elapsed
            frameCount = 0
            lastTimestamp = now
        }
    }

    deinit {
        displayLink?.invalidate()
    }
}

private final class DisplayLinkProxy: NSObject {
    private let callback: (CADisplayLink) -> Void

    init(callback: @escaping (CADisplayLink) -> Void) {
        self.callback = callback
    }

    @objc func tick(_ link: CADisplayLink) {
        callback(link)
    }
}
