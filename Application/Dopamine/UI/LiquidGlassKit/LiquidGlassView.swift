//
//  LiquidGlassView.swift
//  LiquidGlassKit (adapted for WeLoveJB)
//
//  Original by Alexey Demin / DnV1eX on 2025-12-05.
//

import UIKit
import simd
import MetalKit
import MetalPerformanceShaders

struct LiquidGlass {
    static let maxRectangles = 16

    // Layout mirrors ShaderUniforms in LiquidGlassFragment.metal exactly.
    struct ShaderUniforms {
        var resolution: SIMD2<Float> = .zero
        var contentsScale: Float = .zero
        var touchPoint: SIMD2<Float> = .zero
        var shapeMergeSmoothness: Float = .zero
        var cornerRadius: Float = .zero
        var cornerRoundnessExponent: Float = 2
        var materialTint: SIMD4<Float> = .zero
        var glassThickness: Float
        var refractiveIndex: Float
        var dispersionStrength: Float
        var fresnelDistanceRange: Float
        var fresnelIntensity: Float
        var fresnelEdgeSharpness: Float
        var glareDistanceRange: Float
        var glareAngleConvergence: Float
        var glareOppositeSideBias: Float
        var glareIntensity: Float
        var glareEdgeSharpness: Float
        var glareDirectionOffset: Float
        var rectangleCount: Int32 = .zero
        var rectangles: (
            SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>,
            SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>,
            SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>,
            SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>
        ) = (
            .zero, .zero, .zero, .zero,
            .zero, .zero, .zero, .zero,
            .zero, .zero, .zero, .zero,
            .zero, .zero, .zero, .zero
        )
    }

    var shaderUniforms: ShaderUniforms
    var backgroundTextureSizeCoefficient: Double
    var backgroundTextureScaleCoefficient: Double
    var backgroundTextureBlurRadius: Double
    var tintColor: UIColor?
    var shadowOverlay: Bool = false

    static let regular = Self.init(
        shaderUniforms: .init(
            glassThickness: 10,
            refractiveIndex: 1.08,
            dispersionStrength: 0,
            fresnelDistanceRange: 70,
            fresnelIntensity: 0,
            fresnelEdgeSharpness: 0,
            glareDistanceRange: 24,
            glareAngleConvergence: 0.1,
            glareOppositeSideBias: 1.0,
            glareIntensity: 0.03,
            glareEdgeSharpness: -0.35,
            glareDirectionOffset: -.pi / 4
        ),
        backgroundTextureSizeCoefficient: 1.0,
        backgroundTextureScaleCoefficient: 0.35,
        backgroundTextureBlurRadius: 6.0,
        tintColor: UIColor(red: 0.04, green: 0.06, blue: 0.09, alpha: 0.32)
    )
}

final class BackdropView: UIView {
    override class var layerClass: AnyClass {
        return NSClassFromString("CABackdropLayer") ?? CALayer.self
    }

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.setValue(false, forKey: "layerUsesCoreImageFilters")
        if NSClassFromString("CABackdropLayer") != nil {
            layer.setValue(true, forKey: "windowServerAware")
            layer.setValue(UUID().uuidString, forKey: "groupName")
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

final class ShadowView: UIView {
    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        layer.compositingFilter = "multiplyBlendMode"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let shadowRadius: CGFloat = 3.5
        guard bounds.width > 0, bounds.height > 0 else { return }
        let path = UIBezierPath(roundedRect: bounds.insetBy(dx: -1, dy: -shadowRadius / 2), cornerRadius: bounds.height / 2)
        let innerPill = UIBezierPath(roundedRect: bounds.insetBy(dx: 0, dy: shadowRadius / 2), cornerRadius: bounds.height / 2).reversing()
        path.append(innerPill)
        layer.shadowPath = path.cgPath
        layer.shadowRadius = shadowRadius
        layer.shadowOpacity = 0.2
        layer.shadowOffset = CGSize(width: 0, height: shadowRadius + 2)
    }
}

@MainActor
final class LiquidGlassRenderer {
    static let shared: LiquidGlassRenderer? = LiquidGlassRenderer()

    let device: MTLDevice
    let pipelineState: MTLRenderPipelineState

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice() else {
            return nil
        }

        var loadedLibrary: MTLLibrary? = device.makeDefaultLibrary()
        if loadedLibrary == nil {
            let mainBundle = Bundle(for: LiquidGlassView.self)
            if let bundleURL = mainBundle.url(forResource: "LiquidGlassKitShaderResources", withExtension: "bundle"),
               let shaderBundle = Bundle(url: bundleURL) {
                loadedLibrary = try? device.makeDefaultLibrary(bundle: shaderBundle)
            }
        }

