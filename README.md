# Vaka #3: Hastane randevusunda fazla kayıt (Ruby CLI + Jev + TRIZ)

## Vaka: Devlet hastanesi Dahiliye polikliniği: gelmeyen hastanın boş bıraktığı slotu, bekleme süresini patlatmadan doldurmak

| | |
|---|---|
| **Kim acı çekiyor?** | Hastalar (bekleme), doktor (boş slot / fazla mesai), hastane (kapasite kaybı) |
| **↑ İyileşen** | Poliklinik doluluğu (**%**): doktorun seans içinde muayeneyle geçen süresi / seans süresi |
| **↓ Bozulan** | Hasta bekleme süresi (**dk**): randevu saatinden muayeneye kadar geçen süre (ort. ve P90) |
| **Çelişki** | Gelmeyenleri telafi etmek için fazla kayıt yaparsan doluluk artar; ama herkes gelirse kuyruk ve bekleme patlar |
| **TRIZ** | **#11 Önceden önlem** (karar randevu gününden önce verilir, ek hasta bekleme listesinden önceden çağrılır) + **#16 Kısmi eylem** (fazla kaydı her yere biraz değil, yalnızca en riskli birkaç slota yap) + **koşulda ayırma** (slot yalnızca "gelmeme riski yüksek **ve** model emin" koşulunda iki kişilik olur) |
| **Jev karar noktası** | "Bu hasta randevusuna gelir mi?" → **[Gelir, Belki, Gelmez, Hiçbiri]** |
| **Hiçbiri / hata** | O slota fazla kayıt **yapılmaz**; program risk uydurmaz (fail-closed) |

### Öncesi / sonrası ölçüm (test günleri 6-10, 5 koşu)

<!-- OLCUM_BASLA -->
| Ölçüm (5 koşu ort. ± ss) | Fazla kayıt yok | Kör fazla kayıt (önce) | Jev + TRIZ tampon (sonra) |
| --- | --- | --- | --- |
| ↑ Poliklinik doluluğu (%) | 76.5 ± 7.2 | 89.0 ± 5.3 | 85.6 ± 4.8 |
| ↓ Ortalama hasta bekleme (dk) | 2.7 ± 0.9 | 11.3 ± 3.9 | 6.7 ± 1.6 |
| P90 hasta bekleme (dk) | 7.2 ± 1.6 | 23.8 ± 5.9 | 15.4 ± 2.8 |
| Doktor fazla mesaisi (dk) | 3.4 ± 1.8 | 21.8 ± 9.0 | 12.4 ± 2.9 |
| Muayene edilen hasta (kişi/gün) | 15.4 ± 1.5 | 19.2 ± 1.6 | 17.8 ± 1.0 |
| Fazla kayıt (ek hasta/gün) | 0.0 ± 0.0 | 4.0 ± 0.0 | 2.6 ± 0.9 |
| Karar süresi (ms / hasta) | — | — | 369 (min 289, maks 568) |

| Koşu (gün) | Kör: doluluk % / bekleme dk | Jev: doluluk % / bekleme dk | Jev etiketleri (tampon/normal/Hiçbiri-belirsiz/hata) |
| --- | --- | --- | --- |
| 6 | 89.1 / 7.7 | 83.5 / 4.2 | 5 / 13 / 2 / 0 |
| 7 | 81.1 / 7.7 | 78.5 / 6.4 | 6 / 11 / 3 / 0 |
| 8 | 89.6 / 13.2 | 86.9 / 7.9 | 4 / 13 / 3 / 0 |
| 9 | 89.2 / 11.0 | 88.4 / 8.3 | 3 / 15 / 2 / 0 |
| 10 | 96.1 / 16.8 | 90.7 / 6.7 | 1 / 16 / 3 / 0 |

Kaynak: `olcumler/olcum_test.md` (`ruby uygulama.rb olc`, model `typesafe/jev-1.13`, 100 gerçek Jev kararı).
Jev aynı hastaya her çalıştırmada birebir aynı olasılıkları vermez; tekrar ölçümde Jev sütunu birkaç onda bir oynayabilir
(önceki bir çalıştırmada bekleme 6,5 dk, doluluk %85,8 çıktı).
<!-- OLCUM_BITIR -->

**Sonuç:** Kör fazla kayda göre ortalama bekleme **%41** (11,3 → 6,7 dk), P90 bekleme 23,8 → 15,4 dk, fazla mesai
21,8 → 12,4 dk düştü. Bedeli doluluktan **3,4 puan** (89,0 → 85,6). Fazla kayıt yapmamaya göre Jev doluluğu 9,1 puan
artırıyor ve bunun için beklemeye 4,0 dk ekliyor. Kör kayıt ise 12,5 puan için 8,6 dk ekliyor. Çelişki tamamen yok
olmadı; ama doluluk artışının büyük kısmı çok daha az beklemeyle alınıyor.

