# Mac App Store Yayınlama Kılavuzu — LIQUIDITY EDGE

Bu belge yalnızca özel kaynak deposundadır. Kod tabanı Mac App Store teknik gereksinimlerinin tamamıyla uyumludur:
- **App Sandbox:** `LiquidityEdge/Resources/LiquidityEdge.entitlements` (`com.apple.security.app-sandbox = true`, `com.apple.security.files.user-selected.read-write = true`)
- **Privacy Manifest:** `LiquidityEdge/Resources/PrivacyInfo.xcprivacy` (`NSPrivacyTracking = false`, `UserDefaults: CA92.1`, `FileTimestamp: C617.1, DDA9.1`)
- **Export Compliance:** `LiquidityEdge/Resources/Info.plist` (`ITSAppUsesNonExemptEncryption = false`)
- **Dil / Kategori / Evrensel İkili:** `CFBundleDevelopmentRegion = tr`, `LSApplicationCategoryType = public.app-category.finance`, `arm64 + x86_64`, `LSMinimumSystemVersion = 14.0`

## 1. Xcode'dan Yükleme (Önerilen)
1. `macos/LiquidityEdge.xcodeproj` projesini Xcode'da açın.
2. **LiquidityEdge** hedefi → **Signing & Capabilities** sekmesinde **Team** olarak kendi Apple Developer hesabınızı seçin (`Automatically manage signing` açık kalabilir).
3. Bundle Identifier (`com.liquidityedge.journal`) App Store Connect'te müsait değilse kendi alan adınızla (ör. `com.edipmangtay.liquidityedge`) güncelleyin.
4. Üst menüden **Product → Archive** seçin, açılan **Organizer** penceresinde **Distribute App → App Store Connect → Upload** adımlarını tamamlayın.

Alternatif komut satırı arşivi:
```bash
cd macos
DEVELOPMENT_TEAM=<TEAM_ID> bash Scripts/archive-appstore.sh 6.4.2
```

## 2. App Store Connect Zorunlu Alanları
- **Privacy Policy URL:** `https://github.com/EdipMangtay/Trading_journals#gizlilik-politikası--destek-privacy-policy--support`
- **Support URL:** `https://github.com/EdipMangtay/Trading_journals#gizlilik-politikası--destek-privacy-policy--support`
- **App Privacy (Data Collection):** *Data Not Collected* (Hiçbir veri toplanmaz, %100 çevrimdışı).
- **App Review Notes (Apple inceleme ekibi için kopyala-yapıştır metni):**
  > Liquidity Edge is a 100% offline personal trading journal and historical execution analytics workstation developed by Edip Mangtay. It does not connect to any broker, execute orders, require user accounts, collect personal data, or provide financial/investment advice; all analytics and on-device statistics operate solely on the user's own manually entered or imported trade records. To quickly explore all views and features with sample trades during review, click "Ayrı demoyu incele" (Explore isolated demo) from Dashboard or Settings.
