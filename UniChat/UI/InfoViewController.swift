import UIKit

final class InfoViewController: UIViewController {

    enum Topic {
        case keys
        case russia
        case about
    }

    private let topic: Topic

    init(topic: Topic) {
        self.topic = topic
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = Theme.surface

        switch topic {
        case .keys: title = "Kunci API"
        case .russia: title = "Relay & Akses Gemini"
        case .about: title = "Tentang Aplikasi"
        }

        let textView = UITextView()
        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.isEditable = false
        textView.isSelectable = true
        textView.backgroundColor = Theme.surface
        textView.textContainerInset = UIEdgeInsets(top: 16, left: 16, bottom: 24, right: 16)
        textView.dataDetectorTypes = .link
        textView.alwaysBounceVertical = true
        textView.attributedText = Markdown.render(content(), color: Theme.primaryText)
        view.addSubview(textView)

        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func content() -> String {
        switch topic {
        case .keys:
            return """
            # Kunci & Login

            **Login Akun (tanpa kunci API)**
            UniChat menyediakan dua penyedia siap pakai: «DeepSeek (Akun)» dan «Gemini (Akun)».
            1. Buka penyedia lalu ketuk baris «Akun».
            2. Masuk di situs resmi penyedia melalui browser bawaan.
            3. Aplikasi hanya menyimpan sesi: DeepSeek — token, Gemini — cookie browser. Kata sandi tidak pernah disimpan.
            Sesi dapat dihapus dengan tombol «Reset» di layar login.

            **Google Gemini — API Key**
            1. Buka https://aistudio.google.com/apikey
            2. Buat kunci baru (diawali AIza…).
            3. Tempel kunci ke penyedia «Gemini API».

            **OpenRouter** — tersedia model berlabel «:free».
            1. https://openrouter.ai → Keys → Create key.
            2. Pilih model dengan akhiran «:free».
            3. Tempel kunci ke penyedia «OpenRouter».

            **DeepSeek API**
            1. https://platform.deepseek.com → API keys.
            2. API berbayar namun sangat murah; terkadang tersedia kredit bonus.
            Untuk chat web gratis, gunakan mode «DeepSeek (Akun)».

            **AnyModel**
            1. https://anymodel.org — satu gerbang kompatibel OpenAI untuk GPT, Claude, Gemini, dan DeepSeek.
            2. Base URL sudah terisi: https://anymodel.org/v1
            3. Buat kunci di dasbor lalu tempel ke penyedia «AnyModel».

            **Server Sendiri**
            Server apa pun yang kompatibel dengan OpenAI (termasuk Ollama lokal) dapat ditambahkan via tombol «Tambah Penyedia».
            """

        case .russia:
            return """
            # Relay & Akses Gemini

            Jika domain Google sulit diakses atau login WebView diblokir, ada tiga opsi:

            **Opsi 1. Login Akun Gemini**
            Jika gemini.google.com terbuka di perangkat ini, masuk lewat «Gemini (Akun)». Permintaan berjalan di dalam browser bawaan.
            Jika Google memblokir login browser bawaan, gunakan API Key atau Relay.

            **Opsi 2. Relay Sendiri (untuk API Key)**
            1. Deploy Cloudflare Worker dari berkas Relay/gemini-relay.js (panduan di dalam berkas).
            2. Dapatkan alamat seperti https://nama.workers.dev
            3. Di pengaturan penyedia «Gemini API», masukkan alamat tersebut ke kolom Base URL.
            4. API key tetap menggunakan kunci Google AI Studio.

            Relay hanya meneruskan permintaan ke generativelanguage.googleapis.com dan tidak menyimpan kunci.

            **Opsi 3. Melalui OpenRouter atau AnyModel**
            Keduanya menyediakan model Gemini dan dapat diakses tanpa koneksi langsung ke domain Google.
            Pilih penyedia OpenRouter atau AnyModel lalu pilih model Gemini.
            """

        default:
            return """
            # UniChat 1.4.0 (Bahasa Indonesia)

            Klien AI untuk iOS 12 ke atas. UIKit murni, tanpa pustaka pihak ketiga. Tampilan — Material You.

            • Penyedia: DeepSeek dan Gemini lewat login akun biasa, serta API kompatibel OpenAI (OpenRouter, AnyModel, DeepSeek, server sendiri) dan Gemini API.
            • Daftar model terpadu langsung di layar chat: pencarian, terbaru, dan penanda pilihan. Daftar model dimuat otomatis.
            • Kirim foto & berkas: tombol «+» di kolom input. Ketuk lampiran pada pesan untuk membukanya di QuickLook. Lampiran hanya aktif untuk penyedia API.
            • Tema terang & gelap Material You — dapat diubah di Pengaturan.
            • Parsing jawaban kaya: garis bawah ++teks++/==teks==, tag HTML, rumus LaTeX, dan pangkat/indeks Unicode.
            • Streaming jawaban, Markdown, riwayat chat. Di beranda, chat bisa diganti nama atau dihapus dengan geser/tekan lama.
            • Token & kunci di Keychain, cookie akun di penyimpanan aman WebKit. Riwayat di Application Support, tersimpan lokal saja.
            • Tanpa analitik, iklan, atau server perantara bawaan.

            **Cara Kerja**
            • DeepSeek: login dilakukan di chat.deepseek.com, lalu aplikasi memanggil endpoint situs termasuk proof-of-work.
            • Gemini: permintaan dikirim dari dalam WKWebView yang sudah login, sehingga cookie Google dikirim langsung oleh WebKit.

            **Batasan**
            • Ini klien tidak resmi untuk layanan web tersebut. Gunakan dengan risiko sendiri.
            • Google dapat memblokir login di browser bawaan; jika terjadi, gunakan mode API Key.
            • Nama model dapat berubah — model dapat diisi manual.
            • Minimum target sistem: iOS 12.0.
            """
        }
    }
}
