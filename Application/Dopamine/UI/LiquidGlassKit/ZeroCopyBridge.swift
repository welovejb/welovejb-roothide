//
//  ZeroCopyBridge.swift
//  LiquidGlassKit (adapted for WeLoveJB)
//
//  Original by Alexey Demin / DnV1eX on 2025-12-22.
//

import CoreVideo
import CoreGraphics
import Metal

final class ZeroCopyBridge {
    let device: MTLDevice
    private var textureCache: CVMetalTextureCache?
    private var pixelBuffer: CVPixelBuffer?
    private var cvTexture: CVMetalTexture?
    private var bufferWidth: Int = 0
    private var bufferHeight: Int = 0

    init(device: MTLDevice) {
        self.device = device
        CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &textureCache)
    }

    func setupBuffer(width: Int, height: Int) {
        let clampedW = max(0, width)
        let clampedH = max(0, height)
        if clampedW == 0 || clampedH == 0 {
            pixelBuffer = nil
            cvTexture = nil
            bufferWidth = 0
            bufferHeight = 0
            return
        }
        if clampedW == bufferWidth && clampedH == bufferHeight && pixelBuffer != nil && cvTexture != nil {
            return
        }

        let attrs: [CFString: Any] = [
            kCVPixelBufferMetalCompatibilityKey: true,
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferIOSurfacePropertiesKey: [:] as NSDictionary
        ]

        var newBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            clampedW,
            clampedH,
            kCVPixelFormatType_32BGRA,
            attrs as CFDictionary,
            &newBuffer
        )
        guard status == kCVReturnSuccess, let buffer = newBuffer, let cache = textureCache else {
            return
        }

        var newTexture: CVMetalTexture?
        let texStatus = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault,
            cache,
            buffer,
            nil,
            .bgra8Unorm,
            clampedW,
            clampedH,
            0,
            &newTexture
        )
        guard texStatus == kCVReturnSuccess, let texture = newTexture else {
            return
        }

        pixelBuffer = buffer
        cvTexture = texture
        bufferWidth = clampedW
        bufferHeight = clampedH
    }

    func render(actions: (CGContext) -> Void) -> MTLTexture? {
        guard let buffer = pixelBuffer, let cache = textureCache, bufferWidth > 0, bufferHeight > 0 else {
            return nil
        }

        CVPixelBufferLockBaseAddress(buffer, CVPixelBufferLockFlags(rawValue: 0))
        defer {
            CVPixelBufferUnlockBaseAddress(buffer, CVPixelBufferLockFlags(rawValue: 0))
            CVMetalTextureCacheFlush(cache, 0)
        }

        guard let data = CVPixelBufferGetBaseAddress(buffer) else {
            return nil
        }
        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        guard bytesPerRow > 0 else {
            return nil
        }

        guard let context = CGContext(
            data: data,
            width: bufferWidth,
            height: bufferHeight,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else {
            return nil
        }

        context.clear(CGRect(x: 0, y: 0, width: bufferWidth, height: bufferHeight))
        actions(context)

        return cvTexture.flatMap { CVMetalTextureGetTexture($0) }
    }
}
