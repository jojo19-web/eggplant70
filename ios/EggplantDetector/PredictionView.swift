import UIKit

final class PredictionView: UIView {
    private let cardView = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
    private let titleLabel = UILabel()
    private let confidenceLabel = UILabel()
    private let detailsLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    func update(result: PredictionResult?) {
        guard let result else {
            show(message: "Point the camera at a leaf")
            return
        }

        titleLabel.text = result.label.replacingOccurrences(of: "_", with: " ")
        confidenceLabel.text = String(format: "Confidence: %.1f%%", result.confidence * 100)
        detailsLabel.text = result.topResults
            .map { String(format: "%@: %.1f%%", $0.label, $0.confidence * 100) }
            .joined(separator: "\n")
    }

    func show(message: String) {
        titleLabel.text = message
        confidenceLabel.text = "Waiting for prediction..."
        detailsLabel.text = ""
    }

    private func configure() {
        backgroundColor = .clear
        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.layer.cornerRadius = 24
        cardView.clipsToBounds = true

        titleLabel.font = .systemFont(ofSize: 30, weight: .bold)
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 2

        confidenceLabel.font = .systemFont(ofSize: 17, weight: .medium)
        confidenceLabel.textColor = UIColor.white.withAlphaComponent(0.9)

        detailsLabel.font = .monospacedSystemFont(ofSize: 14, weight: .medium)
        detailsLabel.textColor = UIColor.white.withAlphaComponent(0.8)
        detailsLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [titleLabel, confidenceLabel, detailsLabel])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        addSubview(cardView)
        cardView.contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            cardView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            cardView.topAnchor.constraint(equalTo: topAnchor),
            cardView.bottomAnchor.constraint(equalTo: bottomAnchor),

            stack.leadingAnchor.constraint(equalTo: cardView.contentView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: cardView.contentView.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: cardView.contentView.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: cardView.contentView.bottomAnchor, constant: -20)
        ])

        show(message: "Point the camera at a leaf")
    }
}
