import SwiftUI
import UIKit

struct VirtualXboxControllerView: View {
    @ObservedObject var inputState: ControllerInputState
    let showDPad: Bool
    let opacity: Double
    let scale: Double

    var body: some View {
        VStack(spacing: 0) {
            // Shoulder bumpers: LB / RB
            HStack {
                TouchControllerButton(
                    title: "LB",
                    subtitle: nil,
                    fillColor: XboxButton.lb.color,
                    isCircle: false,
                    onPressChanged: { pressed in
                        inputState.setButton(.lb, pressed: pressed)
                    }
                )
                .frame(width: 92 * scale, height: 42 * scale)

                Spacer()

                TouchControllerButton(
                    title: "RB",
                    subtitle: nil,
                    fillColor: XboxButton.rb.color,
                    isCircle: false,
                    onPressChanged: { pressed in
                        inputState.setButton(.rb, pressed: pressed)
                    }
                )
                .frame(width: 92 * scale, height: 42 * scale)
            }
            .padding(.horizontal, 20)
            .padding(.top, 56)

            Spacer()

            // Main lower controls: D-Pad | Select/Start | A/B/X/Y
            HStack(alignment: .bottom) {
                // Left side: D-Pad (optional)
                if showDPad {
                    dPadCluster
                        .padding(.leading, 18)
                        .padding(.bottom, 18)
                } else {
                    Color.clear
                        .frame(width: 132 * scale, height: 132 * scale)
                }

                Spacer()

                // Center: Select & Start
                HStack(spacing: 14 * scale) {
                    VStack(spacing: 4) {
                        TouchControllerButton(
                            title: "⧉",
                            subtitle: nil,
                            fillColor: XboxButton.select.color,
                            isCircle: false,
                            onPressChanged: { pressed in
                                inputState.setButton(.select, pressed: pressed)
                            }
                        )
                        .frame(width: 58 * scale, height: 32 * scale)

                        Text("SELECT")
                            .font(.system(size: max(8, 9 * scale), weight: .bold))
                            .foregroundColor(.white.opacity(0.85))
                    }

                    VStack(spacing: 4) {
                        TouchControllerButton(
                            title: "☰",
                            subtitle: nil,
                            fillColor: XboxButton.start.color,
                            isCircle: false,
                            onPressChanged: { pressed in
                                inputState.setButton(.start, pressed: pressed)
                            }
                        )
                        .frame(width: 58 * scale, height: 32 * scale)

                        Text("START")
                            .font(.system(size: max(8, 9 * scale), weight: .bold))
                            .foregroundColor(.white.opacity(0.85))
                    }
                }
                .padding(.bottom, 18)

                Spacer()

                // Right side: Xbox ABXY Diamond
                abxyCluster
                    .padding(.trailing, 18)
                    .padding(.bottom, 14)
            }
        }
        .opacity(opacity)
        .ignoresSafeArea(edges: [.bottom, .horizontal])
    }

    private var dPadCluster: some View {
        let cell = 44 * scale
        return VStack(spacing: 4 * scale) {
            TouchControllerButton(
                title: "▲",
                subtitle: nil,
                fillColor: Color(red: 0.24, green: 0.29, blue: 0.37),
                isCircle: false,
                onPressChanged: { pressed in
                    inputState.setDPad(.up, pressed: pressed)
                }
            )
            .frame(width: cell, height: cell)

            HStack(spacing: 4 * scale) {
                TouchControllerButton(
                    title: "◀",
                    subtitle: nil,
                    fillColor: Color(red: 0.24, green: 0.29, blue: 0.37),
                    isCircle: false,
                    onPressChanged: { pressed in
                        inputState.setDPad(.left, pressed: pressed)
                    }
                )
                .frame(width: cell, height: cell)

                Color.clear
                    .frame(width: cell * 0.7, height: cell)

                TouchControllerButton(
                    title: "▶",
                    subtitle: nil,
                    fillColor: Color(red: 0.24, green: 0.29, blue: 0.37),
                    isCircle: false,
                    onPressChanged: { pressed in
                        inputState.setDPad(.right, pressed: pressed)
                    }
                )
                .frame(width: cell, height: cell)
            }

            TouchControllerButton(
                title: "▼",
                subtitle: nil,
                fillColor: Color(red: 0.24, green: 0.29, blue: 0.37),
                isCircle: false,
                onPressChanged: { pressed in
                    inputState.setDPad(.down, pressed: pressed)
                }
            )
            .frame(width: cell, height: cell)
        }
    }