        guard let library = loadedLibrary,
              let vertexFunction = library.makeFunction(name: "fullscreenQuad"),
              let fragmentFunction = library.makeFunction(name: "liquidGlassEffect") else {
            return nil
        }

        let pipelineDescriptor = MTLRenderPipelineDescriptor()
        pipelineDescriptor.vertexFunction = vertexFunction
        pipelineDescriptor.fragmentFunction = fragmentFunction
        pipelineDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm

        guard let state = try? device.makeRenderPipelineState(descriptor: pipelineDescriptor) else {
            return nil
        }

        self.device = device
        self.pipelineState = state
    }
}

final class LiquidGlassView: MTKView {
    var liquidGlass: LiquidGlass
    private let renderer: LiquidGlassRenderer
    private var commandQueue: MTLCommandQueue?
    private var uniformsBuffer: MTLBuffer?
    private var zeroCopyBridge: ZeroCopyBridge?
    private var backgroundTexture: MTLTexture?

    var autoCapture: Bool = true
    var touchPoint: CGPoint? = nil
    var frames: [CGRect] = []
    var refractionEnabled: Bool = true

    private weak var shadowView: ShadowView?
    private let backdropView = BackdropView()

    init?(_ liquidGlass: LiquidGlass) {
        guard let renderer = LiquidGlassRenderer.shared else {
            return nil
        }
        self.liquidGlass = liquidGlass
        self.renderer = renderer

        super.init(frame: .zero, device: renderer.device)

        if liquidGlass.shadowOverlay {
            let sv = ShadowView()
            addSubview(sv)
            self.shadowView = sv
        }
        setupMetal()
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) not implemented")
    }

    private func setupMetal() {
        guard let device = self.device else { return }
        commandQueue = device.makeCommandQueue()
        uniformsBuffer = device.makeBuffer(length: MemoryLayout<LiquidGlass.ShaderUniforms>.stride, options: [])
        zeroCopyBridge = ZeroCopyBridge(device: device)

        isOpaque = false
        layer.isOpaque = false
        backgroundColor = .clear
        framebufferOnly = true
        preferredFramesPerSecond = 30
        isPaused = true
    }

    func updatePauseState() {
        let shouldRun = (window != nil && !isHidden && alpha > 0.01 && bounds.width >= 2 && bounds.height >= 2 && UIApplication.shared.applicationState != .background)
        isPaused = !shouldRun
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updatePauseState()
    }

    func captureBackground() {
        if #available(iOS 26.2, *) {
            captureRootView()
        } else {
            captureBackdrop()
        }
    }

    private func captureRootView() {
        guard let rootView = findRootView(), let bridge = zeroCopyBridge else { return }
        let sizeCoefficient = liquidGlass.backgroundTextureSizeCoefficient
        let scaleCoefficient = layer.contentsScale * liquidGlass.backgroundTextureScaleCoefficient
        let currentLayer = layer.presentation() ?? layer
        let frameInRoot = currentLayer.convert(currentLayer.bounds, to: rootView.layer)
        guard frameInRoot.width > 0, frameInRoot.height > 0 else { return }

        let captureSize = CGSize(width: frameInRoot.width * sizeCoefficient,
                                 height: frameInRoot.height * sizeCoefficient)
        let captureRectInRoot = CGRect(x: frameInRoot.midX - captureSize.width / 2,
                                       y: frameInRoot.midY - captureSize.height / 2,
                                       width: captureSize.width,
                                       height: captureSize.height)

        backgroundTexture = bridge.render { context in
            let wasHidden = isHidden
            isHidden = true
            defer { isHidden = wasHidden }

            context.scaleBy(x: scaleCoefficient, y: scaleCoefficient)
            context.translateBy(x: -captureRectInRoot.origin.x, y: -captureRectInRoot.origin.y)

            let rootViewLayer = rootView.layer.presentation() ?? rootView.layer
            rootViewLayer.render(in: context)
        }

        blurTexture()
    }

    private func captureBackdrop() {
        guard let superview = self.superview, let bridge = zeroCopyBridge else { return }
        let sizeCoefficient = liquidGlass.backgroundTextureSizeCoefficient
        let scaleCoefficient = layer.contentsScale * liquidGlass.backgroundTextureScaleCoefficient
        let currentLayer = layer.presentation() ?? layer
        let frameInSuperview = currentLayer.convert(currentLayer.bounds, to: superview.layer)
        guard frameInSuperview.width > 0, frameInSuperview.height > 0 else { return }

        let captureSize = CGSize(width: frameInSuperview.width * sizeCoefficient,
                                 height: frameInSuperview.height * sizeCoefficient)
        let captureOrigin = CGPoint(x: frameInSuperview.midX - captureSize.width / 2,
                                    y: frameInSuperview.midY - captureSize.height / 2)

        backdropView.frame = CGRect(origin: captureOrigin, size: captureSize)
        if backdropView.superview !== superview {
            superview.insertSubview(backdropView, belowSubview: self)
        }

        backgroundTexture = bridge.render { context in
            context.scaleBy(x: scaleCoefficient, y: scaleCoefficient)
            UIGraphicsPushContext(context)
            backdropView.drawHierarchy(in: backdropView.bounds, afterScreenUpdates: false)
            UIGraphicsPopContext()
        }

        blurTexture()
    }

    private func blurTexture() {
        guard liquidGlass.backgroundTextureBlurRadius > 0,
              let device = self.device,
              let commandQueue = self.commandQueue,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              var texture = backgroundTexture else {
            return
        }

        let sigma = Float(liquidGlass.backgroundTextureBlurRadius * layer.contentsScale)
        let blur = MPSImageGaussianBlur(device: device, sigma: sigma)
        blur.edgeMode = .clamp
        blur.encode(commandBuffer: commandBuffer, inPlaceTexture: &texture, fallbackCopyAllocator: nil)
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        backgroundTexture = texture
    }

    func updateUniforms() {
        guard let uniformsBuffer = self.uniformsBuffer else { return }

        var uniforms = liquidGlass.shaderUniforms
        let scaleFactor = layer.contentsScale
        uniforms.resolution = SIMD2<Float>(Float(bounds.width * scaleFactor), Float(bounds.height * scaleFactor))
        uniforms.contentsScale = Float(scaleFactor)
        uniforms.shapeMergeSmoothness = 0.2
        uniforms.cornerRoundnessExponent = (layer.cornerCurve == .continuous) ? 4 : 2
        uniforms.cornerRadius = Float(layer.cornerRadius)

        if !refractionEnabled {
            uniforms.refractiveIndex = 1.0
            uniforms.dispersionStrength = 0.0
        }

        let effectiveFrames = frames.isEmpty ? [bounds] : frames
        uniforms.rectangleCount = Int32(min(effectiveFrames.count, LiquidGlass.maxRectangles))

        var rects: [SIMD4<Float>] = []
        rects.reserveCapacity(LiquidGlass.maxRectangles)
        for i in 0..<LiquidGlass.maxRectangles {
            if i < effectiveFrames.count {
                let f = effectiveFrames[i]
                rects.append(SIMD4<Float>(Float(f.origin.x), Float(f.origin.y), Float(f.width), Float(f.height)))
            } else {
                rects.append(.zero)
            }
        }
        uniforms.rectangles = (
            rects[0], rects[1], rects[2], rects[3],
            rects[4], rects[5], rects[6], rects[7],
            rects[8], rects[9], rects[10], rects[11],
            rects[12], rects[13], rects[14], rects[15]
        )

        if let touchPoint = touchPoint {
            uniforms.touchPoint = SIMD2<Float>(Float(touchPoint.x), Float(touchPoint.y))
        }
        if let tintColor = liquidGlass.tintColor {
            uniforms.materialTint = tintColor.toSimdFloat4()
        }

        uniformsBuffer.contents().assumingMemoryBound(to: LiquidGlass.ShaderUniforms.self).pointee = uniforms
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = layer.contentsScale * liquidGlass.backgroundTextureSizeCoefficient * liquidGlass.backgroundTextureScaleCoefficient
        let width = Int(bounds.width * scale)
        let height = Int(bounds.height * scale)
        zeroCopyBridge?.setupBuffer(width: width, height: height)
        updateUniforms()
        shadowView?.frame = bounds
        updatePauseState()
    }

    override func draw(_ rect: CGRect) {
        guard bounds.width >= 2, bounds.height >= 2, window != nil else { return }

        if autoCapture {
            captureBackground()
        }

        guard let commandQueue = self.commandQueue,
              let uniformsBuffer = self.uniformsBuffer,
              let texture = backgroundTexture,
              let drawable = currentDrawable,
              let renderPassDesc = currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDesc) else {
            return
        }

        updateUniforms()
        encoder.setRenderPipelineState(renderer.pipelineState)
        encoder.setFragmentBuffer(uniformsBuffer, offset: 0, index: 0)
        encoder.setFragmentTexture(texture, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        encoder.endEncoding()
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}

extension UIColor {
    func toSimdFloat4() -> SIMD4<Float> {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        if getRed(&r, green: &g, blue: &b, alpha: &a) {
            return SIMD4<Float>(Float(r), Float(g), Float(b), Float(a))
        }
        var w: CGFloat = 0
        if getWhite(&w, alpha: &a) {
            return SIMD4<Float>(Float(w), Float(w), Float(w), Float(a))
        }
        return SIMD4<Float>(1, 1, 1, 0.05)
    }
}

extension UIView {
    func findRootView() -> UIView? {
        var current: UIView? = superview
        while let parent = current?.superview {
            current = parent
        }
        return current
    }
}