**Önce** = kör fazla kayıt: hastaya bakmadan kapasitenin %20'si kadar slota (günde 4) eşit aralıklarla ikinci hasta yazılır.
**Sonra** = Jev + TRIZ tampon: Jev'in riskli dediği slotlardan en riskli en çok 3 tanesine ek hasta yazılır.
"Fazla kayıt yok" referans içindir. Her koşu = 1 simüle gün (farklı 20 hasta), 30 dünya tekrarı ortalaması;
üç politika **aynı** tohumlarla oynatılır.

**Ayar ve test ayrımı:** Kural (günlük bütçe 3) yalnızca **1-5. günlere** bakılarak seçildi
(`ruby uygulama.rb olc --ayar` → `olcumler/olcum_ayar.md`: bekleme 11,6 → 7,8 dk, doluluk 88,4 → 86,8).
Yukarıdaki tablo, kural seçilirken hiç bakılmayan **6-10. günlerden** gelir.

**İlk denemem başarısız oldu.** İlk kural "riski ≥ 0,50 olan **her** slota ek hasta" idi. 1-5. günlerde
doluluk %93,7, ama bekleme **17,0 dk**, yani kör kayıttan da kötüydü. Kayıtlı kararları simülasyonla karşılaştırınca
Jev'in hastaları doğru sıraladığını gördüm: "riskli" dediklerinin gerçek gelme olasılığı ort. 0,51, "normal"
dediklerininki 0,86. Ama riski olduğundan yüksek söylüyordu (ort. 0,79, gerçekte ~0,49). Bu yüzden günde 5,4 slotu
iki kişilik yapıyordu. Çözüm, Jev'in **sıralamasına** güvenip **olasılığının büyüklüğüne** güvenmemek oldu: en riskli 3 slot.

### Çalıştırma

```powershell
$env:OPENROUTER_API_KEY="sk-or-..."   # bash: export OPENROUTER_API_KEY=sk-or-...   (koda/git'e yazılmaz)
ruby uygulama.rb              # canlı demo: her kararın süresi (ms) ekranda + günün karnesi
ruby uygulama.rb olc          # öncesi/sonrası ölçüm, test günleri 6-10 (yukarıdaki tablo)
ruby uygulama.rb olc --ayar   # aynı ölçüm, kuralın ayarlandığı 1-5. günler
ruby uygulama.rb oyna         # 3 turlu fazla kayıt oyunu: ek hastaları sen ve Jev yerleştirir
ruby uygulama.rb tahmin       # tahmin oyunu: 5 hasta için "gelir mi?", sen vs Jev
ruby -Ilib -Itest test/all.rb # testler: ağsız, anahtar gerekmez
```

Ruby 3.4 (`.ruby-version`), yalnızca standart kütüphane. Seçenekler: `--gun N`, `--kosu N`, `--ayar`.

### Yapamadıklarım

- **Gerçek hastane verisi yok.** Hastalar sentetik (`tools/hasta_uret.rb`, sabit tohum). Hastanın gelip gelmediği,
  no-show literatüründe sık geçen etkenlerle (geçmiş gelmeme oranı, randevunun kaç gün önce alındığı, SMS teyidi,
  uzaklık, yaş) kurduğum bir lojistik modelle simüle ediliyor (`lib/randevu/dunya.rb`). Katsayılar gerçek bir
  hastaneye kalibre **edilmedi**; ortalama gelme oranı ~%74 olacak şekilde seçildi. Sonuçlar bu modele bağlıdır.
- **Simülasyonun bilgisi Jev'den avantajlı.** Dünya modelini ben yazdığım için "doğru" etkenleri biliyorum; Jev ise yalnızca
  hasta kartını görüyor. Gerçek hayatta etkenler daha karışık, Jev'in isabeti daha düşük olabilir.
- **Çelişki tam aşılmadı.** Test günlerinde doluluk 3,4 puan düştü. Kendi koyduğum "Çelişki Avcısı" sınırı
  (en çok 3 puan kayıp) kıl payı geçilemedi. Bütçe 3 yerine 4 olsa doluluk korunur, ama bekleme kazancı küçülür.
- **Ayar kaba.** Yalnızca günlük bütçe (3) 1-5. günlerde seçildi. Risk eşiği 0,50 ve en düşük güven 0,40
  (`data/klinik.json`) başlangıç değerleri olarak kaldı. Ayar ve test için 5'er gün az; gerçek bir çalışmada çok daha fazla gün gerekir.
