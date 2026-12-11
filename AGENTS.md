# AGENTS.md - Vaka #3: Hastane randevusunda fazla kayıt

Ruby 3.4 CLI. Tek bir problemin simülasyonu: tek doktorlu poliklinikte gelmeyen hastaların (no-show) boşalttığı
slotları doldurmak için fazla kayıt. Çelişki kodda ölçülür: poliklinik doluluğu (%) ↑ ↔ hasta bekleme süresi (dk) ↓.
Jev (System 1 karar modeli) her hasta için "Bu hasta randevusuna gelir mi?" sorusunu [gelir, belki, gelmez, hicbiri]
seçenekleriyle cevaplar; fazla kayıt yalnızca en riskli slotlara, günde en çok `jev_gunluk_butce` kadar yapılır
(TRIZ #11, #16, koşulda ayırma).

## Çalıştırma
```
$env:OPENROUTER_API_KEY="sk-or-..."   # PowerShell; bash: export OPENROUTER_API_KEY=sk-or-...  (asla koda/git'e yazma)
ruby uygulama.rb            # canlı demo: kararlar ms ile ekranda + 3 politika karşılaştırması + karne
ruby uygulama.rb olc        # öncesi/sonrası ölçüm, TEST günleri 6-10 → olcumler/olcum_test.md
ruby uygulama.rb olc --ayar # aynı ölçüm, AYAR günleri 1-5 → olcumler/olcum_ayar.md
ruby uygulama.rb oyna       # 3 turlu fazla kayıt oyunu: kullanıcı vs Jev vs kör
ruby uygulama.rb tahmin     # tahmin oyunu: 5 hasta "gelir mi?", kullanıcı vs Jev
```
İsteğe bağlı: `--gun N`, `--kosu N`, `--ayar`, `DECISION_API_URL`, `DECISION_MODEL` (varsayılan `typesafe/jev-1.13`).
`ruby yenilik.rb` eski giriş noktasıdır, `uygulama.rb`'yi çalıştırır.

## Test (ağsız, API anahtarı gerekmez)
```
ruby -Ilib -Itest test/all.rb
```
Tüm testler yeşil olmadan commit/teslim yok.

## Yapı
- `uygulama.rb` ince giriş noktası. Mantık `lib/randevu/` altında:
  - `veri.rb` data/ JSON okuyucu, `Hasta` / `Gun` / `Klinik` / `Secenek` (Data.define)
  - `karar_istemcisi.rb` Net::HTTP + JSON, OpenRouter Decisions API, pattern matching ile yanıt ayrıştırma, retry
  - `triyaj.rb` Jev karar noktası, risk hesabı, etiket (tampon / normal / belirsiz / hata), thread havuzu
  - `politika.rb` fazla kayıt yok / kör fazla kayıt (önce) / Jev + TRIZ tampon (sonra)
  - `dunya.rb` SİMÜLE gerçeklik (gelme olasılığı, muayene süresi). Jev bunu görmez.
  - `simulasyon.rb` tek doktor kuyruğu, `Metrik`
  - `olcum.rb` koşu, ortalama ± ss, markdown tablolar
  - `karne.rb` puan, harf notu, rozet, ceza; `tur_oyunu.rb` turlu fazla kayıt oyunu; `oyun.rb` tahmin oyunu; `cli.rb` komutlar
- `data/` seçenekler, klinik ayarları, 10 günlük sentetik hastalar (`ruby tools/hasta_uret.rb` ile yeniden üretilir).
- `olcumler/` gerçek ölçüm çıktıları ve Jev'in tüm kararları (README tablosunun kaynağı `olcum_test.md`).
- `CLAUDE.md`, `AGENTS.md` dosyasına sembolik bağdır.

## Kurallar
- Sadece standart kütüphane. Gem ekleme.
- API anahtarı sadece `ENV.fetch` (+ `abort`). Hata mesajına, log'a, teste, `olcumler/`'e anahtar yazma. `.env` git'e girmez.
- Karar olasılıkları YALNIZCA karar modelinden gelir. Politikalarda `rand` / sabit olasılık yok.
  `Random` yalnızca `Dunya` (simüle gerçeklik) ve `tools/hasta_uret.rb` içinde, sabit tohumla kullanılır.
- Jev'e giden `state` yalnızca `Hasta#durum`'dur; gerçek gelme olasılığı veya sonuç asla gönderilmez (testi var).
- Fail-closed: model "Hiçbiri" derse, güven `jev_min_guven` altındaysa veya API hata verirse o slota fazla kayıt YAPILMAZ.
- Politikalar aynı dünya tohumlarıyla karşılaştırılır (ortak rastgele sayılar); fark karardan gelir, şanstan değil.
- Ölçüm: en az 5 koşu, ortalama ± ss. Tek koşu gürültüdür. README'deki sayılar `ruby uygulama.rb olc` çıktısından kopyalanır, elle yazılmaz.
- Ayar / test ayrımı: politika parametreleri (bütçe, eşikler) yalnızca `ayar_gunleri`ne bakılarak değiştirilir.
  `test_gunleri` sonucuna bakıp kural ayarlamak yasak; parametre değişirse iki ölçüm de yeniden alınır.
- Ruby: kullanıcı girdisi `Integer(s, 10, exception: false)`; ilk eşleşme `detect`; seç+dönüştür `filter_map`;
  değer nesnesi `Data.define`; süre `Process.clock_gettime(CLOCK_MONOTONIC, :millisecond)`; ağ hatası `retry` + anlamlı `raise`.
- Monkey patch ve `method_missing` YASAK.
