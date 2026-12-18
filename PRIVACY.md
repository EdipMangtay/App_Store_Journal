# Journivex — Privacy Policy / Gizlilik Politikası

**Application:** Journivex: Trading Journal (macOS)
**Developer:** Edip Mangtay
**Official Contact (Support, Privacy & Security):** [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)
**Effective Date / Yürürlük Tarihi:** 18 December 2026 / 18 Aralık 2026
**Applies To / Kapsam:** Journivex 7.0.0 and later for macOS / macOS için Journivex 7.0.0 ve sonrası

[English](#english) · [Türkçe](#türkçe)

---

## English

### 1. Overview & Distinction Between App Storage and Support

Journivex is a native macOS trading journal and historical performance analytics application.

It is important to distinguish two completely separate contexts:

1. **Inside the Journivex macOS application:** All journal records you enter or attach are stored and processed **locally on your Mac**. The developer does **not** collect, receive, transmit, store, or have access to your journal data.
2. **Voluntary support communications outside the application:** If you voluntarily email the developer at [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com) or post on GitHub Issues, the developer receives only the personal or technical information that you choose to include in that message (such as your email address and message text).

Journivex contains:
- No developer-side collection of journal records, trades, balances, notes, screenshots, accounts, playbooks, or preferences.
- No mandatory user account, registration, or sign-in.
- No backend server and no developer-operated cloud database.
- No artificial intelligence and no machine learning.
- No analytics SDK, telemetry, or crash-reporting SDK that transmits data.
- No tracking and no advertising SDK.
- No broker connectivity, live market-data feed, or automated trade execution.
- No network entitlement (`com.apple.security.network.client` / `server`) in the macOS App Sandbox.

Journivex is a personal trading journal and historical performance analytics application. It does not provide investment advice, trading signals, brokerage services or personalized financial recommendations. Historical results do not guarantee future performance.

### 2. Local Data Processing Inside the Application

Data you choose to enter in Journivex may include trade dates and timestamps, instruments, prices, quantities, gross and net P&L, commissions and fees, user-entered risk amounts, strategies, playbook rules, checklists, retrospective reviews, daily plans, personal reflections, manual account records (starting balances, user-defined limits, manual deposit/withdrawal notes), attached screenshots, and application preferences (such as language, theme, and timezone).

All such data is processed **exclusively on your Mac** to display your journal, compute deterministic historical statistics, render local charts and PDF reports you request, and maintain local backups.

### 3. Local Storage, Financial Records & Screenshot Attachments

Journivex operates inside the macOS App Sandbox. Your SwiftData journal database (`Journal.store`), preferences, attached trade/playbook screenshots (stored inside the local SwiftData store and local media folder), and automatic recovery snapshots (`Journal-Backups/`) reside inside the application's local macOS sandbox container:

`~/Library/Containers/com.liquidityedge.journal/Data/Library/Application Support/LiquidityEdge/`

The internal bundle identifier (`com.liquidityedge.journal`) and subfolder name (`LiquidityEdge`) are preserved from earlier versions of the application so existing users keep their local journals seamlessly when upgrading to Journivex.

The developer cannot access, inspect, back up, or recover files stored on your Mac. Access protection depends on your macOS user account settings and system features (such as FileVault disk encryption).

### 4. Automatic Backups, Retention Options & Manual Backups

- **Automatic recovery snapshots:** When running a non-demo journal, Journivex creates at most one automatic daily JSON snapshot per day and creates pre-delete snapshots before trade or strategy deletion inside `Journal-Backups/`.
- **Retention options:** You can choose how many automatic snapshots to retain in **Settings → Backups**: **Last 10**, **Last 20**, **Last 30 (default)**, **Last 60**, or **Unlimited** (`0`). When a finite limit is configured, older *automatic* snapshots beyond your chosen count are pruned locally (with a minimum floor of 5 automatic snapshots). When **Unlimited** is selected, automatic snapshots are not pruned and continue accumulating locally until you remove them or change the setting.
- **Manual backups:** Backups you trigger manually inside the app are **never** deleted automatically by the retention policy.
- **File permissions:** Local JSON recovery snapshots are written atomically with owner-only POSIX permissions (`0600`).

### 5. External Exports & User-Selected Storage Locations

Using the standard macOS save/open panels (`com.apple.security.files.user-selected.read-write`), you may export JSON backups, CSV files, or PDF reports to any location you choose (such as Documents, an external drive, or a cloud-synced folder like iCloud Drive or Dropbox).

Once you save a file outside the application's sandbox container, that file is under **your control** and governed by the storage medium, operating system backup tool (such as Time Machine), or third-party cloud service you chose. Journivex does not monitor, synchronize, transmit, or control files saved in user-selected external locations or operating-system backups.

### 6. Deleting Your Data

- **Within the app:** You can edit or delete individual trades, screenshots, strategies, reviews, notes, or cash-flow records at any time.
- **Deleting the local sandbox data:** Quit Journivex and remove the folder `~/Library/Containers/com.liquidityedge.journal` from your Mac. Moving the `.app` bundle to the Trash alone may not delete the sandbox container.
- **External backups and exports remain after uninstall:** **Uninstalling Journivex does not automatically delete** any JSON backups, CSV files, PDF reports, or copies you saved outside the application container or inside system backups (e.g., Time Machine). You are responsible for removing any external copies you no longer want.
- Standard file deletion removes files through macOS filesystem APIs; Journivex does not make hardware-level irreversible or cryptographic wipe guarantees.

### 7. Voluntary Support Communications, Purpose & Retention

If you voluntarily contact the developer via email ([tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)) or GitHub Issues:

- **Separate from the app:** Support messages are completely separate from the application's local journal storage. Journivex never automatically attaches journal databases, financial records, or diagnostic logs to emails.
- **What not to send:** Routine support does **not** require financial records, real trade histories, account numbers, brokerage credentials, full private journal backups, or private screenshots. Please do not send them.
- **Purpose:** Information you voluntarily send by email is used solely to understand and respond to your support, privacy, or security inquiry.
- **Retention:** Support emails are retained only for as long as reasonably necessary to resolve your request and handle direct follow-up, after which they are deleted.
- **Access & deletion requests:** You may request access to or deletion of your voluntary support correspondence at any time by emailing [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com).
- **Public GitHub Issues:** Anything posted on GitHub Issues is publicly visible and governed by GitHub's terms and privacy statement.

### 8. External Links & Third-Party Services

Journivex provides links to this Privacy Policy, the Support guide, the public GitHub repository, GitHub Issues, the Apple Standard EULA, and the support `mailto:` address. Clicking a link hands the URL to your default macOS web browser or mail application.

External platforms — including Apple (Mac App Store distribution and Apple Standard EULA), GitHub (hosting public documentation and Issues), and your email provider — operate independently under their own privacy policies and terms. The developer does not control those services and makes no privacy guarantees on behalf of Apple, GitHub, or email providers.

### 9. Apple Privacy Manifest (`PrivacyInfo.xcprivacy`)

The application bundle includes `PrivacyInfo.xcprivacy`, accurately declaring:
- `NSPrivacyTracking`: `false` (no tracking domains)
- `NSPrivacyCollectedDataTypes`: empty (no app-collected data)
- `NSPrivacyAccessedAPITypes`:
  - `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1` — application preferences and onboarding state)
  - `NSPrivacyAccessedAPICategoryFileTimestamp` (`C617.1`, `DDA9.1` — local backup ordering and user-selected file timestamps)

