# Security Policy / Güvenlik Politikası

[English](#english) · [Türkçe](#türkçe)

---

## English

### Supported Versions

| Version | Supported |
|---|---|
| Logverna 7.0.x (macOS, Mac App Store) | Yes |
| Legacy builds prior to 7.0.0 | No |

### Reporting a Vulnerability

Please report suspected security vulnerabilities **privately** by email to **[tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)** with the subject `Logverna Security Report`. **Do not** disclose security vulnerabilities in public GitHub Issues.

Please include:
- Affected Logverna version and build (e.g., `7.0.0 (701)`) and macOS version.
- Description of the issue and minimal reproduction steps using **synthetic data only**.
- Do **not** attach real journal databases, private backups, or real financial records.

You will receive an acknowledgement within 7 days. Confirmed fixes are delivered through subsequent Mac App Store updates.

### Application Security Architecture

- **Local-First & Offline:** All journal data resides strictly inside the macOS App Sandbox container. There is no server, user account system, or cloud database.
- **Minimal Sandbox Entitlements:** `com.apple.security.app-sandbox = true` and `com.apple.security.files.user-selected.read-write = true` only. **No network client or network server entitlement** is requested.
- **Hardened Runtime:** Enabled for Mac App Store distribution builds.
- **Zero Third-Party Code Dependencies:** Uses Apple native system frameworks exclusively (`SwiftUI`, `SwiftData`, `Swift Charts`, `AppKit`, `PDFKit`, `Accelerate`, `Foundation`).
- **Validated Backups & Imports:** JSON archives are decoded and structurally validated before staging a restore so malformed input does not corrupt existing records.
- **CSV Formula Injection Protection:** Exported text cells starting with `=`, `+`, `-`, `@`, tab, or carriage return are prefixed with an apostrophe to neutralize spreadsheet formula execution.
- **Restricted Backup Permissions:** Automatic local recovery snapshots are written atomically with owner-only (`0600`) POSIX permissions.
- **External Links:** Handed off to the system default browser or mail client via standard macOS APIs.

---

## Türkçe

### Desteklenen Sürümler

| Sürüm | Destek |
|---|---|
| Logverna 7.0.x (macOS, Mac App Store) | Evet |
| 7.0.0 öncesi eski sürümler | Hayır |

### Güvenlik Açığı Bildirimi

Olası güvenlik açıklarını herkese açık GitHub Issues yerine **`Logverna Security Report`** konusuyla **[tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)** adresine **gizli olarak** e-postayla bildirin.

Lütfen şunları ekleyin:
- Etkilenen Logverna sürümü/yapı numarası (örn. `7.0.0 (701)`) ve macOS sürümü.
- Yalnızca **sentetik veri** kullanılarak hazırlanmış kısa yeniden oluşturma adımları.
- Gerçek günlük veritabanı, özel yedek veya gerçek finansal kayıt **eklemeyin**.

Bildiriminiz 7 gün içinde yanıtlanır. Doğrulanan düzeltmeler sonraki Mac App Store güncellemeleriyle yayımlanır.

### Uygulama Güvenlik Mimarisi

- **Önce Yerel ve Çevrimdışı:** Tüm günlük verileri macOS App Sandbox kapsayıcısı içinde kalır; sunucu, hesap sistemi veya bulut veritabanı yoktur.
- **Asgari Sandbox Yetkileri:** Yalnızca `com.apple.security.app-sandbox = true` ve `com.apple.security.files.user-selected.read-write = true`. **Ağ istemcisi veya sunucusu yetkisi talep edilmez.**
- **Hardened Runtime:** Mac App Store dağıtım sürümlerinde etkindir.
- **Sıfır Üçüncü Taraf Kod Bağımlılığı:** Yalnızca Apple yerel sistem framework'leri kullanılır.
- **Doğrulanmış Yedekleme ve İçe Aktarım:** JSON yedekleri geri yüklenmeden önce çözümlenir ve yapısal olarak doğrulanır; bozuk girdiler mevcut kayıtların üzerine yazılmaz.
- **CSV Formül Enjeksiyonu Koruması:** `=`, `+`, `-`, `@`, sekme veya satır başı ile başlayan metin hücrelerinin başına kesme işareti eklenir.
- **Kısıtlı Yedek İzinleri:** Otomatik yerel kurtarma yedekleri atomik olarak yalnızca sahip erişimli (`0600`) izinlerle yazılır.
- **Harici Bağlantılar:** Standart macOS API'leriyle varsayılan tarayıcıya veya e-posta istemcisine aktarılır.
