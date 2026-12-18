# Security Policy / Güvenlik Politikası

[English](#english) · [Türkçe](#türkçe)

---

## English

### Supported Versions

| Version | Supported |
|---|---|
| Journivex 7.0.x (macOS, Mac App Store) | Yes |
| Legacy builds prior to 7.0.0 | No (not maintained in this repository) |

### Reporting a Vulnerability

Please report suspected security vulnerabilities **privately** by email to **[tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)** with the subject `Journivex Security Report`. **Do not** disclose security vulnerabilities in public GitHub Issues.

Please include:
- Affected Journivex version and build (e.g., `7.0.0 (700)`) and macOS version.
- Description of the issue and minimal reproduction steps using **synthetic data only**.
- Do **not** attach real journal databases, private backups, or real financial records.

You will receive an acknowledgement within 7 days. Confirmed fixes are delivered through subsequent Mac App Store updates.

### Application Security Architecture

- **Local-First & Offline:** All journal data resides strictly inside the macOS App Sandbox container. There is no server, user account system, or cloud database.
- **Minimal Sandbox Entitlements:** `com.apple.security.app-sandbox = true` and `com.apple.security.files.user-selected.read-write = true` only. **No network client or network server entitlement** is requested.
- **Hardened Runtime:** Enabled for Release and Mac App Store archives.
- **Zero Third-Party Code Dependencies:** Uses Apple native system frameworks exclusively (`SwiftUI`, `SwiftData`, `Swift Charts`, `AppKit`, `PDFKit`, `Accelerate`, `Foundation`).
- **Validated Backups & Imports:** JSON archives are decoded and structurally validated before staging a restore so malformed input does not corrupt existing records.
- **CSV Formula Injection Protection:** Exported text cells starting with `=`, `+`, `-`, `@`, tab, or carriage return are prefixed with an apostrophe to neutralize spreadsheet formula execution.
- **Restricted Backup Permissions:** Automatic local recovery snapshots are written atomically with owner-only (`0600`) POSIX permissions.
- **External Links:** Handed off to the system default browser or mail client via standard macOS APIs (`NSWorkspace` / SwiftUI `Link`).

### Repository Secrets Policy

This public repository contains **no** Apple signing certificates, private keys, provisioning profiles, App Store Connect API keys, tokens, or real user data. Distribution signing is performed locally by the developer in Xcode.

---

## Türkçe

### Desteklenen Sürümler

| Sürüm | Destek |
|---|---|
| Journivex 7.0.x (macOS, Mac App Store) | Evet |
| 7.0.0 öncesi eski sürümler | Hayır (bu depoda bakımı yapılmaz) |

### Güvenlik Açığı Bildirimi

Olası güvenlik açıklarını herkese açık GitHub Issues yerine **`Journivex Security Report`** konusuyla **[tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)** adresine **gizli olarak** e-postayla bildirin.

Lütfen şunları ekleyin:
- Etkilenen Journivex sürümü/yapı numarası (örn. `7.0.0 (700)`) ve macOS sürümü.
- Yalnızca **sentetik veri** kullanılarak hazırlanmış kısa yeniden oluşturma adımları.
- Gerçek günlük veritabanı, özel yedek veya gerçek finansal kayıt **eklemeyin**.

Bildiriminiz 7 gün içinde yanıtlanır. Doğrulanan düzeltmeler sonraki Mac App Store güncellemeleriyle yayımlanır.

### Uygulama Güvenlik Mimarisi

- **Önce Yerel ve Çevrimdışı:** Tüm günlük verileri macOS App Sandbox kapsayıcısı içinde kalır; sunucu, hesap sistemi veya bulut veritabanı yoktur.
- **Asgari Sandbox Yetkileri:** Yalnızca `com.apple.security.app-sandbox = true` ve `com.apple.security.files.user-selected.read-write = true`. **Ağ istemcisi veya sunucusu yetkisi talep edilmez.**
- **Hardened Runtime:** Release ve Mac App Store arşivlerinde etkindir.
- **Sıfır Üçüncü Taraf Kod Bağımlılığı:** Yalnızca Apple yerel sistem framework'leri kullanılır (`SwiftUI`, `SwiftData`, `Swift Charts`, `AppKit`, `PDFKit`, `Accelerate`, `Foundation`).
- **Doğrulanmış Yedekleme ve İçe Aktarım:** JSON yedekleri geri yüklenmeden önce çözümlenir ve yapısal olarak doğrulanır; bozuk girdiler mevcut kayıtların üzerine yazılmaz.
- **CSV Formül Enjeksiyonu Koruması:** `=`, `+`, `-`, `@`, sekme veya satır başı ile başlayan metin hücrelerinin başına kesme işareti eklenir.
- **Kısıtlı Yedek İzinleri:** Otomatik yerel kurtarma yedekleri atomik olarak yalnızca sahip erişimli (`0600`) izinlerle yazılır.
- **Harici Bağlantılar:** Standart macOS API'leriyle (`NSWorkspace` / SwiftUI `Link`) varsayılan tarayıcıya veya e-posta istemcisine aktarılır.

### Depo Gizli Bilgi Politikası

Bu herkese açık depoda hiçbir Apple imzalama sertifikası, özel anahtar, provisioning profile, App Store Connect API anahtarı, token veya gerçek kullanıcı verisi **bulunmaz**. Dağıtım imzalaması geliştirici tarafından yerelde Xcode üzerinde yapılır.