### 10. Policy Updates & Contact

Updates to this policy are published at https://github.com/EdipMangtay/App_Store_Journal/blob/main/PRIVACY.md with an updated effective date.

For privacy questions or support-data access/deletion requests, contact:
**Edip Mangtay** — [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)

---

## Türkçe

### 1. Genel Bakış: Uygulama İçi Yerel Depolama ve Destek İletişimi Ayrımı

Journivex, macOS için yerel bir işlem günlüğü ve geçmiş performans analizi uygulamasıdır.

İki ayrı durumu net biçimde ayırmak önemlidir:

1. **Journivex macOS uygulaması içinde:** Girdiğiniz veya eklediğiniz tüm günlük kayıtları **yalnızca kendi Mac'inizde** saklanır ve işlenir. Geliştirici günlük verilerinizi **toplamaz, almaz, iletmez, saklamaz ve bunlara erişemez**.
2. **Uygulama dışındaki gönüllü destek iletişimi:** Geliştiriciyle kendi isteğinizle [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com) üzerinden e-posta yoluyla veya GitHub Issues üzerinden iletişime geçerseniz, geliştirici yalnızca mesajınıza kendi eklediğiniz bilgileri (örneğin e-posta adresiniz ve mesaj metni) alır.

Journivex'te:
- İşlemler, bakiyeler, notlar, ekran görüntüleri, hesaplar, stratejiler veya tercihler dahil hiçbir günlük verisi geliştirici tarafından toplanmaz.
- Zorunlu kullanıcı hesabı, kayıt veya oturum açma yoktur.
- Harici sunucu (backend) ve geliştiriciye ait bulut veritabanı yoktur.
- Yapay zekâ ve makine öğrenmesi yoktur.
- Veri ileten analitik SDK'sı, telemetri veya çökme raporlama SDK'sı yoktur.
- İzleme ve reklam SDK'sı yoktur.
- Aracı kurum bağlantısı, canlı piyasa verisi akışı veya otomatik emir iletimi yoktur.
- macOS App Sandbox içinde ağ yetkisi (`com.apple.security.network.client` / `server`) yoktur.

