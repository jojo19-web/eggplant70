import CoreImage
import CoreVideo
import Foundation
import TensorFlowLite

struct PredictionResult {
    let label: String
    let confidence: Float
    let topResults: [(label: String, confidence: Float)]
}

final class TFLiteClassifier {
    private let interpreter: Interpreter
    private let labels: [String]
    private let inputWidth: Int
    private let inputHeight: Int
    private let inputChannels: Int
    private let ciContext = CIContext()

    init() throws {
        guard let modelPath = Bundle.main.path(forResource: "model", ofType: "tflite") else {
            throw ClassifierError.missingModel
        }

        guard let labelsPath = Bundle.main.path(forResource: "labels", ofType: "txt") else {
            throw ClassifierError.missingLabels
        }

        labels = try String(contentsOfFile: labelsPath)
            .components(separatedBy: .newlines)
            .filter { !$0.isEmpty }

        interpreter = try Interpreter(modelPath: modelPath, options: Interpreter.Options())
        try interpreter.allocateTensors()

        let shape = try interpreter.input(at: 0).shape.dimensions
        inputHeight = shape[1]
        inputWidth = shape[2]
        inputChannels = shape[3]
    }

    func classify(pixelBuffer: CVPixelBuffer) throws -> PredictionResult {
        let inputData = try rgbData(from: pixelBuffer)
        try interpreter.copy(inputData, toInputAt: 0)
        try interpreter.invoke()

        let outputTensor = try interpreter.output(at: 0)
        let scores = outputTensor.data.toArray(type: Float32.self)

        let ranked = scores.enumerated()
            .map { index, score in
                (label: labels[safe: index] ?? "class_\(index)", confidence: score)
            }
            .sorted { $0.confidence > $1.confidence }

        let top = Array(ranked.prefix(3))
        let best = top.first ?? (label: "No result", confidence: 0)

        return PredictionResult(
            label: best.label,
            confidence: best.confidence,
            topResults: top
        )
    }

    private func rgbData(from pixelBuffer: CVPixelBuffer) throws -> Data {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        let width = CGFloat(inputWidth)
        let height = CGFloat(inputHeight)

        let scaleX = width / ciImage.extent.width
        let scaleY = height / ciImage.extent.height
        let resized = ciImage.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))

        var outputBuffer: CVPixelBuffer?
        let attributes: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]

        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            inputWidth,
            inputHeight,
            kCVPixelFormatType_32BGRA,
            attributes as CFDictionary,
            &outputBuffer
        )

        guard status == kCVReturnSuccess, let outputBuffer else {
            throw ClassifierError.pixelBufferCreationFailed
        }

        ciContext.render(resized, to: outputBuffer)

        CVPixelBufferLockBaseAddress(outputBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(outputBuffer, .readOnly) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(outputBuffer) else {
            throw ClassifierError.pixelBufferReadFailed
        }

        let bytesPerRow = CVPixelBufferGetBytesPerRow(outputBuffer)
        let buffer = baseAddress.assumingMemoryBound(to: UInt8.self)
        var inputData = Data(capacity: inputWidth * inputHeight * inputChannels * MemoryLayout<Float32>.size)

        for y in 0..<inputHeight {
            let row = buffer.advanced(by: y * bytesPerRow)
            for x in 0..<inputWidth {
                let pixel = row.advanced(by: x * 4)
                let blue = Float32(pixel[0]) / 255.0
                let green = Float32(pixel[1]) / 255.0
                let red = Float32(pixel[2]) / 255.0

                inputData.append(float: red)
                inputData.append(float: green)
                inputData.append(float: blue)
            }
        }

        return inputData
    }
}

private enum ClassifierError: LocalizedError {
    case missingModel
    case missingLabels
    case pixelBufferCreationFailed
    case pixelBufferReadFailed

    var errorDescription: String? {
        switch self {
        case .missingModel:
            return "model.tflite was not found in the app bundle."
        case .missingLabels:
            return "labels.txt was not found in the app bundle."
        case .pixelBufferCreationFailed:
            return "The resized frame buffer could not be created."
        case .pixelBufferReadFailed:
            return "The frame buffer could not be read."
        }
    }
}

private extension Data {
    mutating func append(float value: Float32) {
        var mutableValue = value
        withUnsafeBytes(of: &mutableValue) { rawBuffer in
            append(rawBuffer.bindMemory(to: UInt8.self))
        }
    }

    func toArray<T>(type: T.Type) -> [T] {
        withUnsafeBytes { rawBuffer in
            let buffer = rawBuffer.bindMemory(to: T.self)
            return Array(buffer)
        }
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
