# Plan ve sistem mimarisi

> Karar tarihi: 3 Aralık 2026. Bu repo, kickoff'tan (2 Aralık 19:00) sonra açılmış template fork'udur. 1 Aralık'taki hazırlık prototipi kullanılmadı ve repoya alınmadı. Fikir aynı, kod burada sıfırdan yazılıyor.

## Fikir: Vaultline (çalışma adı)

**Tokenize fon paylarına karşı stablecoin kredi hattı.** Tokenize para piyasası fonu (MMF) veya hazine bonosu payı tutan bir kurum, payı satmadan teminat gösterip stablecoin borçlanır. Kredi verenler faiz kazanır. Varlığın uyum kuralları onunla birlikte gelir: teminatı sadece allowlist'teki cüzdanlar yatırabilir, tutabilir ve likide edebilir.

Track'ler: `rwa` (ana), `lending`.

### Neden bu fikir (puanlamaya göre)

| Kriter | Ağırlık | Bu fikir nasıl karşılıyor |
|---|---|---|
| Technical Execution & Security | 25 | Kredi havuzu, faiz endeksi, sağlık faktörü, likidasyon. Hepsi test edilebilir ve bilinen risklere (reentrancy, oracle, first-depositor, rounding) somut cevap var |
| Market Need & Problem | 20 | Somut kullanıcı: tokenize fon tutan ve satmadan nakit isteyen hazine yöneticisi. Avalanche'ta ~1,7 milyar $ RWA var ama DeFi TVL ~426 milyon $ |
| Avalanche Integration | 20 | Plan A: Fuji C-Chain, gerçek Chainlink feed'i (orta-iyi puan). Plan B: issuer'ın izinli L1'i + ICTT (tam puan + L1 bonusu) |
| Business | 10 | Borç faizinden %10 reserve factor, kodda var |
| UI/UX | 10 | Tek sayfa: onboard, yatır, borçlan, risk masası |
| Innovation | 5 | Uyum kuralı teminatla birlikte taşınıyor (allowlist'li likidatör) |

## Kapsam katmanları

Her katman tek başına çalışan, deploy edilmiş bir ürün bırakır. Bir sonrakine sadece öncekisi Fuji'de canlıyken geçilir.

### Katman A: Çekirdek (zorunlu, hedef 3 Aralık gece)
Fuji C-Chain üzerinde:
- `RWAToken`: allowlist'li tokenize fon payı (her transferde uyum kontrolü)
- `NavOracle`: fon yöneticisinin yayınladığı NAV (Chainlink `AggregatorV3Interface` uyumlu)
- `LendingPool`: kredi verenler için ERC-4626 kasa, çoklu teminat, faiz modeli, sağlık faktörü, kısmi likidasyon
- Gerçek Chainlink AVAX/USD feed'i ile WAVAX teminatı
- `TestUSDC`: faucet'li test stablecoin (mock, açıkça beyan edilecek)
- Foundry testleri: para hareket ettiren her fonksiyon, başarısız yollar dahil

### Katman B: Canlı ürün (zorunlu, hedef 4 Aralık öğlen)
- Next.js + wagmi frontend, Vercel'de canlı
- Fuji'de deploy + Snowtrace doğrulaması
- Demo işlemleri zincirde, README 3.1/3.2 ve `hackathon.json` güncel

### Katman C: Issuer L1 + ICTT (stretch, L1 bonusu +5)
**Karar noktası: 4 Aralık 12:00.** A ve B canlı değilse C'ye başlanmaz.
- Builder Console ile Fuji'de izinli bir L1 ("issuer chain"): `txAllowList` ile sadece KYC'li adresler işlem yapabilir, issuer kendi validator'ını yönetir
- Fon payı L1'de basılır; ICTT ile C-Chain'e köprülenip havuzda teminat olur
- Demoda L1'de gerçek işlem: KYC + mint + köprüleme
- Neden C-Chain değil: zincir seviyesinde uyum (izinsiz cüzdan L1'de hiç işlem gönderemez), issuer kontrollü validator seti, kurumsal gizlilik
- Risk: managed testnet node'ları 3 gün sonra kapanıyor. 4 Aralık'ta kurulursa 7 Aralık'a kadar yaşar. Jürilemeye kadar RPC açık kalmalı

### Katman D: Kesildi
- eERC gizli ödemeler: gizli transfer başına ~947k gas, SDK riski, katman C ile aynı zamanı yer. Yol haritasında bırakıldı
- Boundless ZK: zaman yok

## Sistem mimarisi

```mermaid
flowchart LR
    subgraph Browser
      UI[Next.js frontend<br/>Vercel]
      W[Core / MetaMask]
    end
    subgraph Fuji C-Chain
      POOL[LendingPool<br/>ERC-4626 + borçlanma]
      RWA[RWAToken<br/>allowlist]
      NAV[NavOracle]
      USDC[TestUSDC]
      CL[Chainlink AVAX/USD]
      WAVAX[WAVAX]
    end
    subgraph Issuer L1 - Katman C
      RWAL1[Fon payı<br/>txAllowList]
      HOME[ICTT TokenHome]
    end
    UI --> W --> POOL
    UI -. okuma .-> POOL
    POOL --> NAV
    POOL --> CL
    POOL <--> RWA
    POOL <--> USDC
    POOL <--> WAVAX
    RWAL1 --> HOME -- ICM --> RWA
```

### Kontrat sorumlulukları

| Kontrat | Sorumluluk | Kim çağırır |
|---|---|---|
| `LendingPool` | Kredi verenden tUSDC alır, pay basar (ERC-4626). Teminat tutar, borç verir, faiz biriktirir, likidasyonu yürütür | Kredi veren, borçlu, likidatör, risk admini |
| `RWAToken` | Fon payı. `_update` içinde gönderen ve alıcının allowlist'te olmasını zorunlu kılar | Issuer (mint, allowlist), herkes (transfer, kurallar dahilinde) |
| `NavOracle` | Fon yöneticisinin günlük NAV'ı. Havuz sadece arayüze bağlı, prodüksiyonda Chainlink NAV feed'iyle değişir | Fon yöneticisi |
| `TestUSDC` | 6 ondalıklı test stablecoin, saatte bir faucet | Herkes |

### Ana akış: borçlanma
1. Borçlu onboard olur: issuer allowlist'e ekler, fon payı basılır (testnet'te `demoOnboard()` ile kendisi)
2. `depositCollateral(tMMF, miktar)`: `RWAToken` transferi havuzun da allowlist'te olduğunu kontrol eder
3. `borrow(miktar)`: faiz biriktirilir, ölçeklenmiş borç yazılır, teminat değeri × LTV ≥ borç kontrol edilir, tUSDC gönderilir
4. NAV düşerse sağlık faktörü < 1 olur, allowlist'teki bir likidatör `liquidate` ile borcun en fazla %50'sini öder, teminatı %3 bonusla alır

### Tasarım kararları
- **Tek borç varlığı, çok teminat:** izole havuz değil ama risk parametreleri teminat başına (LTV, eşik, bonus, staleness, cap)
- **Ölçeklenmiş borç + endeks (Aave/Compound deseni):** her kullanıcıyı tek tek güncellemeden faiz
- **Oracle arayüzü sabit:** NAV ve AVAX aynı `AggregatorV3Interface` üzerinden. Mock'tan gerçeğe geçiş konfigürasyon değişikliği
- **Uyum token'da, havuzda değil:** havuz, RWA kuralını bilmeden saygı gösterir. Gerçek DS-Token/BUIDL böyle çalışıyor

## Takvim

| Zaman | Hedef |
|---|---|
| 3 Ara (bugün) | Fork, plan, kontratlar + testler, deploy script, frontend iskeleti |
| 3 Ara gece | Faucet → Fuji deploy + doğrulama |
| 4 Ara 12:00 | Frontend Vercel'de, demo işlemleri zincirde. **Katman C kararı** |
| 4 Ara 13:00 | Pre-hackathon formu (takım sayfası). Senin işin |
| 4 Ara akşam | Feature freeze, README 8.1 risk tablosu, demo videosu |
| 5 Ara 16:00 | `node scripts/check-submission.mjs` temiz, teslim bloğu hazır |
| 5 Ara 16:30 | Teslim kapanır. Teslimi sen yaparsın |
