# Plan ve sistem mimarisi

> İlk karar: 3 Aralık 2026 sabah (tokenize fon payı kredisi). **Ürün kararı: 3 Aralık 2026 öğleden sonra, "birleşik Vaultline".** Bu repo kickoff'tan (2 Aralık 19:00) sonra açılmış template fork'udur. 1 Aralık'taki hazırlık prototipi kullanılmadı ve repoya alınmadı.
> Uzun vadeli yol haritası: [ROADMAP.md](./ROADMAP.md).

## Fikir: Vaultline

**Bankanın Avalanche üzerinde işlettiği, hane halkının birikimine karşı TL kredi hattı.** Ayşe'nin yastık altı veya bankadaki altını, para piyasası fonu payları ve AVAX'ı var. Ay sonu nakit sıkışınca bugün iki yolu var: kredi kartı borcunu döndürmek ya da altını bozdurmak. Vaultline'da birikimini rehin gösterir, TL'yi anında çeker, altını satmadan kalır. Fiyat düşüp kredi riskli hale gelirse bankanın risk masası borcun en fazla yarısını kapatıp karşılığı kadar teminatı sabit bir bonusla alır. Kalan altın Ayşe'nindir.

- **TL bankanın defterinde kalır.** Kredi ödemesi tokenize TL mevduatıyla (`tTRY`) yapılır. Kripto ile ödeme yasağına (Nisan 2021) takılmaz: kripto ödeme aracı değil, AVAX sadece teminatlardan biri.
- **Teminat izinli token'dır.** Dijital altın ve fon payı KYC allowlist'i ile birlikte gelir. Likidatör de allowlist'te olmak zorunda.
- **Altın zincirde rezerv kanıtlı.** Custodian'ın beyan ettiği gram sayısının üstünde token basılamaz.

Track'ler: `rwa` (ana), `lending`.

### Neden şimdi (doğrulanmış)
- Takasbank'ın blokzincir tabanlı altın transfer sistemi BiGA 2019'dan beri çalışıyor, altın Darphane'de saklanıyor, Ziraat, VakıfBank, Garanti BBVA, Kuveyt Türk gibi bankalar bağlı.
- Hazine ve Maliye Bakanlığı 2026/1 sayılı tebliği (29 Temmuz 2026) dijital kıymetli maden çerçevesini getirdi.
- BDDK düzenlemesi altın depo hesaplarını ve fon paylarını kredi teminatı olarak sayıyor; perakende altın teminatlı kredi ise Türkiye'de niş (örneğin TEB'in kadın girişimcilere 30 bin TL'ye kadar ürünü).
- BES teminatlı kredi 2024'te başladı: "birikime karşı kredi" düzenleyicinin kabul ettiği bir yön.
- TBB verisi (tek kaynak): Eylül 2026'da 190.399 kişi kredi kartı borcu nedeniyle yasal takibe girdi.
- Karşılaştırma: Hindistan'da altın teminatlı kredi pazarı ≈ ₹19 lakh crore (Mart 2026).

### Puanlama kriterlerine göre

| Kriter | Ağırlık | Karşılık |
|---|---|---|
| Technical Execution & Security | 25 | Kredi havuzu (ERC-4626), ölçeklenmiş borç + faiz endeksi, sağlık faktörü, kısmi likidasyon, rezerv kanıtı, bileşik oracle. 63 Foundry testi |
| Market Need & Problem | 20 | Somut kullanıcı (Ayşe) ve somut alternatifler (kart borcu, altın bozdurma). Doğrulanmış veri, kaynaklı |
| Avalanche Integration | 20 | Fuji C-Chain, canlı Chainlink AVAX/USD, ~1 sn finality uygulamada ölçülüp gösteriliyor. Katman C: bankanın izinli L1'i |
| Business | 10 | Banka için yeni bir kredi ürünü: borç faizi + %10 reserve factor, kodda var |
| UI/UX | 10 | Tek sayfa, dört rol: müşteri, hazine, risk masası, rezervler. Tx başına finality süresi ve Snowtrace linki |
| Pitching | 10 | Ayşe hikâyesi, canlı likidasyon demosu |

## Kapsam katmanları

### Katman A: Çekirdek ✅ (3 Aralık)
- `TestTRY` (tokenize TL mevduatı, mock, faucet), `GoldToken` (dijital altın + rezerv kanıtı, BiGA yerine mock), `RWAToken` (para piyasası fonu payı, mock)
- `NavOracle` × 3 (altın TL/g, fon NAV, USD/TRY), `ComposedOracle` (Chainlink AVAX/USD × USD/TRY)
- `LendingPool`: TL kredi, çoklu teminat, kinkli faiz modeli (%30 taban, %80 kullanımda %42)
- Foundry testleri: 63 test, likidasyon senaryosu dahil