Journivex, kişisel işlem günlüğü ve geçmiş performans analizi uygulamasıdır. Yatırım tavsiyesi, işlem sinyali, aracılık hizmeti veya kişiselleştirilmiş finansal öneri sunmaz. Geçmiş sonuçlar gelecekteki performansı garanti etmez.

### 2. Uygulama İçi Yerel Veri İşleme

Journivex'e girmeyi seçtiğiniz veriler şunları içerebilir: işlem tarih ve saatleri, enstrümanlar, fiyatlar, miktarlar, brüt ve net K/Z, komisyon ve masraflar, kullanıcı tarafından girilen risk tutarları, stratejiler, playbook kuralları, kontrol listeleri, geriye dönük incelemeler, günlük planlar, kişisel değerlendirmeler, manuel hesap kayıtları (başlangıç bakiyeleri, kullanıcı tanımlı limitler, para yatırma/çekme notları), eklenen ekran görüntüleri ve uygulama tercihleri (dil, tema, saat dilimi).

Bu verilerin tamamı **yalnızca Mac'inizde** işlenir; günlüğünüzü görüntülemek, deterministik geçmiş istatistikleri hesaplamak, istediğiniz yerel grafik ve PDF raporlarını üretmek ve yerel yedekler almak için kullanılır.

### 3. Yerel Depolama, Finansal Kayıtlar ve Ekran Görüntüsü Ekleri

Journivex, macOS App Sandbox içinde çalışır. SwiftData günlük veritabanınız (`Journal.store`), tercihleriniz, eklenen işlem/playbook ekran görüntüleri (yerel SwiftData deposu ve yerel medya klasörü içinde) ve otomatik kurtarma yedekleri (`Journal-Backups/`) Mac'inizdeki sandbox kapsayıcısında saklanır:

`~/Library/Containers/com.liquidityedge.journal/Data/Library/Application Support/LiquidityEdge/`

Dahili paket kimliği (`com.liquidityedge.journal`) ve alt klasör adı (`LiquidityEdge`), uygulamanın önceki sürümlerinden yükseltme yapan kullanıcıların mevcut günlüklerini veri kaybı olmadan koruyabilmesi için sabit tutulmuştur.

Geliştirici Mac'inizdeki dosyalara erişemez, bunları inceleyemez, yedekleyemez veya kurtaramaz. Verilerin korunması macOS kullanıcı hesabınıza ve sistem özelliklerine (örneğin FileVault disk şifrelemesi) bağlıdır.

### 4. Otomatik Yedekler, Saklama Seçenekleri ve Manuel Yedekler

- **Otomatik kurtarma yedekleri:** Demo olmayan bir günlükte Journivex, `Journal-Backups/` klasöründe günde en fazla bir otomatik günlük JSON yedeği ve işlem/strateji silme işlemlerinden önce otomatik silme öncesi yedek oluşturur.
- **Saklama seçenekleri:** **Ayarlar → Yedekler** bölümünden kaç adet otomatik yedeğin tutulacağını seçebilirsiniz: **Son 10**, **Son 20**, **Son 30 (varsayılan)**, **Son 60** veya **Sınırsız** (`0`). Sınırlı bir değer seçildiğinde, seçtiğiniz sayıyı aşan en eski *otomatik* yedekler yerelde temizlenir (en az 5 otomatik yedek korunur). **Sınırsız** seçildiğinde otomatik yedekler silinmez ve siz kaldırana veya ayarı değiştirene kadar yerelde birikmeye devam eder.
- **Manuel yedekler:** Uygulama içinden manuel oluşturduğunuz yedekler saklama politikası tarafından **asla** otomatik silinmez.
- **Dosya izinleri:** Yerel JSON kurtarma yedekleri atomik olarak ve yalnızca sahibinin erişebileceği POSIX izinleriyle (`0600`) yazılır.

### 5. Harici Dışa Aktarımlar ve Kullanıcının Seçtiği Konumlar

Standart macOS kaydetme/açma pencereleriyle (`com.apple.security.files.user-selected.read-write`) JSON yedeklerini, CSV dosyalarını veya PDF raporlarını dilediğiniz bir konuma (Belgeler, harici disk veya iCloud Drive/Dropbox gibi bulutla eşitlenen bir klasör) kaydedebilirsiniz.

Uygulama kapsayıcısı dışına kaydedilen bir dosya tamamen **sizin kontrolünüzdedir** ve seçtiğiniz depolama ortamına, işletim sistemi yedekleme aracına (örneğin Time Machine) veya üçüncü taraf bulut hizmetine tabidir. Journivex, harici konumlara veya işletim sistemi yedeklerine kaydedilen dosyaları izlemez, eşitlemez, iletmez veya kontrol etmez.

