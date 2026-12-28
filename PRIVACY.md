# Logverna — Privacy Policy / Gizlilik Politikası ve KVKK Aydınlatma Metni

**Application / Uygulama:** Logverna (macOS)
**Developer & Data Controller / Geliştirici ve Veri Sorumlusu:** Edip Mangtay
**Official Contact (Support, Privacy & Security) / Resmî İletişim:** [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)
**Effective Date / Yürürlük Tarihi:** 18 December 2026 / 18 Aralık 2026
**Applies To / Kapsam:** Logverna 7.0.0 (Build 701) and later for macOS / macOS için Logverna 7.0.0 (Build 701) ve sonrası

[English](#english) · [Türkçe (Gizlilik Politikası ve KVKK Aydınlatma Metni)](#türkçe)

---

## English

### 1. Overview & Distinction Between App Storage and Support

Logverna is a native macOS trading journal and historical performance analytics application.

It is important to distinguish two completely separate contexts:

1. **Inside the Logverna macOS application:** All journal records you enter or attach are stored and processed **locally on your Mac**. The developer does **not** collect, receive, transmit, store, or have access to your journal data.
2. **Voluntary support communications outside the application:** If you voluntarily email the developer at [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com) or post on GitHub Issues, the developer receives only the personal or technical information that you choose to include in that message (such as your email address and message text).

Logverna contains:
- No developer-side collection of journal records, trades, balances, notes, screenshots, accounts, playbooks, or preferences.
- No mandatory user account, registration, or sign-in.
- No backend server and no developer-operated cloud database.
- No artificial intelligence and no machine learning.
- No analytics SDK, telemetry, or crash-reporting SDK that transmits data.
- No tracking and no advertising SDK.
- No broker connectivity, live market-data feed, or automated trade execution.
- No network entitlement (`com.apple.security.network.client` / `server`) in the macOS App Sandbox.

Logverna is a personal trading journal and historical performance analytics application. It does not provide investment advice, trading signals, brokerage services or personalized financial recommendations. Historical results do not guarantee future performance. It is intended strictly for personal record-keeping, educational self-review, and descriptive analysis of user-entered historical records; all trading and financial decisions remain solely the user's responsibility.

### 2. Local Data Processing Inside the Application

Data you choose to enter in Logverna may include trade dates and timestamps, instruments, prices, quantities, gross and net P&L, commissions and fees, user-entered risk amounts, strategies, playbook rules, checklists, retrospective reviews, daily plans, personal reflections, manual account records (starting balances, user-defined limits, manual deposit/withdrawal notes), attached screenshots, and application preferences (such as language, theme, and timezone).

All such data is processed **exclusively on your Mac** to display your journal, compute deterministic historical statistics, render local charts and PDF reports you request, and maintain local backups.

### 3. Local Storage, Financial Records & Screenshot Attachments

Logverna operates inside the macOS App Sandbox. Your SwiftData journal database (`Journal.store`), preferences, attached trade/playbook screenshots (stored inside the local SwiftData store and local media folder), and automatic recovery snapshots (`Journal-Backups/`) reside inside the application's local macOS sandbox container:

`~/Library/Containers/com.liquidityedge.journal/Data/Library/Application Support/LiquidityEdge/`

The internal bundle identifier (`com.liquidityedge.journal`) and subfolder name (`LiquidityEdge`) are preserved from pre-rebrand builds so existing local databases, backups, and container continuity remain intact without creating duplicate databases.

The developer cannot access, inspect, back up, or recover files stored on your Mac. Access protection depends on your macOS user account settings and system features (such as FileVault disk encryption).

### 4. Automatic Backups, Retention Options & Manual Backups

- **Automatic recovery snapshots:** When running a non-demo journal, Logverna creates at most one automatic daily JSON snapshot per day and creates pre-delete snapshots before trade or strategy deletion inside `Journal-Backups/`.
- **Retention options:** You can choose how many automatic snapshots to retain in **Settings → Data & Backups**: **Last 10**, **Last 20**, **Last 30 (default)**, **Last 60**, or **Unlimited** (`0`). When a finite limit is configured, older *automatic* snapshots beyond your chosen count are pruned locally (with a minimum floor of 5 automatic snapshots). When **Unlimited** is selected, automatic snapshots are not pruned and continue accumulating locally until you remove them or change the setting.
- **Manual backups:** Backups you trigger manually inside the app are **never** deleted automatically by the retention policy.
- **File permissions:** Local JSON recovery snapshots are written atomically with owner-only POSIX permissions (`0600`).

### 5. External Exports & User-Selected Storage Locations

Using the standard macOS save/open panels (`com.apple.security.files.user-selected.read-write`), you may export JSON backups, CSV files, or PDF reports to any location you choose (such as Documents, an external drive, or a cloud-synced folder like iCloud Drive or Dropbox).

Once you save a file outside the application's sandbox container, that file is under **your control** and governed by the storage medium, operating system backup tool (such as Time Machine), or third-party cloud service you chose. Logverna does not monitor, synchronize, transmit, or control files saved in user-selected external locations or operating-system backups.

### 6. Deleting Your Data

- **Within the app:** You can edit or delete individual trades, screenshots, strategies, reviews, notes, or cash-flow records at any time.
- **Deleting the local sandbox data:** Quit Logverna and remove the folder `~/Library/Containers/com.liquidityedge.journal` from your Mac. Moving the `.app` bundle to the Trash alone may not delete the sandbox container.
- **External backups and exports remain after uninstall:** **Uninstalling Logverna does not automatically delete** any JSON backups, CSV files, PDF reports, or copies you saved outside the application container or inside system backups (e.g., Time Machine). You are responsible for removing any external copies you no longer want.
- Standard file deletion removes files through macOS filesystem APIs; Logverna does not make hardware-level irreversible or cryptographic wipe guarantees.

### 7. Voluntary Support Communications, Purpose, Retention & International Transfer Notice

If you voluntarily contact the developer via email ([tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)) or GitHub Issues:

- **Separate from the app:** Support messages are completely separate from the application's local journal storage. Logverna never automatically attaches journal databases, financial records, or diagnostic logs to emails.
- **What not to send:** Routine support does **not** require financial records, real trade histories, account numbers, brokerage credentials, full private journal backups, or private screenshots. Please do not send them.
- **Purpose:** Information you voluntarily send by email is used solely to understand and respond to your support, privacy, or security inquiry.
- **Retention:** Support emails are retained only for as long as reasonably necessary to resolve your request and handle direct follow-up (unless longer retention is required by applicable law), after which they are deleted.
- **Access & deletion requests:** You may request access to, correction of, or deletion of your voluntary support correspondence at any time by emailing [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com).
- **Public GitHub Issues:** Anything posted on GitHub Issues is publicly visible and governed by GitHub's terms and privacy statement.
- **International Data Transfer Verification Notice (Gmail / GitHub):** Support email (`tradingmangtay@gmail.com`) is hosted on Google/Gmail infrastructure and optional public issue tracking is hosted on GitHub, Inc. infrastructure, both of which may process messages on servers located outside Turkey and/or your home jurisdiction. Cross-border transfer compliance (including under Turkish KVKK Article 9 or other applicable data-protection laws) requires independent legal verification by the developer and is **not** certified as legally complete by this document alone.

### 8. External Links & Third-Party Services

Logverna provides links to this Privacy Policy, the Support guide, the public GitHub repository, GitHub Issues, the Apple Standard EULA, and the support `mailto:` address. Clicking a link hands the URL to your default macOS web browser or mail application.

External platforms — including Apple (Mac App Store distribution and Apple Standard EULA), GitHub (hosting public documentation and Issues), Google/Gmail (developer support email host), and your email provider — operate independently under their own privacy policies and terms. The developer does not control those services and makes no privacy guarantees on behalf of Apple, GitHub, Google, or email providers.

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

Logverna, macOS için yerel bir işlem günlüğü ve geçmiş performans analizi uygulamasıdır.

İki ayrı durumu net biçimde ayırmak önemlidir:

1. **Logverna macOS uygulaması içinde:** Girdiğiniz veya eklediğiniz tüm günlük kayıtları **yalnızca kendi Mac'inizde** saklanır ve işlenir. Geliştirici günlük verilerinizi **toplamaz, almaz, iletmez, saklamaz ve bunlara erişemez**.
2. **Uygulama dışındaki gönüllü destek iletişimi:** Geliştiriciyle kendi isteğinizle [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com) üzerinden e-posta yoluyla veya GitHub Issues üzerinden iletişime geçerseniz, geliştirici yalnızca mesajınıza kendi eklediğiniz bilgileri (örneğin e-posta adresiniz ve mesaj metni) alır.

Logverna'da:
- İşlemler, bakiyeler, notlar, ekran görüntüleri, hesaplar, stratejiler veya tercihler dahil hiçbir günlük verisi geliştirici tarafından toplanmaz.
- Zorunlu kullanıcı hesabı, kayıt veya oturum açma yoktur.
- Harici sunucu (backend) ve geliştiriciye ait bulut veritabanı yoktur.
- Yapay zekâ ve makine öğrenmesi yoktur.
- Veri ileten analitik SDK'sı, telemetri veya çökme raporlama SDK'sı yoktur.
- İzleme ve reklam SDK'sı yoktur.
- Aracı kurum bağlantısı, canlı piyasa verisi akışı veya otomatik emir iletimi yoktur.
- macOS App Sandbox içinde ağ yetkisi (`com.apple.security.network.client` / `server`) yoktur.

Logverna, kişisel işlem günlüğü ve geçmiş performans analizi uygulamasıdır. Yatırım tavsiyesi, işlem sinyali, aracılık hizmeti veya kişiselleştirilmiş finansal öneri sunmaz. Geçmiş sonuçlar gelecekteki performansı garanti etmez. Uygulama yalnızca kişisel kayıt tutma, eğitim amaçlı geriye dönük inceleme ve kullanıcının kendi girdiği geçmiş kayıtların betimleyici analizi içindir; tüm finansal kararların sorumluluğu yalnızca kullanıcıya aittir.

### 2. Uygulama İçi Yerel Veri İşleme

Logverna'ya girmeyi seçtiğiniz veriler şunları içerebilir: işlem tarih ve saatleri, enstrümanlar, fiyatlar, miktarlar, brüt ve net K/Z, komisyon ve masraflar, kullanıcı tarafından girilen risk tutarları, stratejiler, playbook kuralları, kontrol listeleri, geriye dönük incelemeler, günlük planlar, kişisel değerlendirmeler, manuel hesap kayıtları (başlangıç bakiyeleri, kullanıcı tanımlı limitler, para yatırma/çekme notları), eklenen ekran görüntüleri ve uygulama tercihleri (dil, tema, saat dilimi).

Bu verilerin tamamı **yalnızca Mac'inizde** işlenir; günlüğünüzü görüntülemek, deterministik geçmiş istatistikleri hesaplamak, istediğiniz yerel grafik ve PDF raporlarını üretmek ve yerel yedekler almak için kullanılır.

### 3. Yerel Depolama, Finansal Kayıtlar ve Ekran Görüntüsü Ekleri

Logverna, macOS App Sandbox içinde çalışır. SwiftData günlük veritabanınız (`Journal.store`), tercihleriniz, eklenen işlem/playbook ekran görüntüleri (yerel SwiftData deposu ve yerel medya klasörü içinde) ve otomatik kurtarma yedekleri (`Journal-Backups/`) Mac'inizdeki sandbox kapsayıcısında saklanır:

`~/Library/Containers/com.liquidityedge.journal/Data/Library/Application Support/LiquidityEdge/`

Dahili paket kimliği (`com.liquidityedge.journal`) ve alt klasör adı (`LiquidityEdge`), uygulamanın önceki sürümlerinden veya test yapılarından geçiş yapan kullanıcıların mevcut yerel günlüklerini ve yedeklerini veri kaybı olmadan koruyabilmesi için teknik uyumluluk amacıyla sabit tutulmuştur.

Geliştirici Mac'inizdeki dosyalara erişemez, bunları inceleyemez, yedekleyemez veya kurtaramaz. Verilerin korunması macOS kullanıcı hesabınıza ve sistem özelliklerine (örneğin FileVault disk şifrelemesi) bağlıdır.

### 4. Otomatik Yedekler, Saklama Seçenekleri ve Manuel Yedekler

- **Otomatik kurtarma yedekleri:** Demo olmayan bir günlükte Logverna, `Journal-Backups/` klasöründe günde en fazla bir otomatik günlük JSON yedeği ve işlem/strateji silme işlemlerinden önce otomatik silme öncesi yedek oluşturur.
- **Saklama seçenekleri:** **Ayarlar → Veri ve Yedekler** bölümünden kaç adet otomatik yedeğin tutulacağını seçebilirsiniz: **Son 10**, **Son 20**, **Son 30 (varsayılan)**, **Son 60** veya **Sınırsız** (`0`). Sınırlı bir değer seçildiğinde, seçtiğiniz sayıyı aşan en eski *otomatik* yedekler yerelde temizlenir (en az 5 otomatik yedek korunur). **Sınırsız** seçildiğinde otomatik yedekler silinmez ve siz kaldırana veya ayarı değiştirene kadar yerelde birikmeye devam eder.
- **Manuel yedekler:** Uygulama içinden manuel oluşturduğunuz yedekler saklama politikası tarafından **asla** otomatik silinmez.
- **Dosya izinleri:** Yerel JSON kurtarma yedekleri atomik olarak ve yalnızca sahibinin erişebileceği POSIX izinleriyle (`0600`) yazılır.

### 5. Harici Dışa Aktarımlar ve Kullanıcının Seçtiği Konumlar

Standart macOS kaydetme/açma pencereleriyle (`com.apple.security.files.user-selected.read-write`) JSON yedeklerini, CSV dosyalarını veya PDF raporlarını dilediğiniz bir konuma (Belgeler, harici disk veya iCloud Drive/Dropbox gibi bulutla eşitlenen bir klasör) kaydedebilirsiniz.

Uygulama kapsayıcısı dışına kaydedilen bir dosya tamamen **sizin kontrolünüzdedir** ve seçtiğiniz depolama ortamına, işletim sistemi yedekleme aracına (örneğin Time Machine) veya üçüncü taraf bulut hizmetine tabidir. Logverna, harici konumlara veya işletim sistemi yedeklerine kaydedilen dosyaları izlemez, eşitlemez, iletmez veya kontrol etmez.

### 6. Verilerinizi Silme

- **Uygulama içinde:** Tek tek işlemleri, ekran görüntülerini, stratejileri, incelemeleri, notları veya nakit akışı kayıtlarını dilediğiniz zaman düzenleyebilir veya silebilirsiniz.
- **Yerel sandbox verilerini silme:** Logverna'dan çıkın ve Mac'inizdeki `~/Library/Containers/com.liquidityedge.journal` klasörünü silin. Yalnızca `.app` paketini Çöp Sepeti'ne taşımak sandbox kapsayıcısını silmeyebilir.
- **Uygulama kaldırıldıktan sonra kalan harici yedekler:** **Logverna'yı kaldırmak**, uygulama kapsayıcısı dışına kaydettiğiniz veya sistem yedeklerinde (örneğin Time Machine) bulunan JSON yedeklerini, CSV dosyalarını veya PDF raporlarını **otomatik olarak silmez**. Artık tutmak istemediğiniz harici kopyaları kendiniz silmeniz gerekir.
- Standart dosya silme işlemi macOS dosya sistemi API'leri üzerinden çalışır; Logverna donanım düzeyinde geri döndürülemez veya kriptografik silme garantisi vermez.

### 7. Gönüllü Destek İletişimi İçin 6698 Sayılı KVKK Aydınlatma Metni

Logverna macOS uygulamasının kendisi herhangi bir kişisel veriyi geliştiriciye iletmez. Aşağıdaki 6698 sayılı Kişisel Verilerin Korunması Kanunu (**KVKK**) m. 10 kapsamındaki aydınlatma metni **yalnızca** geliştiriciye gönüllü olarak e-posta ([tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)) veya isteğe bağlı GitHub Issues üzerinden ilettiğiniz destek, gizlilik ve güvenlik başvuruları için geçerlidir:

- **Veri Sorumlusu Kimliği ve İletişim:**
  - **Veri Sorumlusu:** Edip Mangtay (Bireysel Yazılım Geliştiricisi)
  - **İletişim E-postası:** [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)
- **İşlenen Kişisel Veri Kategorileri (Yalnızca Tarafınızca Paylaşıldığı Ölçüde):**
  - İletişim ve kimlik verileri (e-posta adresiniz, iletinizde belirttiyseniz ad-soyad veya GitHub kullanıcı adınız),
  - Talep ve teknik destek verileri (mesaj içeriğiniz, paylaştığınız sürüm/macOS bilgisi ve gönüllü eklediğiniz demo ekran görüntüleri).
  - *Önemli Hatırlatma:* Rutin destek için gerçek finansal kayıtlar, işlem geçmişi, hesap numaraları, aracı kurum giriş bilgileri, tam kişisel günlük yedekleri veya özel ekran görüntüleri **gerekmez**; lütfen paylaşmayınız.
- **Kişisel Verilerin İşlenme Amaçları:**
  - Teknik destek taleplerinin ve hata bildirimlerinin incelenip yanıtlanması,
  - Güvenlik açığı bildirimlerinin değerlendirilmesi,
  - KVKK ve gizlilik başvurularının yürütülmesi ve sonuçlandırılması,
  - Doğrudan takip yazışmalarının yönetilmesi.
- **Toplama Yöntemi ve Hukuki Sebepler (KVKK m. 5):**
  - Veriler yalnızca tarafınızca gönderilen e-posta veya isteğe bağlı olarak açtığınız herkese açık GitHub Issues kayıtları aracılığıyla elektronik ortamda elde edilir.
  - İşleme faaliyetleri; ilgili kişinin temel hak ve özgürlüklerine zarar vermemek kaydıyla veri sorumlusunun meşru menfaatleri için veri işlenmesinin zorunlu olması (**KVKK m. 5/2-f**), bir hakkın tesisi, kullanılması veya korunması için veri işlemenin zorunlu olması (**KVKK m. 5/2-e**), veri sorumlusunun hukuki yükümlülüğünü yerine getirebilmesi için zorunlu olması (**KVKK m. 5/2-ç**), kullanım/destek ilişkisinin ifasıyla doğrudan ilgili olması (**KVKK m. 5/2-c**) ve kullanıcının kendi talebiyle isteğe bağlı ek içerik paylaşması hâlinde açık rıza (**KVKK m. 5/1**) hukuki sebeplerine dayanır.
- **Alıcı Grupları:**
  - Gönüllü destek e-postaları bakımından e-posta altyapı hizmet sağlayıcısı (**Google LLC / Gmail**),
  - Kullanıcının kendi tercihiyle herkese açık hata bildirimi oluşturması hâlinde platform sağlayıcısı (**GitHub, Inc.** — herkese açık ortam),
  - Yalnızca yasal zorunluluk bulunması hâlinde yetkili kamu kurum ve kuruluşları.
- **Yurt Dışına Veri Aktarımı Uyarısı (KVKK m. 9 — Geliştirici Doğrulama Notu):**
  - Destek e-posta adresi (`tradingmangtay@gmail.com`) Google/Gmail altyapısında, isteğe bağlı herkese açık hata takip sistemi ise GitHub altyapısında barındırılmaktadır. Bu nedenle gönüllü destek yazışmaları Türkiye dışındaki sunucularda işlenebilir ve saklanabilir.
  - **Hukuki Doğrulama Uyarısı:** 6698 sayılı KVKK'nın 9. maddesi kapsamında yurt dışına aktarım şartlarına (yeterlilik kararı, standart sözleşme bildirimi veya arızi/istisnai aktarım koşulları) tam uyum, geliştirici tarafından güncel KVK Kurulu düzenlemeleri çerçevesinde bağımsız hukuki inceleme ile doğrulanmalıdır. Bu aydınlatma metni, Google/Gmail veya GitHub üzerinden yapılan yurt dışı aktarımlar için kesin hukuki uyum garantisi veya sertifikası niteliği taşımaz.
- **Saklama Süresi ve İmha:**
  - Gönüllü destek e-postaları yalnızca talebinizin çözülmesi ve doğrudan takibinin tamamlanması için makul süre boyunca (veya mevzuattan doğan zorunlu saklama/zamanaşımı süresi boyunca) saklanır; işleme amacı ortadan kalktığında silinir.
- **KVKK Madde 11 Kapsamındaki Haklarınız:**
  6698 sayılı Kanun'un 11. maddesi uyarınca veri sorumlusuna başvurarak:
  1. Kişisel verilerinizin işlenip işlenmediğini öğrenme,
  2. İşlenmişse buna ilişkin bilgi talep etme,
  3. İşlenme amacını ve bunların amacına uygun kullanılıp kullanılmadığını öğrenme,
  4. Yurt içinde veya yurt dışında aktarıldığı üçüncü kişileri bilme,
  5. Eksik veya yanlış işlenmiş olması hâlinde düzeltilmesini isteme,
  6. KVKK m. 7'de öngörülen şartlar çerçevesinde silinmesini veya yok edilmesini isteme,
  7. (5) ve (6) numaralı bentler uyarınca yapılan işlemlerin verilerin aktarıldığı üçüncü kişilere bildirilmesini isteme,
  8. İşlenen verilerin münhasıran otomatik sistemler vasıtasıyla analiz edilmesi suretiyle aleyhinize bir sonucun ortaya çıkmasına itiraz etme *(Logverna böyle bir otomatik profilleme yapmaz)*,
  9. Kanuna aykırı olarak işlenmesi sebebiyle zarara uğramanız hâlinde zararın giderilmesini talep etme
  haklarına sahipsiniz.
- **Başvuru Usulü:**
  KVKK m. 11 kapsamındaki taleplerinizi, *Veri Sorumlusuna Başvuru Usul ve Esasları Hakkında Tebliğ* uyarınca kimliğinizi doğrulayacak temel bilgiler (ad-soyad, iletişim e-postası) ve açık talep açıklamasıyla birlikte **[tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)** adresine iletebilirsiniz. Başvurular, talebin niteliğine göre en kısa sürede ve **en geç 30 gün içinde** ücretsiz olarak (işlemin ayrıca bir maliyet gerektirmesi hâlinde Kişisel Verileri Koruma Kurulu tarafından belirlenen tarifedeki ücret karşılığında) sonuçlandırılır.

### 8. Harici Bağlantılar ve Üçüncü Taraf Hizmetler

Logverna; bu Gizlilik Politikasına, Destek kılavuzuna, herkese açık GitHub deposuna, GitHub Issues'a, Apple Standart EULA'ya ve destek `mailto:` adresine bağlantılar içerir. Bir bağlantıya tıkladığınızda adres varsayılan macOS tarayıcınıza veya e-posta uygulamanıza aktarılır.

Apple (Mac App Store dağıtımı ve Apple Standart EULA), GitHub (herkese açık dokümantasyon ve Issues barındırma), Google/Gmail (destek e-posta altyapısı) ve kendi e-posta sağlayıcınız bağımsız gizlilik politikalarına ve koşullarına tabidir. Geliştirici bu hizmetleri kontrol etmez ve Apple, GitHub, Google veya e-posta sağlayıcıları adına gizlilik garantisi vermez.

### 9. Apple Gizlilik Bildirimi (`PrivacyInfo.xcprivacy`)

Uygulama paketinde bulunan `PrivacyInfo.xcprivacy` dosyası şunları doğru biçimde bildirir:
- `NSPrivacyTracking`: `false` (izleme alan adı yok)
- `NSPrivacyCollectedDataTypes`: boş (uygulama tarafından toplanan veri yok)
- `NSPrivacyAccessedAPITypes`:
  - `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1` — uygulama tercihleri ve başlangıç durumu)
  - `NSPrivacyAccessedAPICategoryFileTimestamp` (`C617.1`, `DDA9.1` — yerel yedek sıralaması ve kullanıcı seçimli dosya zaman damgaları)

### 10. Politika Güncellemeleri ve İletişim

Bu politikadaki güncellemeler yeni yürürlük tarihiyle https://github.com/EdipMangtay/App_Store_Journal/blob/main/PRIVACY.md adresinde yayımlanır.

Gizlilik soruları veya KVKK kapsamındaki başvurular için iletişim:
**Edip Mangtay** — [tradingmangtay@gmail.com](mailto:tradingmangtay@gmail.com)
