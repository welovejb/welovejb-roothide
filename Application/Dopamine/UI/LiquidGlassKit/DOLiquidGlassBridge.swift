//
//  DOLiquidGlassBridge.swift
//  WeLoveJB
//
//  Objective-C bridge exposing LiquidGlassKit's Metal shader view without
//  requiring generated Swift header imports in Obj-C source files.
//

import UIKit
import Metal

@objc(DOLiquidGlassMetalView)
public final class DOLiquidGlassMetalView: UIView {
    private var metalView: LiquidGlassView?

    @objc public static func isSupported() -> Bool {
        return MTLCreateSystemDefaultDevice() != nil
    }

    @objc public var isActive: Bool {
        return metalView != nil
    }

    public override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true

        guard let view = LiquidGlassView(LiquidGlass.regular) else {
            return
        }
        view.isUserInteractionEnabled = false
        view.translatesAutoresizingMaskIntoConstraints = true
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.frame = bounds
        addSubview(view)
        self.metalView = view

        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(handleLifecycleChange), name: UIApplication.didEnterBackgroundNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleLifecycleChange), name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleLifecycleChange() {
        metalView?.updatePauseState()
    }

    @objc public func configure(cornerRadius: CGFloat, tintColor: UIColor, refractionEnabled: Bool) {
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        guard let view = metalView else { return }
        view.liquidGlass.tintColor = tintColor
        view.refractionEnabled = refractionEnabled
        view.layer.cornerRadius = cornerRadius
        view.layer.cornerCurve = .continuous
        view.updateUniforms()
        view.updatePauseState()
    }

    public override var isHidden: Bool {
        didSet {
            metalView?.isHidden = isHidden
            metalView?.updatePauseState()
        }
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        metalView?.frame = bounds
        metalView?.layer.cornerRadius = layer.cornerRadius
        metalView?.layer.cornerCurve = layer.cornerCurve
        metalView?.updatePauseState()
    }
}
