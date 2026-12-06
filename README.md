# Yenilik Algoritması (Ruby CLI)

Hız (System 1 karar modeli: TypeSafe **Jev** / Decision API) ile Altshuller'in **TRIZ** fikrini birleştiren terminal oyunu.
Bir mühendislik problemini çözerken başka bir şeyin bozulduğunu (çelişki) görür, TRIZ çözüm adayını seçersin;
karar modeli aynı seçeneklerden kalibreli olasılıklarla **paralel** seçer ve karne seni modelle karşılaştırır.

## Kurulum ve çalıştırma

Gereksinim: Ruby 3.4 (`.ruby-version`), sadece standart kütüphane (net/http, uri, json, minitest).

**API anahtarı:** Karar modeline [OpenRouter](https://openrouter.ai) üzerinden erişilir. Bu projede OpenRouter hesabından
alınan bir API anahtarı kullanıldı (anahtarlar: <https://openrouter.ai/settings/keys>). Anahtar koda, README'ye veya git
geçmişine **yazılmaz**; program onu `ENV.fetch("OPENROUTER_API_KEY")` ile okur.

```bash
# macOS / Linux
export OPENROUTER_API_KEY=sk-or-...
# Windows PowerShell
$env:OPENROUTER_API_KEY="sk-or-..."

ruby yenilik.rb
```

İsteğe bağlı ortam değişkenleri: `DECISION_API_URL` (varsayılan OpenRouter Decisions API),
`DECISION_MODEL` (varsayılan `typesafe/jev-1.13`), `NO_COLOR=1` (renkli çıktıyı kapatır).

Testler (ağsız, API anahtarı gerekmez):

```bash
ruby -Ilib -Itest test/all.rb
```

## Akış

1. **Niyet:** Serbest metinle problemini yazarsın.
2. **Problem:** 5 aday + "Hiçbiri / Diğer". Sen seçersin; karar modeli aynı anda (ayrı thread) seçer, cevabını görmezsin.
3. **Çelişki ve çözüm:** "Bu problemi çözerken ne bozulur?" (3 aday + Hiçbiri), sonra TRIZ çözüm adayı (3 aday + Hiçbiri).
4. **Karne:** Seçimlerin, modelin olasılıkları, puan/ceza, seviye, rozet ve modelin yanıt süresi (ms). Birden fazla tur oynanabilir.

## Karar modeli entegrasyonu

`lib/yenilik/decision_client.rb`, Net::HTTP + JSON ile OpenRouter Decisions API'ye (alpha) tek soruluk bir `choice`
isteği atar (`state`, `questions.karar.instructions`, `criteria`). Yanıttan `choice`, `probabilities` ve `confidence` okunur.
Şema kaynağı: <https://openrouter.ai/docs/guides/community/jev-tutorial.md>. Aynı şemayı konuşan başka decision modelleri
için `DECISION_MODEL` / `DECISION_API_URL` değiştirilebilir (güven eşiklerini yeniden doğrula).

## Puanlama

- **Puan** = modelin senin seçimine verdiği olasılık x 10 (yuvarlanır). Model %80 dediğin şeye sen de dersen +8.
- **Ceza** = modelin en olası seçeneğinden farklı seçersen -2 ceza puanı.
- **Fail-closed:** Model "Hiçbiri" derse, güveni `0.40` altındaysa veya API hata verirse adım **puanlanmaz**, uyarı basılır.
  Belirsiz bir modelle ödül/ceza dağıtılmaz (eşik kod içinde `Scoring::MIN_CONFIDENCE`; kendi veriyle ayarlanmalı).
- **Seviye:** Acemi, Çırak, Mühendis, Usta Mucit (Altshuller). **Rozetler:** Refleks, Kritik Düşünür, Temkinli Sistem.

## Fortune 500 + TypeSafe Jev araştırması

### Sonuç (kısa)

Araştırma yapıldı; **adı açıklanmış ve doğrulanabilir bir Fortune 500 şirketinin Jev kullanım senaryosu kamuya açık değil.**
Kaynaksız bir şirket adı yazmamak için bu bölümde Fortune 500 örneği **uydurulmamıştır**. Bunun yerine, iddianın kendisini,
neden doğrulanamadığını ve adı verilmiş, kaynaklı en güçlü gerçek üretim örneğini (Jack & Jill) belgeledim.

### 1) "Fortune 500'ün bir kısmı Jev kullanıyor" iddiası ve neden doğrulanamıyor

| Kaynak | Söylediği | Müşteri adı |
|---|---|---|
| TypeSafe (9 Ekim 2026 Series A duyurusu) | Fortune 500'ün yaklaşık **üçte biri** Jev kullanıyor | Verilmemiş |
| TypeSafe CEO'su Diogo Almeida'nın WSJ'ye verdiği demeç (AI Weekly özeti, 2 Ekim 2026) | Fortune 500 şirketlerinin yaklaşık **%25**'i Jev'i kullanıyor | Verilmemiş |
| Bloomberg, 9 Ekim 2026 | Aynı iddiayı aktarıyor; şirket **hiçbir isim vermeyi reddetmiş** | Verilmemiş |
| a16z yatırım yazısı | Fortune 500 şirketlerinin **%25**'i Jev'i entegre etmiş | Verilmemiş |

- CEO açıklamasını aktaran AI Weekly özeti: <https://aiweekly.co/alerts/typesafe-says-jev-reaches-25-of-fortune-500-trillion-tokens-daily>
- WSJ'nin özgün haberi: <https://www.wsj.com/tech/ai/startup-typesafe-ais-jev-model-sparks-copycats-talk-of-llm-alternatives-e39ff57d>
- Bloomberg: <https://www.bloomberg.com/news/articles/2026-10-09/andreessen-horowitz-backs-jev-maker-at-7-5-billion-value>
- a16z: <https://a16z.com/announcement/investing-in-typesafe-ai/>

CEO'nun WSJ'ye verdiği demeç AI Weekly tarafından aktarılıyor; WSJ haberi isim vermiyor ve doğrudan erişim ücret duvarının
arkasında olabilir. Rakamlar birbirinden farklı (üçte bir ve %25), "kullanım"ın ne anlama geldiği (pilot mu, üretim mi)
tanımlanmamış ve hiçbir bağımsız doğrulama yok. Bunlar Fortune 500'den adlandırılmış müşteri referansları değil,
TypeSafe ve yatırımcısının benimsenme iddialarıdır. Bu yüzden belirli bir şirkete veya doğrulanmış bir kullanım senaryosuna
atfedilmemiştir.

### 2) Adı verilmiş, kaynaklı en güçlü üretim örneği: Jack & Jill

Jack & Jill bir Fortune 500 şirketi **değildir** (5.000'den fazla şirketle çalışan, yapay zekâ ajanlarıyla yürüyen bir yetenek
pazaryeri). Ancak Jev'in LLM yerine gerçek üretimde kullanıldığının, adı ve rakamlarıyla yayımlanmış en net örneği budur.

Kaynak (TypeSafe'in kendi case study'si, yani vendor kaynağı): <https://typesafe.ai/blog/jack-jill-jev-case-study>

- **Problem:** Aday eşleştirme hattındaki kilit bir aşamada adayları puanlamak (yüksek hacimli, kapalı uçlu karar).
- **Çözüm:** İlk testten sonraki 10 gün içinde, o aşamadaki çağrıların %100'ünde Gemini 3.1 Flash Lite yerine Jev kullanıldı.
- **Sonuç (case study'ye göre):**
  - Maliyet: 1.000 adayı puanlamak 0,755 dolardan 0,092 dolara düştü (**%88** daha ucuz).
  - Hız: Adayı eleme süresi medyan 20,3 sn'den 10,3 sn'ye indi (**yaklaşık 2 kat**).
  - Kalite: Kalite kaybı olmadığı belirtiliyor (baseline %93,9).
  - Yıllık 500 bin dolar tasarruf bir **projeksiyondur**, gerçekleşmiş rakam değildir.

**Neden LLM yerine Jev?** Aday puanlama "bu aday ne kadar uygun" türünden, cevabı baştan bilinen seçenekler ya da bir ölçek
üzerinde verilen bir karardır; metin üretmek gerekmez. Jev tipli ve olasılıklı çıktı verdiği için kod sonucu hiç ayrıştırmadan
bir eşikle dallandırabilir (otomatik geç / insana göster). Bu da aynı kalitede, çok daha düşük maliyet ve gecikmeyle sonuçlanıyor.
Bu proje de aynı mantığı kullanıyor: LLM'e "üret" demek yerine modele "şu seçeneklerden hangisi" diye soruyoruz.

### 3) Platform entegrasyonları (Fortune 500 müşteri senaryosu değil)

Cloudflare, Vercel, LangChain ve Langfuse Jev'i kendi ürünlerine/yönlendirme katmanlarına eklemiştir
(Forbes, 19 Eylül 2026: <https://www.forbes.com/sites/josipamajic/2026/09/19/jev-cuts-ai-decision-costs-100x-and-vercel-cloudflare-rushed-to-add-it/>;
Cloudflare model sayfası: <https://developers.cloudflare.com/ai/models/typesafe/jev/>). Bunlar altyapı entegrasyonlarıdır;
bu şirketlerin kendi iş problemlerinde Jev kullandığına dair bir Fortune 500 vaka anlatımı değildir.

### 4) Ek mühendislik ve platform örnekleri (Fortune 500 vakası olarak sunulmuyor)

Bu örnekler, sabit seçenekli sınıflandırma ve yönlendirme işlerinde Jev'in LLM yerine denenebildiğini gösterir. Ancak
hiçbiri kamuya açık kaynaklarda adı verilmiş bir Fortune 500 müşterisinin üretim vaka çalışması olarak tanımlanmıyor.

**Çok dilli terminoloji incelemesi — Aryman Deshwal'ın kişisel paylaşımı.** Deshwal, çevrilmiş metindeki alana özgü ve
belirsiz terimleri insan incelemesine göndermek için Gemini 3.7 Flash yerine Jev kullandığını bildiriyor. Aynı 200 örnekli
değerlendirmede alana özgü terimlerde precision'ın %46,7'den %89,7'ye, recall'ın %53,8'den %100'e çıktığını; P90
gecikmenin yaklaşık 2,2 saniyeden 800 ms'ye indiğini yazıyor. Bunlar paylaşım sahibinin kendi test sonuçlarıdır; işveren,
müşteri veya bağımsız doğrulama belirtilmemiştir.

Kaynak: <https://www.linkedin.com/posts/arymandeshwal_finally-got-a-chance-to-use-jev-by-typesafe-activity-7514102184729432064-LxG5>

**Destek bileti triyajı — kişisel süreç anlatımları.** Lindy'nin yazısı, Bastian Körber'in Jev ile bir bilet triyaj
akışı kurduğunu ve ucuz yönlendirme sayesinde bazı dallarda ek model çağrısı yerine normal kod kullanabildiğini aktarıyor.
NextGen AI imzalı Towards AI yazısı da yazarın kendi destek triyaj hattında bir LLM adımını Jev ile değiştirdiğini
anlatıyor. Bunlar şirket adı ve Fortune 500 müşteri dağıtımı belirtmeyen, bağımsız denetlenmemiş deneyim yazılarıdır.
Jev'in yanıt alanı tanımlı seçeneklerle sınırlandırılabilir; bu, modelin doğru kararı her zaman vereceği anlamına gelmez.

Kaynaklar: <https://www.lindy.ai/blog/jev-vs-llm>;
<https://pub.towardsai.net/i-replaced-an-llm-with-jev-ai-heres-what-happened-516d9242d369>

**Vercel AI Gateway — platform entegrasyonu ve kullanım ölçümü.** Vercel, Jev'i AI Gateway'de kullanıma açtığını ve
ilk 24 saatte ücretli AI Gateway ekiplerinin yaklaşık %13'ünün Jev'i kullandığını bildiriyor. InfoQ ayrıca Vercel
mühendisi Pranit Sharma'nın bir güvenlik sınıflandırıcısında Jev'i karşılaştırdığı ve 5-18 kat hız farkı bulduğunu
bildirdiği testi aktarıyor. Bu kaynaklar
Jev'in platformda sunulduğunu ve bir mühendislik testini destekler; Vercel'in kendi iş akışında üretim LLM'sini Jev ile
değiştirdiğini veya Fortune 500 bir müşterinin kim olduğunu göstermez.

Kaynaklar: <https://vercel.com/blog/ai-gateway-jev-model-launch>;
<https://vercel.com/changelog/typesafe-ai-jev-now-available-on-ai-gateway>;
<https://www.infoq.com/news/2026/10/typesafe-ai-jev-released/>

**Builder.io notu:** Towards AI bağlantısı NextGen AI yazarının destek triyajı deneyimini anlatıyor. Bu kaynak üzerinden
Builder.io'nun yaptığı ayrı bir karşılaştırmayı veya 1/170 maliyet sonucunu doğrulayamadım; doğrudan ve doğrulanabilir
bir Builder.io kaynağı bulunmadan bu iddia vaka sonucu olarak kullanılmamıştır.

### Sınırlar ve dürüstlük notu

- Jack & Jill rakamları TypeSafe'in vaka çalışmasına, Aryman Deshwal'ın metrikleri kendi LinkedIn paylaşımına,
  Vercel'in kullanım oranı Vercel'in kendi raporuna dayanmaktadır; bunlar bağımsız tekrarlar değildir.
- Fortune 500 iddiası doğrulanamamıştır. Bir şirket adı yazılmamasının sebebi "bulunamadı" değil, **kaynağın isim vermemesidir**.
- Araştırma Aralık 2026'da, kamuya açık web kaynaklarıyla yapılmıştır. Daha sonra isim açıklanırsa bu bölüm güncellenmelidir.

## Örnek terminal çıktısı

Gerçek OpenRouter API anahtarıyla (`typesafe/jev-1.13`) alınmış gerçek bir oturum:

```
>> ruby yenilik.rb

Adım 1 (Niyet): Yaşadığın yazılım mühendisliği problemi / niyetin nedir?
  (örn. "Uygulamam çok yavaş" ya da "AI ile günde 10.000 satır kod üretiyoruz, review darboğaz oldu")
> Uygulamam çok yavaş

Adım 2 (Problem): Hangisi iyileştirmek istediğin asıl problem?
  1) Uygulama yavaş
       Yanıt süreleri uzun, kullanıcılar bekliyor.
  2) AI ile çok kod üretiliyor, code review darboğaz oldu
       Günde binlerce satır üretiliyor, insan review yetişemiyor.
  3) Test süiti çok uzun sürüyor
       CI dakikalarca, hatta saatlerce bekliyor.
  4) Yayına çıkmak riskli ve yavaş
       Her deploy korku yaratıyor, yayınlar seyrek.
  5) Kod tekrarını azaltmak için kütüphane ekledik, dış bağımlılıklar çoğaldı
       Tekrar azaldı ama bağımlılık zinciri büyüdü.
  6) Hiçbiri / Diğer
       Listedeki seçeneklerin hiçbiri durumu doğru anlatmıyor.
Seçimin (1-6): 1
   (model kararını verdi: 1180 ms)

Adım 3a (Çelişki): Bu problemi çözerken NE BOZULUR / negatif etkilenir?
  1) Veri tazeliği / doğruluğu bozulur
       Hızlanırken kullanıcı eski ya da yanlış veri görebilir.
  2) Bellek ve altyapı maliyeti artar
       Hız için daha çok bellek ve makine gerekir.
  3) Kod karmaşıklığı artar
       Optimizasyonlar kodu okunmaz hale getirir.
  4) Hiçbiri / Diğer
       Listedeki seçeneklerin hiçbiri durumu doğru anlatmıyor.
Seçimin (1-4): 3
   (model kararını verdi: 634 ms)

Adım 3b (Çözüm): Bu çelişkiyi aşmak için hangi TRIZ / mühendislik çözümünü seçersin?
  1) Profil çıkar, tek darboğazı düzelt [TRIZ: Yerel kalite]
       Sadece ölçülen en yavaş noktayı değiştirir.
  2) Asenkron kuyruk [TRIZ: Aracı]
       Ağır işi arka plana taşır, istek hızlı döner.
  3) Sistemi baştan yaz [TRIZ: Kaba kuvvet (TRIZ dışı)]
       Radikal yeniden yazım.
  4) Hiçbiri / Diğer
       Listedeki seçeneklerin hiçbiri durumu doğru anlatmıyor.
Seçimin (1-4): 3
   (model kararını verdi: 1051 ms)

Bir tur daha (yeni senaryo)? (e/h): h

================================================================
KARNE - YENİLİK ALGORİTMASI
================================================================
+-------------------+------------------------+----------------------------+------+
| Adım              | Sen                    | Model (en olası)           | Puan |
+-------------------+------------------------+----------------------------+------+
| Adım 2 (Problem)  | AI ile çok kod üretil… | Uygulama yavaş %100        | -2   |
| Adım 3a (Çelişki) | Teslim süresi uzar     | Hata kaçırma riski ar… %74 | 0    |
| Adım 3b (Çözüm)   | Asenkron review kuyru… | Karar modeliyle risk … %64 | +2   |
+-------------------+------------------------+----------------------------+------+

Adım 2 (Problem): Model %100 Uygulama yavaş dedi (2. güçlü: %0 AI ile çok kod üretiliyor, code review darboğaz oldu). Sen AI ile çok kod üretiliyor, code review darboğaz oldu dedin → +0 puan, 2 ceza puanı.
Adım 3a (Çelişki): Model %74 Hata kaçırma riski artar dedi (2. güçlü: %21 Teslim süresi uzar). Sen Teslim süresi uzar dedin → +2 puan, 2 ceza puanı.
Adım 3b (Çözüm): Model %64 Karar modeliyle risk triyajı dedi (2. güçlü: %35 Asenkron review kuyruğu). Sen Asenkron review kuyruğu dedin → +4 puan, 2 ceza puanı.
----------------------------------------------------------------
Toplam puan : 0 / 30 (ceza: -6)
Seviye      : Acemi
Rozetler    : Kritik Düşünür (bilinçli farklı seçim)
Model gecikmesi: ort. 932 ms (min 573, maks 1517) | üretken LLM referansı (ders notu, ölçülmedi): 5000-11000 ms → yaklaşık 5-12 kat daha hızlı karar.
```

**Gecikme notu:** Karnedeki süre, OpenRouter üzerinden **uçtan uca ölçülmüş** gerçek bir değerdir (her API çağrısında ölçülür) ve
ders notundaki 100-250 ms referansından yüksektir. "Üretken LLM" aralığı (5-11 sn) ise ders notundan alınmış bir referanstır;
bu projede ölçülmemiştir.

## Dosya yapısı

```
yenilik.rb                      giriş noktası
lib/yenilik.rb                  yükleyici
lib/yenilik/catalog.rb          problem / çelişki / TRIZ çözüm verisi
lib/yenilik/decision_client.rb  Net::HTTP + JSON istemcisi
lib/yenilik/scoring.rb          puan, ceza, fail-closed, seviye, rozet
lib/yenilik/report.rb           karne biçimlendirme, gecikme kıyası
lib/yenilik/game.rb             oyun akışı (paralel model thread'i)
test/                           Minitest (ağsız)
AGENTS.md  CLAUDE.md            proje kuralları (CLAUDE.md -> AGENTS.md sembolik bağ)
.ruby-version                   3.4
```