    private var abxyCluster: some View {
        let size = 54 * scale
        return VStack(spacing: 6 * scale) {
            // Y (top, amber)
            TouchControllerButton(
                title: "Y",
                subtitle: nil,
                fillColor: XboxButton.y.color,
                isCircle: true,
                onPressChanged: { pressed in
                    inputState.setButton(.y, pressed: pressed)
                }
            )
            .frame(width: size, height: size)

            HStack(spacing: 42 * scale) {
                // X (left, blue)
                TouchControllerButton(
                    title: "X",
                    subtitle: nil,
                    fillColor: XboxButton.x.color,
                    isCircle: true,
                    onPressChanged: { pressed in
                        inputState.setButton(.x, pressed: pressed)
                    }
                )
                .frame(width: size, height: size)

                // B (right, red)
                TouchControllerButton(
                    title: "B",
                    subtitle: nil,
                    fillColor: XboxButton.b.color,
                    isCircle: true,
                    onPressChanged: { pressed in
                        inputState.setButton(.b, pressed: pressed)
                    }
                )
                .frame(width: size, height: size)
            }

            // A (bottom, green)
            TouchControllerButton(
                title: "A",
                subtitle: nil,
                fillColor: XboxButton.a.color,
                isCircle: true,
                onPressChanged: { pressed in
                    inputState.setButton(.a, pressed: pressed)
                }
            )
            .frame(width: size, height: size)
        }
    }
}

private struct TouchControllerButton: UIViewRepresentable {
    let title: String
    let subtitle: String?
    let fillColor: Color
    let isCircle: Bool
    let onPressChanged: (Bool) -> Void

    func makeUIView(context: Context) -> MultiTouchPadView {
        let view = MultiTouchPadView()
        view.configure(
            title: title,
            subtitle: subtitle,
            baseColor: UIColor(fillColor),
            isCircle: isCircle,
            onPressChanged: onPressChanged
        )
        return view
    }

    func updateUIView(_ uiView: MultiTouchPadView, context: Context) {
        uiView.configure(
            title: title,
            subtitle: subtitle,
            baseColor: UIColor(fillColor),
            isCircle: isCircle,
            onPressChanged: onPressChanged
        )
    }
}

private final class MultiTouchPadView: UIView {
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private var baseColor: UIColor = .systemGreen
    private var isCircle: Bool = true
    private var isPressedState: Bool = false
    private var activeTouches: Set<UITouch> = []
    private var onPressChanged: ((Bool) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        isExclusiveTouch = false
        backgroundColor = .clear

        layer.borderWidth = 1.8
        layer.borderColor = UIColor.white.withAlphaComponent(0.65).cgColor
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.45
        layer.shadowRadius = 6
        layer.shadowOffset = CGSize(width: 0, height: 2)

        titleLabel.textAlignment = .center
        titleLabel.textColor = .white
        titleLabel.font = .systemFont(ofSize: 19, weight: .heavy)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        subtitleLabel.textAlignment = .center
        subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.8)
        subtitleLabel.font = .systemFont(ofSize: 9, weight: .semibold)
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(subtitleLabel)

        NSLayoutConstraint.activate([
            titleLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            subtitleLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 1)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        title: String,
        subtitle: String?,
        baseColor: UIColor,
        isCircle: Bool,
        onPressChanged: @escaping (Bool) -> Void
    ) {
        self.titleLabel.text = title
        self.subtitleLabel.text = subtitle
        self.subtitleLabel.isHidden = (subtitle == nil)
        self.baseColor = baseColor
        self.isCircle = isCircle
        self.onPressChanged = onPressChanged
        updateAppearance()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = isCircle ? min(bounds.width, bounds.height) * 0.5 : 12
        let shortSide = min(bounds.width, bounds.height)
        titleLabel.font = .systemFont(ofSize: max(12, shortSide * 0.36), weight: .heavy)
    }

    private func updateAppearance() {
        if isPressedState {
            backgroundColor = baseColor.withAlphaComponent(0.95)
            transform = CGAffineTransform(scaleX: 0.90, y: 0.90)
            layer.borderColor = UIColor.white.cgColor
        } else {
            backgroundColor = baseColor.withAlphaComponent(0.55)
            transform = .identity
            layer.borderColor = UIColor.white.withAlphaComponent(0.65).cgColor
        }
    }

    private func setPressed(_ pressed: Bool) {
        guard isPressedState != pressed else { return }
        isPressedState = pressed
        UIView.animate(withDuration: 0.06, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
            self.updateAppearance()
        }
        onPressChanged?(pressed)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        activeTouches.formUnion(touches)
        setPressed(true)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        activeTouches.subtract(touches)
        if activeTouches.isEmpty {
            setPressed(false)
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        activeTouches.subtract(touches)
        if activeTouches.isEmpty {
            setPressed(false)
        }
    }
}
