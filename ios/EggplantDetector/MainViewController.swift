import AVFoundation
import UIKit

final class MainViewController: UIViewController {
    private let previewView = UIView()
    private let overlayView = PredictionView()
    private let cameraService = CameraService()
    private let classifier = try? TFLiteClassifier()
    private var isRunningInference = false

    override func viewDidLoad() {
        super.viewDidLoad()
        configureUI()
        cameraService.delegate = self
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        cameraService.start(in: previewView)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        cameraService.stop()
    }

    private func configureUI() {
        view.backgroundColor = .black
        previewView.translatesAutoresizingMaskIntoConstraints = false
        overlayView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(previewView)
        view.addSubview(overlayView)

        NSLayoutConstraint.activate([
            previewView.topAnchor.constraint(equalTo: view.topAnchor),
            previewView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            previewView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            previewView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            overlayView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlayView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            overlayView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            overlayView.heightAnchor.constraint(equalToConstant: 220)
        ])
    }
}

extension MainViewController: CameraServiceDelegate {
    func cameraService(_ service: CameraService, didOutput pixelBuffer: CVPixelBuffer) {
        guard !isRunningInference, let classifier else { return }
        isRunningInference = true

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = try? classifier.classify(pixelBuffer: pixelBuffer)

            DispatchQueue.main.async {
                self?.overlayView.update(result: result)
                self?.isRunningInference = false
            }
        }
    }

    func cameraService(_ service: CameraService, didFail error: Error) {
        DispatchQueue.main.async { [weak self] in
            self?.overlayView.show(message: error.localizedDescription)
        }
    }
}