- **Jev kalibre değil.** Jev riskleri olduğundan yüksek söylüyor. Ben yalnızca sıralamasını kullandım, olasılıkları
  düzeltmedim (ör. ayar günlerinden bir kalibrasyon eğrisi çıkarılabilirdi).
- **Tek doktor, tek seans, sabit 15 dk slot.** Acil hasta, doktor molası, farklı muayene tipleri modellenmedi.
- **Maliyet (₺/$) ölçülmedi.** Karar başına token/ücret bilgisini OpenRouter yanıtından okuyup raporlamadım; yalnızca karar süresi (ms) ölçülüyor.
- **Gecikme uçtan uca.** Karar süresi OpenRouter üzerinden ağ dahil ölçülüyor; Jev'in kendi çıkarım süresi değil.

---

## Nasıl çalışıyor?

```
data/hastalar.json ──► Hasta kartı ──► Jev: "Gelir mi?" ──► risk = P(gelmez) + ½·P(belki)
                                        [gelir, belki,          │
                                         gelmez, Hiçbiri]        ▼
                              Hiçbiri / güven < 0.40 / hata ──► BELİRSİZ: fazla kayıt yok (uydurma yok)
                              risk ≥ 0.50                   ──► TAMPON adayı: en riskli 3'üne bekleme listesinden ek hasta
                              aksi halde                    ──► NORMAL
                                                                 │
          Politika (fazla kayıt yok / kör / Jev tampon) ──► Simülasyon (tek doktor kuyruğu, 30 tekrar)
                                                                 │
                                       Doluluk %, bekleme dk, P90, fazla mesai ──► Karne + rozet
```

### Jev karar noktası

