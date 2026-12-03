# Kurulum rehberi (aşama aşama)

Windows 11 + Git Bash varsayılıyor. Komutlar Git Bash içindir, aksi yazmadıkça.
✅ = Claude bu makinede yaptı. 🙋 = senin yapman gereken (hesap, cüzdan, imza, karar).

---

## Aşama 0 · Hesaplar ve başvuru 🙋

1. **4Vision başvurusu**: https://4visiontalks.com/etkinlikler/hackathon (Luma kaydı başvuru sayılmaz). Takımdaki herkes ayrı başvurur.
2. **Takım sayfası**: organizatörün mailindeki özel link. **4 Aralık 13:00'e kadar pre-hackathon formunu doldur.** Linki kimseyle paylaşma.
3. **Telegram**: https://t.me/team1turkiye (duyurular burada).
4. **GitHub**: `berataydemirr` hesabı ✅ bağlı (`gh auth status`).
5. **Builder Hub hesabı**: https://build.avax.network → giriş. Faucet ve (katman C için) ücretsiz managed L1 node'u bunu istiyor.

## Aşama 1 · Araçlar

| Araç | Durum | Kontrol |
|---|---|---|
| Git 2.45 | ✅ | `git --version` |
| Node 24 / npm 11 | ✅ | `node -v` |
| GitHub CLI | ✅ | `gh --version` |
| Foundry 1.5.1 | ✅ `%USERPROFILE%\.foundry\bin`, PATH'te | yeni terminalde `forge --version` |
| Core Wallet | 🙋 | Chrome eklentisi: https://core.app |
| Vercel CLI | isteğe bağlı | `npm i -g vercel` |

Foundry'yi başka bir makinede kurmak için (Windows): https://github.com/foundry-rs/foundry/releases adresinden `foundry_stable_win32_amd64.zip` indir, `%USERPROFILE%\.foundry\bin` içine aç, PATH'e ekle.

## Aşama 2 · Repo ✅

- Template fork'landı: https://github.com/berataydemirr/vaultline (upstream: `Zireaelst/defi-hackathon-template`)
- Yerel klasör: `C:\Users\Berat\Desktop\avalanche_hackathon` (`origin` = fork, `upstream` = template)
- 1 Aralık prototipi repoya **alınmadı**; `C:\Users\Berat\Desktop\avalanche_hackathon_prekickoff_archive` klasöründe duruyor. Kural gereği (Q-001) oradan kod kopyalanmayacak. İstersen o klasörü silebilirsin.
- Template güncellenirse: `git fetch upstream && git merge upstream/main`

Başka bir makinede klonlamak için:

```bash
git clone https://github.com/berataydemirr/vaultline.git
cd vaultline
cd contracts && ./script/setup.sh && forge test && cd ..
cd web && npm install && cd ..
```

## Aşama 3 · Avalanche MCP ✅

Repo kökündeki `.mcp.json` resmi sunucuyu (`https://build.avax.network/api/mcp`) tanımlıyor. Claude Code bu klasörde açılınca otomatik gelir. Kontrol: Claude Code'da `/mcp`.

## Aşama 4 · Cüzdan ve test AVAX 🙋

1. Core → Settings → Advanced → **Testnet Mode** aç.
2. Faucet: https://build.avax.network/console/primary-network/faucet (Builder Hub hesabıyla giriş). Para Core'daki aktif hesaba gelir.
3. Core → Send ile **deployer adresine** gönder (en az 0,5 AVAX):
   `0xE845444006F3113541ba2A613d2F22ED8adF6aA1`
   Bu adresin anahtarı repo kökündeki `.env` dosyasında (gitignore'da, commit edilmez). Sadece Fuji içindir; gerçek para gönderme.
4. Yedek faucet: https://faucets.chain.link/fuji
5. Bakiye kontrolü: `cd contracts && ./script/balance.sh`

## Aşama 5 · Kontratlar

```bash
cd contracts
./script/setup.sh          # ilk sefer: pinlenmiş kütüphaneleri lib/ içine kurar
forge build
forge test -vv
```

Lokal deneme (iki terminal):

```bash
anvil                                  # terminal 1. Başlarken yazdığı ilk private key'i kopyala
cd contracts
# .env.local dosyası oluştur: PRIVATE_KEY=<anvil key #0>  BORROWER_KEY=<anvil key #1>
./script/deploy.sh local
```

## Aşama 6 · Fuji deploy (bakiye geldikten sonra)

```bash
cd contracts
./script/deploy.sh fuji      # deploy + Snowtrace doğrulama + adresleri web/'e senkronlar
```

Sonra (Claude yapar): adresler ve `deployTx` → README 3.1 + `hackathon.json` → `deployments`; demo işlemleri → README 3.2 + `demoTransactions`.

## Aşama 7 · Frontend ve Vercel

Lokal:

```bash
cd web
npm install
npm run dev     # http://localhost:3000
```

Vercel 🙋 (bir kez):
1. https://vercel.com → **Continue with GitHub**
2. **Add New → Project** → `vaultline` reposunu seç
3. **Root Directory: `web`** (önemli). Framework: Next.js (otomatik)
4. Deploy. Çıkan URL `hackathon.json` → `links.liveDemo` olur
5. Sonraki her `git push` otomatik deploy eder

İsteğe bağlı env: `NEXT_PUBLIC_WC_PROJECT_ID` (https://cloud.walletconnect.com, mobil QR cüzdanlar için).

## Aşama 8 · Katman C: issuer L1 (sadece 4 Aralık 12:00 kararıyla) 🙋+Claude

1. https://build.avax.network/console/create-l1 → Fuji, EVM, kendi gas token'ı, **Transaction Allowlist** açık
2. Testnet Infra → managed node başlat (3 gün açık kalır)
3. ICTT: https://build.avax.network/console → ICTT akışı (L1 TokenHome → C-Chain TokenRemote)
4. RPC URL ve chain ID'yi Claude'a ver; gerisini (deploy, köprü testi, README 3.3) Claude yapar

## Aşama 9 · Teslim (5 Aralık, 16:30'dan önce) 🙋

1. `node scripts/check-submission.mjs` → hiç ✗ kalmamalı (Claude çalıştırır, düzeltir)
2. Demo videosu (en fazla 2,5 dk): YouTube unlisted / Loom / herkese açık Drive
3. Repo **public** kalmalı (fork zaten public)
4. Takım sayfasına: proje açıklaması, repo linki, video, canlı demo linki. **Teslimi sen yaparsın**, iki kez gönderme

## Senin vermen gereken kararlar

Bunları Claude tahmin etmeyecek. Netleştikçe README ve `hackathon.json`'a girecek:

- [ ] Proje adı (şu an çalışma adı: Vaultline) ve tek cümlelik açıklama (20–200 karakter)
- [ ] Takım: tek kişi mi? İsim, GitHub kullanıcı adı, rol
- [ ] Track'ler (öneri: `rwa`, `lending`)
- [ ] Mock'a izin verilen kısımlar (öneri: sadece test stablecoin ve fon payının kendisi, ikisi de testnet'te zorunlu)
- [ ] Katman C (kendi L1) denensin mi? Karar 4 Aralık 12:00
- [ ] Kullandığın AI araçları (README bölüm 4): Claude Code + Avalanche MCP + …