### Katman B: Canlı ürün ✅ (3 Aralık)
- Fuji'de deploy + Snowtrace doğrulaması (tüm kontratlar)
- Demo akışı zincirde: onboard → 100 g altın rehin → 436.500 TL kredi → altın %15 düşer → likidasyon
- Next.js frontend, Vercel'de canlı: https://vaultline-beryl.vercel.app

### Katman C: Bankanın izinli L1'i + ICTT (stretch, L1 bonusu)
**Karar noktası: 4 Aralık 12:00.**
- Builder Console ile Fuji'de izinli L1 ("bank chain"), `txAllowList` ile sadece KYC'li adresler
- Altın token L1'de basılır, ICTT ile C-Chain'e köprülenip havuzda teminat olur
- Risk: managed testnet node'ları birkaç gün sonra kapanıyor. Jürilemeye kadar RPC açık kalmalı

### Kesilenler (yol haritasında)
- Deprem/afet modu (acil durumda faizsiz kredi): hassas konu, ana hikâye yapılmadı
- eERC gizli bakiyeler, gerçek BiGA ve Chainlink XAU entegrasyonu

## Sistem mimarisi

```mermaid
flowchart LR
    subgraph Browser
      UI[Next.js frontend<br/>Vercel]
      W[Core / MetaMask / WalletConnect]
    end
    subgraph Fuji C-Chain
      POOL[LendingPool<br/>vlTRY ERC-4626]
      TL[TestTRY<br/>tokenize TL]
      GOLD[GoldToken<br/>allowlist + rezerv]
      FUND[RWAToken<br/>fon payı]
      GO[NavOracle altın TL/g]
      NO[NavOracle fon NAV]
      UT[NavOracle USD/TRY]
      CO[ComposedOracle AVAX/TRY]
      CL[Chainlink AVAX/USD]
      WAVAX[WAVAX]
    end
    UI --> W --> POOL
    POOL <--> TL
    POOL <--> GOLD
    POOL <--> FUND
    POOL <--> WAVAX
    POOL --> GO
    POOL --> NO
    POOL --> CO
    CO --> CL
    CO --> UT
```

### Kontrat sorumlulukları

| Kontrat | Sorumluluk | Kim çağırır |
|---|---|---|
| `LendingPool` | Hazineden tTRY alır, vlTRY pay basar. Teminat tutar, TL kredi verir, faiz biriktirir, likidasyonu yürütür | Hazine, müşteri, risk masası, risk admini |
| `GoldToken` | 1 token = 1 gram. Allowlist + `reserveGrams` üstünde mint yok, `backingRatio()` herkese açık | Custodian (attest), issuer (mint), müşteri |
| `RWAToken` | Para piyasası fonu payı, her transferde allowlist kontrolü | Issuer, müşteri |
| `NavOracle` | Chainlink arayüzlü yayıncı (altın, NAV, USD/TRY). Sadece sahibi yayınlar | Bankanın risk masası (testnet'te deployer) |
| `ComposedOracle` | İki feed'i çarpar, eski olan zaman damgasını raporlar | Havuz okur |
| `TestTRY` | 6 ondalıklı tokenize TL, saatte bir 100.000 TL faucet | Herkes |

### Parametreler

| Teminat | LTV | Likidasyon eşiği | Bonus | Fiyat yaşı |
|---|---|---|---|---|
| Altın (tGOLD) | %75 | %85 | %5 | 3 gün |
| Fon payı (tPPF) | %85 | %90 | %3 | 3 gün |
| AVAX (WAVAX) | %50 | %65 | %10 | 3 gün |

Close factor %50, reserve factor %10.

## Takvim

| Zaman | Hedef |
|---|---|
| 3 Ara | ✅ Kontratlar, testler, Fuji deploy + doğrulama, demo tx'leri, frontend |
| 4 Ara 12:00 | **Katman C kararı** |
| 4 Ara 13:00 | Pre-hackathon formu (takım sayfası). Senin işin |
| 4 Ara akşam | Feature freeze, demo videosu (≤2,5 dk) |
| 5 Ara 16:00 | `node scripts/check-submission.mjs` temiz |
| 5 Ara 16:30 (13:30Z) | Teslim kapanır. Teslimi sen yaparsın |
