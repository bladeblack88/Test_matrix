import UIKit

final class ActivationViewController: UIViewController {
    var onAuthenticated: (() -> Void)?

    private let appGUIDKey = "matrix.appGUID"
    private let codeLabel = UILabel()
    private let statusLabel = UILabel()
    private let codeField = UITextField()
    private let requestButton = UIButton(type: .system)
    private let checkButton = UIButton(type: .system)
    private let activity = UIActivityIndicatorView(style: .white)

    private var activationCode: String?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Активация Matrix"
        view.backgroundColor = UIColor(red: 0.055, green: 0.063, blue: 0.082, alpha: 1)
        navigationItem.largeTitleDisplayMode = .never
        buildInterface()
    }

    private func buildInterface() {
        let heading = UILabel()
        heading.text = "Подключение устройства"
        heading.textColor = .white
        heading.font = UIFont.systemFont(ofSize: 25, weight: .bold)
        heading.textAlignment = .center

        let description = UILabel()
        description.text = "Создайте код активации, затем подтвердите его в соответствии с инструкцией Matrix."
        description.textColor = UIColor(white: 1, alpha: 0.7)
        description.font = UIFont.systemFont(ofSize: 15)
        description.textAlignment = .center
        description.numberOfLines = 0

        codeLabel.text = "Код появится здесь"
        codeLabel.textColor = UIColor(red: 0.35, green: 0.78, blue: 1, alpha: 1)
        codeLabel.font = UIFont(name: "Menlo-Bold", size: 27) ?? UIFont.systemFont(ofSize: 27, weight: .semibold)
        codeLabel.textAlignment = .center
        codeLabel.numberOfLines = 0

        codeField.placeholder = "Введите код активации"
        codeField.borderStyle = .roundedRect
        codeField.autocapitalizationType = .allCharacters
        codeField.autocorrectionType = .no
        codeField.keyboardType = .asciiCapable
        codeField.returnKeyType = .done
        codeField.backgroundColor = UIColor(white: 1, alpha: 0.95)
        codeField.textColor = .black
        codeField.translatesAutoresizingMaskIntoConstraints = false

        styleButton(requestButton, title: "Создать код активации")
        requestButton.addTarget(self, action: #selector(requestCode), for: .touchUpInside)
        styleButton(checkButton, title: "Проверить код")
        checkButton.addTarget(self, action: #selector(checkCode), for: .touchUpInside)

        statusLabel.textColor = UIColor(white: 1, alpha: 0.65)
        statusLabel.font = UIFont.systemFont(ofSize: 13)
        statusLabel.textAlignment = .center
        statusLabel.numberOfLines = 0

        activity.hidesWhenStopped = true

        let stack = UIStackView(arrangedSubviews: [
            heading, description, codeLabel, requestButton, codeField,
            checkButton, statusLabel, activity
        ])
        stack.axis = .vertical
        stack.spacing = 18
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -28),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: 460),
            codeField.heightAnchor.constraint(equalToConstant: 46),
            requestButton.heightAnchor.constraint(equalToConstant: 48),
            checkButton.heightAnchor.constraint(equalToConstant: 48)
        ])
        stack.centerXAnchor.constraint(equalTo: view.centerXAnchor).isActive = true
    }

    private func styleButton(_ button: UIButton, title: String) {
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        button.backgroundColor = UIColor(red: 0.12, green: 0.43, blue: 0.68, alpha: 1)
        button.layer.cornerRadius = 9
    }

    private func setBusy(_ busy: Bool, message: String? = nil) {
        requestButton.isEnabled = !busy
        checkButton.isEnabled = !busy
        if busy { activity.startAnimating() } else { activity.stopAnimating() }
        if let message = message { statusLabel.text = message }
    }

    private func appGUID() -> String {
        if let existing = UserDefaults.standard.string(forKey: appGUIDKey) {
            return existing
        }
        let generated = UUID().uuidString.lowercased()
        UserDefaults.standard.set(generated, forKey: appGUIDKey)
        return generated
    }

    @objc private func requestCode() {
        view.endEditing(true)
        setBusy(true, message: "Запрашиваем код активации…")
        APIClient.shared.requestActivation(appGUID: appGUID()) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.setBusy(false)
                switch result {
                case .success(let response):
                    self.activationCode = response.activationCode
                    self.codeLabel.text = response.activationCode
                    self.codeField.text = response.activationCode
                    let expiry = max(0, response.expiresIn)
                    self.statusLabel.text = "Код действителен примерно \(expiry / 60) мин."
                case .failure(let error):
                    self.statusLabel.text = self.message(for: error)
                }
            }
        }
    }

    @objc private func checkCode() {
        view.endEditing(true)
        let code = (codeField.text ?? activationCode ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else {
            statusLabel.text = "Сначала запросите или введите код активации."
            return
        }
        setBusy(true, message: "Проверяем код…")
        APIClient.shared.checkActivation(code: code) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.setBusy(false)
                switch result {
                case .success(let session):
                    SessionTokenStore.save(accessToken: session.accessToken,
                                           refreshToken: session.refreshToken)
                    self.statusLabel.text = "Устройство активировано."
                    self.onAuthenticated?()
                case .failure(let error):
                    self.statusLabel.text = self.message(for: error)
                }
            }
        }
    }

    private func message(for error: APIClient.APIError) -> String {
        switch error {
        case .invalidResponse:
            return "Сервер вернул некорректный ответ."
        case .httpStatus(let code):
            return "Ошибка сервера: HTTP \(code)."
        case .transport(let underlying):
            return "Сеть недоступна: \(underlying.localizedDescription)"
        case .decoding:
            return "Не удалось прочитать ответ сервера. Формат ответа нужно проверить."
        case .invalidURL:
            return "Неверный адрес сервера."
        }
    }
}