### 6. Verilerinizi Silme

- **Uygulama içinde:** Tek tek işlemleri, ekran görüntülerini, stratejileri, incelemeleri, notları veya nakit akışı kayıtlarını dilediğiniz zaman düzenleyebilir veya silebilirsiniz.
- **Yerel sandbox verilerini silme:** Journivex'ten çıkın ve Mac'inizdeki `~/Library/Containers/com.liquidityedge.journal` klasörünü silin. Yalnızca `.app` paketini Çöp Sepeti'ne taşımak sandbox kapsayıcısını silmeyebilir.
- **Uygulama kaldırıldıktan sonra kalan harici yedekler:** **Journivex'i kaldırmak**, uygulama kapsayıcısı dışına kaydettiğiniz veya sistem yedeklerinde (örneğin Time Machine) bulunan JSON yedeklerini, CSV dosyalarını veya PDF raporlarını **otomatik olarak silmez**. Artık tutmak istemediğiniz harici kopyaları kendiniz silmeniz gerekir.
- Standart dosya silme işlemi macOS dosya sistemi API'leri üzerinden çalışır; Journivex donanım düzeyinde geri döndürülemez veya kriptografik silme garantisi vermez.

### 7. Gönüllü Destek Mesajları, Amaç ve Saklama

Geliştiriciyle gönüllü olarak e-posta ([tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)) veya GitHub Issues üzerinden iletişime geçerseniz:

- **Uygulamadan ayrıdır:** Destek yazışmaları uygulamanın yerel günlük depolamasından tamamen ayrıdır. Journivex e-postalara hiçbir zaman otomatik olarak günlük veritabanı, finansal kayıt veya tanılama günlüğü eklemez.
- **Paylaşmamanız gerekenler:** Rutin destek için finansal kayıtlar, gerçek işlem geçmişi, hesap numaraları, aracı kurum giriş bilgileri, tam kişisel günlük yedekleri veya özel ekran görüntüleri **gerekmez**. Lütfen bunları göndermeyin.
- **Amaç:** E-posta ile gönüllü olarak gönderdiğiniz bilgiler yalnızca destek, gizlilik veya güvenlik talebinizi yanıtlamak için kullanılır.
- **Saklama:** Destek e-postaları yalnızca talebinizi çözmek ve doğrudan takibini yapmak için makul süre boyunca saklanır, ardından silinir.
- **Erişim ve silme talepleri:** Gönüllü destek yazışmalarınıza erişim veya bunların silinmesi için dilediğiniz zaman [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com) adresine yazabilirsiniz.
- **Herkese açık GitHub Issues:** GitHub Issues üzerinde paylaşılan içerikler herkese açıktır ve GitHub'ın koşulları ile gizlilik bildirimine tabidir.

### 8. Harici Bağlantılar ve Üçüncü Taraf Hizmetler

Journivex; bu Gizlilik Politikasına, Destek kılavuzuna, herkese açık GitHub deposuna, GitHub Issues'a, Apple Standart EULA'ya ve destek `mailto:` adresine bağlantılar içerir. Bir bağlantıya tıkladığınızda adres varsayılan macOS tarayıcınıza veya e-posta uygulamanıza aktarılır.

Apple (Mac App Store dağıtımı ve Apple Standart EULA), GitHub (herkese açık dokümantasyon ve Issues barındırma) ve e-posta sağlayıcınız kendi bağımsız gizlilik politikalarına ve koşullarına tabidir. Geliştirici bu hizmetleri kontrol etmez ve Apple, GitHub veya e-posta sağlayıcıları adına gizlilik garantisi vermez.

### 9. Apple Gizlilik Bildirimi (`PrivacyInfo.xcprivacy`)

Uygulama paketinde bulunan `PrivacyInfo.xcprivacy` dosyası şunları doğru biçimde bildirir:
- `NSPrivacyTracking`: `false` (izleme alan adı yok)
- `NSPrivacyCollectedDataTypes`: boş (uygulama tarafından toplanan veri yok)
- `NSPrivacyAccessedAPITypes`:
  - `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1` — uygulama tercihleri ve başlangıç durumu)
  - `NSPrivacyAccessedAPICategoryFileTimestamp` (`C617.1`, `DDA9.1` — yerel yedek sıralaması ve kullanıcı seçimli dosya zaman damgaları)

### 10. Politika Güncellemeleri ve İletişim

Bu politikadaki güncellemeler yeni yürürlük tarihiyle https://github.com/EdipMangtay/App_Store_Journal/blob/main/PRIVACY.md adresinde yayımlanır.

Gizlilik soruları veya destek yazışmalarına erişim/silme talepleri için iletişim:
**Edip Mangtay** — [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)
