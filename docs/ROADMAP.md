# Vaultline yol haritası

> 3 Aralık 2026. Hackathon sürümü testnet demosudur. Aşağıdaki aşamalar bir bankayla pilot yapılırsa izlenecek yolu anlatır. Tarihler hedeftir, söz değildir. Her aşamanın "bitti" ölçütü vardır.

## Aşama 0: Hackathon (2–5 Aralık 2026) ✅ büyük kısmı tamam

**Amaç:** Ürünün çekirdeğinin uçtan uca, zincirde çalıştığını göstermek.

| İş | Durum |
|---|---|
| TL kredi havuzu (ERC-4626, faiz endeksi, sağlık faktörü, kısmi likidasyon) | ✅ Fuji'de, doğrulanmış |
| Dijital altın token + zincir üstü rezerv kanıtı | ✅ |
| Para piyasası fonu payı (allowlist'li) | ✅ |
| AVAX teminatı: canlı Chainlink AVAX/USD × USD/TRY | ✅ |
| Demo akışı zincirde (onboard → kredi → fiyat düşüşü → likidasyon) | ✅ 9 tx |
| Frontend: müşteri, hazine, risk masası, rezervler | ✅ Vercel |
| Bankanın izinli L1'i + ICTT köprüsü | ⏳ 4 Aralık 12:00 kararı |
| Demo videosu, teslim | ⏳ ekip |

**Bitti ölçütü:** Jüri canlı siteden cüzdan bağlayıp altın rehin verip kredi çekebiliyor; likidasyon tx'leri Snowtrace'te.

## Aşama 1: Testnet sertleştirme (Aralık 2026 – Ocak 2027)

**Amaç:** Bir bankanın teknik ekibine gösterilecek seviyeye getirmek.

1. **Oracle'lar gerçek kaynaklara:**
   - Altın: Chainlink XAU/USD (Avalanche mainnet'te var, Fuji'de adresi doğrulanamadı) × USD/TRY. Alternatif: bankanın kendi BiGA fiyatını imzalı yayınlaması.
   - Fon NAV: TEFAS'taki günlük fiyat, portföy yöneticisinin imzasıyla.
   - USD/TRY: Chainlink TRY/USD feed'i varsa o, yoksa TCMB kuru + imzalı yayıncı.
   - İki kaynaklı fiyat ve sapma sınırı (circuit breaker): iki kaynak %2'den fazla ayrışırsa yeni kredi durur.
2. **Rezerv kanıtı:** custodian beyanını Chainlink Proof of Reserve feed'ine bağlamak; rezerv < arz olursa havuz altın teminatını otomatik `disable` eder.
3. **Likidasyon botu:** risk masası için sağlık faktörü 1,05'in altına inen pozisyonları izleyen ve müşteriye bildirim (SMS / push) gönderen servis. Ayşe'ye likidasyondan önce "teminat ekle ya da kısmi öde" uyarısı.
4. **Güvenlik:** bağımsız denetim öncesi iç inceleme; fuzz ve invariant testleri (toplam borç ≤ toplam varlık, rezerv ≥ arz); Slither.
5. **Arayüz:** Türkçe arayüz, mobil öncelikli; ödeme planı (taksitli geri ödeme simülasyonu).

**Bitti ölçütü:** Invariant testleri yeşil, oracle'lar gerçek kaynaktan, bot uyarıları çalışıyor.

## Aşama 2: Bankanın izinli Avalanche L1'i (Ocak – Mart 2027)

**Amaç:** Bankanın kontrol ettiği, düzenleyiciye açıklanabilir bir zincir.

- Bankanın kendi validator'ları ile izinli L1: `txAllowList` ve `contractDeployerAllowList` ile sadece KYC'li adresler işlem yapar.
- Gas token'ı bankanın belirlediği bir token; müşteri gas ödemez (banka sponsorlar).
- Altın ve fon payı L1'de basılır. C-Chain likiditesi gerekirse ICTT ile köprülenir.
- Gizlilik: bakiye ve kredi tutarları için eERC (şifreli ERC-20) değerlendirmesi. Gizli transfer başına gas maliyeti yüksek (yaklaşık 947k), bu yüzden önce sadece bakiye gizliliği.
- Takasbank BiGA ile entegrasyon görüşmesi: BiGA'daki altının L1'de temsil edilmesi (BiGA bakiyesi kilitlenir, L1'de token basılır, kilit kalkınca yakılır).

**Bitti ölçütü:** Bir bankanın test ortamında L1 ayakta, BiGA test hesabıyla kilitle/bas/yak döngüsü çalışıyor.

## Aşama 3: Düzenleyici ve pilot (Nisan – Eylül 2027)

**Amaç:** Gerçek müşteriyle, sınırlı tutarla pilot.

- Hukuki çerçeve: krediyi banka verir (BDDK lisansı bankada); Vaultline yazılım sağlayıcısıdır. Teminat türleri BDDK'nın kabul ettiği altın depo hesabı ve fon payı.
- Hazine 2026/1 tebliği kapsamında dijital kıymetli maden hizmet sağlayıcıyla uyum.
- Tüketici kredisi kuralları: faiz üst sınırı, cayma hakkı, sözleşme öncesi bilgilendirme ve yıllık maliyet oranı. Faiz modeli bu sınırlara göre parametrelenir.
- KVKK: kişisel veri zincire yazılmaz, zincirde sadece adres ve allowlist bayrağı.
- Pilot: tek banka, davetli 1.000 müşteri, kişi başı üst limit, sadece altın teminat.

**Bitti ölçütü:** Pilot onayı, ilk gerçek kredi kullandırımı.

## Aşama 4: Ürün genişlemesi (2027 sonu ve sonrası)

- **Teminat sepeti:** BES birikimi (2024'ten beri teminat olabiliyor), devlet tahvili fonları, hisse senedi fonları (düşük LTV ile).
- **Afet modu (opsiyonel):** resmi afet bölgesi ilan edilen illerde, banka kararıyla, mevcut altın teminatlı kredilerde ödeme erteleme ve likidasyon dondurma. Hassas konu: sadece bankanın ve düzenleyicinin onayıyla, pazarlama malzemesi yapılmadan.
- **KOBİ hattı:** işletme sahiplerinin altınına karşı işletme sermayesi.
- **Bankalar arası:** aynı L1'de birden fazla banka; altın teminatın banka değiştirmesi (ICM ile).

## İş modeli

| Gelir | Kime | Nasıl |
|---|---|---|
| Kredi faizi | Banka | Havuzdan; faiz modeli kodda |
| Reserve factor (%10) | Banka / platform | Faizin %10'u rezervde birikir (`withdrawReserves`) |
| Lisans / SaaS | Vaultline | Bankaya yazılım lisansı, kullandırılan kredi hacmine göre |

## Riskler ve cevaplar

| Risk | Cevap |
|---|---|
| Altın fiyatı ani düşer | LTV %75, eşik %85, kısmi likidasyon (%50), müşteriye önceden uyarı |
| Oracle bozulur / eskir | 3 günden eski fiyat reddedilir; Aşama 1'de iki kaynak + sapma sınırı |
| Custodian'da altın eksik | Rezerv < arz ise yeni mint imkânsız; Aşama 1'de havuz otomatik kapatır |
| Kripto yasağı | Ödeme TL mevduat token'ıyla, banka defterinde; kripto ödeme aracı değil |
| Akıllı kontrat hatası | Testler, denetim, `pause`, rol ayrımı (risk, pauser, admin) |
| Likidatör izinsiz biri olur | İzinli token: likidatör allowlist'te değilse teminatı alamaz |
