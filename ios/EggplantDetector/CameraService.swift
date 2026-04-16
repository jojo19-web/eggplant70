import AVFoundation
import UIKit

protocol CameraServiceDelegate: AnyObject {
    func cameraService(_ service: CameraService, didOutput pixelBuffer: CVPixelBuffer)
    func cameraService(_ service: CameraService, didFail error: Error)
}

final class CameraService: NSObject {
    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "camera.session.queue")
    private let outputQueue = DispatchQueue(label: "camera.output.queue")
    private let videoOutput = AVCaptureVideoDataOutput()
    private var previewLayer: AVCaptureVideoPreviewLayer?

    weak var delegate: CameraServiceDelegate?

    func start(in view: UIView) {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.delegate?.cameraService(self, didFail: CameraError.permissionDenied)
                return
            }

            self.sessionQueue.async {
                do {
                    try self.configureSessionIfNeeded()
                    self.session.startRunning()

                    DispatchQueue.main.async {
                        if self.previewLayer == nil {
                            let layer = AVCaptureVideoPreviewLayer(session: self.session)
                            layer.videoGravity = .resizeAspectFill
                            layer.frame = view.bounds
                            view.layer.insertSublayer(layer, at: 0)
                            self.previewLayer = layer
                        }
                        self.previewLayer?.frame = view.bounds
                    }
                } catch {
                    self.delegate?.cameraService(self, didFail: error)
                }
            }
        }
    }

    func stop() {
        sessionQueue.async {
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    private func configureSessionIfNeeded() throws {
        guard session.inputs.isEmpty else { return }

        session.beginConfiguration()
        session.sessionPreset = .high

        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            session.commitConfiguration()
            throw CameraError.noCamera
        }

        let input = try AVCaptureDeviceInput(device: camera)
        guard session.canAddInput(input) else {
            session.commitConfiguration()
            throw CameraError.cannotAddInput
        }
        session.addInput(input)

        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        videoOutput.setSampleBufferDelegate(self, queue: outputQueue)

        guard session.canAddOutput(videoOutput) else {
            session.commitConfiguration()
            throw CameraError.cannotAddOutput
        }
        session.addOutput(videoOutput)

        if let connection = videoOutput.connection(with: .video),
           connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }

        session.commitConfiguration()
    }
}

extension CameraService: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        delegate?.cameraService(self, didOutput: pixelBuffer)
    }
}

private enum CameraError: LocalizedError {
    case permissionDenied
    case noCamera
    case cannotAddInput
    case cannotAddOutput

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Camera permission was denied."
        case .noCamera:
            return "No back camera is available."
        case .cannotAddInput:
            return "The camera input could not be attached."
        case .cannotAddOutput:
            return "The camera output could not be attached."
        }
    }
}