- **Soru:** "Bu hasta randevusuna gelir mi?" (`data/secenekler.json`)
- **State (Jev'in gördüğü her şey):** yaş, önceki randevu sayısı, önceki gelmediği randevu sayısı, randevunun kaç gün önce
  alındığı, SMS hatırlatmasını onaylayıp onaylamadığı, hastaneye uzaklık (km). Gerçek gelme olasılığı Jev'e **gönderilmez** (testi var).
- **Olasılıklar karar modelinden gelir:** `risk = (P(gelmez) + 0,5·P(belki)) / (1 − P(Hiçbiri))`. Politikalarda `rand` veya sabit olasılık yok.
- **Hiçbiri:** Jev "Hiçbiri" derse o hasta için risk hesaplanmaz, slota ek hasta yazılmaz, ekranda
  "Hiçbiri: cevap uydurulmadı" yazar. Güven 0,40 altındaysa ya da API hata verirse de aynı şey olur.
- **Hız:** 20 hasta, 4 paralel istekle (thread havuzu) sorulur; her kararın süresi (ms) canlı demoda satır satır görünür.

### TRIZ gerekçesi

Klasik çözüm (kör fazla kayıt) **teknik çelişkiyi** olduğu gibi bırakır: doluluğu artırmak için seçilen parametre
(fazla kayıt oranı) beklemeyi doğrudan bozar. Bunu **fiziksel çelişkiye** çevirdim: *slot hem tek kişilik olmalı
(gelecek hasta beklemesin) hem iki kişilik olmalı (gelmeyecek hastanın yeri boş kalmasın).* Ayırma ilkesi bunu çözer:

- **Koşulda ayırma:** Slot, yalnızca hastanın gelmeme riski yüksek **ve** modelin emin olduğu koşulda iki kişilik olur.
- **#16 Kısmi / aşırı eylem:** Fazla kaydı tüm güne yaymak yerine yalnızca gerekli slotlara uygulamak. Kısmi
  eylemin dozu da sınırlı: günde en çok 3 ek hasta, Jev'in en riskli bulduğu slotlara (kör kayıt 4 yazar).
- **#11 Önceden önlem (tampon):** Karar randevu gününden önce verilir; ek hasta bekleme listesinden önceden çağrılır
  (bekleme listesindekiler bir gün önce teyit verdiği için gelme olasılıkları yüksektir).

Kod: `lib/randevu/politika.rb` (`jev_tampon`) ve `lib/randevu/triyaj.rb` (`etiketle`).

### Simülasyon

- 09:00 başlangıçlı, 20 × 15 dk slot (300 dk seans), tek doktor. Muayene süresi ~N(15, 4) dk (en az 6), varış ±10/+5 dk.
- Doktor gelmiş hastaları varış sırasıyla alır. **Bekleme** = muayene başlangıcı − max(varış, randevu saati).
  **Doluluk** = seans içindeki muayene süresi / 300 dk. Seans sonrası muayene **fazla mesai** sayılır.
- **Ortak rastgele sayılar:** Bir hastanın (tohum, kimlik) çifti her politikada aynı geliş/süre sonucunu verir.
  Politikalar arasındaki fark şanstan değil, karardan gelir.

### Oyunlaştırma

- **Günün karnesi** (`ruby uygulama.rb`): her politika için puan = doluluk(%) − 2 × bekleme(dk) − 0,5 × fazla mesai(dk),
  harf notu (A-F) ve rozetler: *Dolu Salon* (doluluk ≥ %85), *Hasta Dostu* (bekleme ≤ 8 dk), *Mesai Bekçisi*
  (fazla mesai ≤ 10 dk). Jev, kör fazla kayda göre doluluğu en çok 3 puan kaybedip beklemeyi düşürürse **Çelişki Avcısı**.
- **Fazla kayıt oyunu, 3 tur** (`ruby uygulama.rb oyna`): Oyun vakanın kendi kararını oynatır. Her tur bir gün.
  20 hasta kartını görürsün ve bekleme listesinden en çok 3 ek hastayı hangi slotlara yazacağını seçersin. Jev aynı
  anda, arka plan thread'inde, 20 hastayı triyaj eder. Sonra senin planın, Jev'in planı ve kör fazla kayıt aynı dünya tohumlarıyla
  simüle edilir. Her plan için doluluk, bekleme, fazla mesai, **ceza puanı** ve harf notu verilir; turun kazananı ilan edilir.
  Son karnede tur skoru (Sen x - y Jev), toplam puan, ikinizin **karar süreleri (ms)** ve rozetler var: *Baş Sekreter* /
  *Jev'le Başa Baş* / *Çırak Sekreter*, *Kör Kayda Son*, *Çelişki Avcısı*.
- **Tahmin oyunu** (`ruby uygulama.rb tahmin`): 5 hasta kartı. Sen ve Jev aynı anda "gelir mi?" tahmini yaparsınız,
  sonra simülasyon gerçeği açıklar. Doğru gelir/gelmez +3, yanlış −2 ceza, Belki +1, Hiçbiri 0.

### Testler

`ruby -Ilib -Itest test/all.rb`: 44 test, ağa çıkmaz. Gerçek istemciyle aynı `#sec` mesajına cevap veren `SahteModel`
ve sahte HTTP taşıyıcı kullanılır. Kapsanan konular: yanıt ayrıştırma (pattern matching), "Hiçbiri" → cevap uydurmama,
düşük güven / API hatası → fazla kayıt yok, ağ hatasında `retry`, risk hesabı, politika slotları, bütçe aşılınca
en riskli slotların seçilmesi, ayar/test günlerinin ayrık olması, kuyruk simülasyonu (elle kurulmuş günler), ölçüm
tabloları, karne, iki oyunun girdisi (geçersiz girdi tekrar sorulur), Jev "Hiçbiri" derse oyunda da ek hasta yazmaması.

### Dosya yapısı

```
uygulama.rb                    giriş noktası (yenilik.rb de bunu çalıştırır)
lib/randevu/veri.rb            data/ okuyucu, Hasta / Gun / Klinik (Data.define)
lib/randevu/karar_istemcisi.rb Net::HTTP + JSON, OpenRouter Decisions API (Jev)
lib/randevu/triyaj.rb          Jev karar noktası, risk, etiket, paralel istek
lib/randevu/politika.rb        fazla kayıt yok / kör (önce) / Jev + TRIZ tampon (sonra)
lib/randevu/dunya.rb           simüle gerçeklik (Jev görmez)
lib/randevu/simulasyon.rb      tek doktor kuyruğu, metrikler
lib/randevu/olcum.rb           koşular, ortalama ± ss, tablolar
lib/randevu/karne.rb           puan, ceza, harf notu, rozet
lib/randevu/tur_oyunu.rb       3 turlu fazla kayıt oyunu (sen vs Jev vs kör)
lib/randevu/oyun.rb            tahmin oyunu
lib/randevu/cli.rb             komutlar
data/                          secenekler.json, klinik.json, hastalar.json (sentetik, 10 gün)
tools/hasta_uret.rb            sentetik hasta üreticisi
olcumler/                      gerçek ölçümler: olcum_test.md, olcum_ayar.md + Jev'in tüm kararları (json)
test/                          Minitest (ağsız)
docs/jev-arastirma.md          önceki ödevin Fortune 500 + Jev araştırması
AGENTS.md, CLAUDE.md           proje kuralları (CLAUDE.md → AGENTS.md sembolik bağ)
```

Atıf: Jev + TRIZ fikri: YZM379, Dr. Nurettin ŞENYER. Vaka, kura ile atanan #3 numaralı vakadır (`odev-31-celiski.md`).
