import UIKit

final class SettingsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {

    private let tableView = UITableView(frame: .zero, style: .grouped)
    private let cellIdentifier = "SettingsMaterialCell"

    private var providers: [ProviderConfig] {
        return AppSettings.shared.providers
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        title = "Pengaturan"
        navigationItem.largeTitleDisplayMode = .always
        view.backgroundColor = Theme.surface

        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.backgroundColor = Theme.surface
        tableView.separatorStyle = .none
        tableView.tableFooterView = UIView()
        tableView.contentInset = UIEdgeInsets(top: 4, left: 0, bottom: 24, right: 0)
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        NotificationCenter.default.addObserver(self,
                                               selector: #selector(settingsChanged),
                                               name: AppSettings.didChangeNotification,
                                               object: nil)
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(settingsChanged),
                                               name: BalanceStore.didChangeNotification,
                                               object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    @objc private func settingsChanged() {
        tableView.reloadData()
    }

    // MARK: - UITableViewDataSource

    func numberOfSections(in tableView: UITableView) -> Int {
        return 3
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return providers.count + 1
        case 1: return 1
        default: return 3
        }
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0: return "PENYEDIA AI"
        case 1: return "TAMPILAN"
        default: return "BANTUAN"
        }
    }

    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch section {
        case 0:
            return "API key dan token akun hanya disimpan di perangkat ini. Login DeepSeek dan Gemini dilakukan langsung di situs resmi penyedia."
        case 1:
            return "Tema gelap langsung diterapkan ke seluruh antarmuka."
        default:
            return "UniChat 1.4.0 · iOS 12+ · Material You · tanpa analitik dan server perantara."
        }
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        switch indexPath.section {
        case 0: return 86
        case 1: return 70
        default: return 80
        }
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let container = UIView()
        container.backgroundColor = Theme.surface

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        switch section {
        case 0: label.text = "PENYEDIA AI"
        case 1: label.text = "TAMPILAN"
        default: label.text = "BANTUAN"
        }
        label.font = UIFont.systemFont(ofSize: 12, weight: .semibold)
        label.textColor = Theme.accent
        container.addSubview(label)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 28),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8)
        ])
        return container
    }

    func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        return 38
    }

    func tableView(_ tableView: UITableView, willDisplayFooterView view: UIView, forSection section: Int) {
        if let footer = view as? UITableViewHeaderFooterView {
            footer.textLabel?.font = UIFont.systemFont(ofSize: 11)
            footer.textLabel?.textColor = Theme.secondaryText
            footer.contentView.backgroundColor = Theme.surface
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: cellIdentifier) as? MaterialRowCell
            ?? MaterialRowCell(style: .default, reuseIdentifier: cellIdentifier)

        if indexPath.section == 0 {
            if indexPath.row < providers.count {
                let provider = providers[indexPath.row]
                let badgeText: String
                switch provider.kind {
                case .deepSeekAccount: badgeText = "D"
                case .geminiAccount: badgeText = "G"
                case .gemini: badgeText = "✦"
                case .openAICompatible: badgeText = "◈"
                }

                var subtitle = provider.kind.shortTitle + " · " + provider.model
                var accessory: String?
                if provider.kind.isAccount {
                    subtitle = provider.accountStatusText
                    accessory = provider.isReady ? "Siap" : "Masuk"
                } else {
                    if provider.trimmedAPIKey.isEmpty {
                        subtitle = provider.kind.shortTitle + " · " + provider.model + " · belum ada key"
                        accessory = "Tanpa key"
                    } else {
                        accessory = "Siap"
                    }
                }

                if AnyModelCatalog.isAnyModel(provider) && provider.hasAPIKey {
                    if let snapshot = BalanceStore.shared.snapshot(for: provider.id) {
                        var parts: [String] = []
                        if let usd = snapshot.remainingUSD {
                            parts.append("≈" + BalanceFormat.usd(usd))
                        }
                        if let tokens = snapshot.remainingTokens {
                            parts.append(BalanceFormat.tokens(tokens) + " token")
                        }
                        if !parts.isEmpty {
                            subtitle = "Saldo: " + parts.joined(separator: " · ")
                        }
                    }
                    if let price = BalanceStore.shared.price(for: provider.id, model: provider.model) {
                        accessory = BalanceFormat.price(price)
                    }
                }

                cell.configure(badgeText: badgeText,
                               badgeBackground: Theme.toneColor(for: indexPath.row),
                               badgeForeground: Theme.primaryText,
                               title: provider.name,
                               subtitle: subtitle,
                               accessory: accessory,
                               titleColor: Theme.primaryText,
                               showsChevron: true)
                cell.accessoryView = nil
            } else {
                cell.configure(badgeText: "+",
                               badgeBackground: Theme.secondaryContainer,
                               badgeForeground: Theme.onSecondaryContainer,
                               badgeFontSize: 20,
                               title: "Tambah Penyedia",
                               subtitle: "API Key atau login akun",
                               accessory: nil,
                               titleColor: Theme.accent,
                               showsChevron: true)
            }
            return cell
        }

        if indexPath.section == 1 {
            cell.configure(badgeText: Theme.isDark ? "☾" : "☀",
                           badgeBackground: Theme.secondaryContainer,
                           badgeForeground: Theme.onSecondaryContainer,
                           title: "Tema Gelap",
                           subtitle: Theme.isDark ? "Aktif" : "Nonaktif",
                           accessory: Theme.isDark ? "Aktif" : "Mati",
                           showsChevron: true)
            return cell
        }

        let badges = ["?", "↗", "i"]
        let titles = ["Cara mendapatkan kunci gratis", "Relay & akses Gemini", "Tentang aplikasi"]
        let subtitles = ["Panduan API key & login akun", "VPN, relay, atau OpenRouter", "Versi, prinsip, batasan"]
        cell.configure(badgeText: badges[indexPath.row],
                       badgeBackground: Theme.toneColor(for: indexPath.row + 2),
                       badgeForeground: Theme.primaryText,
                       title: titles[indexPath.row],
                       subtitle: subtitles[indexPath.row],
                       accessory: nil,
                       showsChevron: true)
        return cell
    }

    // MARK: - UITableViewDelegate

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        if indexPath.section == 0 {
            if indexPath.row < providers.count {
                let provider = providers[indexPath.row]
                let editor = ProviderEditorViewController(provider: provider, isNew: false)
                navigationController?.pushViewController(editor, animated: true)
            } else {
                showAddProviderMenu(sourceView: tableView.cellForRow(at: indexPath))
            }
            return
        }

        if indexPath.section == 1 {
            toggleTheme()
            return
        }

        let topic: InfoViewController.Topic
        switch indexPath.row {
        case 0: topic = .keys
        case 1: topic = .russia
        default: topic = .about
        }
        navigationController?.pushViewController(InfoViewController(topic: topic), animated: true)
    }

    private func toggleTheme() {
        Theme.isDark = !Theme.isDark
        guard let app = UIApplication.shared.delegate as? AppDelegate else {
            tableView.reloadData()
            return
        }
        // Пересобираем корневой экран в следующем цикле, чтобы не удалять
        // текущий контроллер прямо во время обработки нажатия.
        DispatchQueue.main.async {
            app.applyTheme(resetRoot: true)
        }
    }

    private func showAddProviderMenu(sourceView: UIView?) {
        let alert = UIAlertController(title: "Tipe Penyedia", message: nil, preferredStyle: .actionSheet)

        alert.addAction(UIAlertAction(title: "DeepSeek — Login Akun", style: .default) { _ in
            let provider = ProviderConfig(
                name: "DeepSeek (Akun)",
                kind: .deepSeekAccount,
                baseURL: "https://chat.deepseek.com",
                model: "deepseek-chat",
                modelPresets: ["deepseek-chat", "deepseek-reasoner"]
            )
            self.openEditor(with: provider)
        })

        alert.addAction(UIAlertAction(title: "Gemini — Login Akun", style: .default) { _ in
            let provider = ProviderConfig(
                name: "Gemini (Akun)",
                kind: .geminiAccount,
                baseURL: "https://gemini.google.com",
                model: "gemini-flash",
                modelPresets: ["gemini-flash", "gemini-pro", "gemini-flash-lite", "auto"]
            )
            self.openEditor(with: provider)
        })

        alert.addAction(UIAlertAction(title: "API Kompatibel OpenAI", style: .default) { _ in
            let provider = ProviderConfig(
                name: "API Kustom",
                kind: .openAICompatible,
                baseURL: "https://api.openai.com/v1",
                model: "gpt-4o-mini",
                modelPresets: ["gpt-4o-mini", "gpt-4o"]
            )
            self.openEditor(with: provider)
        })

        alert.addAction(UIAlertAction(title: "Google Gemini — API Key", style: .default) { _ in
            let provider = ProviderConfig(
                name: "Gemini (API)",
                kind: .gemini,
                baseURL: "https://generativelanguage.googleapis.com",
                model: "gemini-2.5-flash",
                modelPresets: ["gemini-2.5-flash", "gemini-2.5-pro", "gemini-2.0-flash"]
            )
            self.openEditor(with: provider)
        })

        alert.addAction(UIAlertAction(title: "Batal", style: .cancel, handler: nil))
        alert.popoverPresentationController?.sourceView = sourceView ?? view
        alert.popoverPresentationController?.sourceRect = sourceView?.bounds ?? view.bounds
        present(alert, animated: true, completion: nil)
    }

    private func openEditor(with provider: ProviderConfig) {
        let editor = ProviderEditorViewController(provider: provider, isNew: true)
        navigationController?.pushViewController(editor, animated: true)
    }
}
