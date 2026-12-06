# frozen_string_literal: true

module Yenilik
  # id'ler kod içinde Symbol'dür; API'ye giderken String'e çevrilir (bkz. DecisionClient).
  Choice        = Data.define(:id, :label, :hint)
  Solution      = Data.define(:id, :label, :hint, :triz)
  Contradiction = Data.define(:id, :label, :hint, :solutions)
  Problem       = Data.define(:id, :label, :hint, :contradictions)

  # Problem -> Çelişki -> TRIZ çözüm adayı hiyerarşisi (basitleştirilmiş çelişki matrisi).
  module Catalog
    NONE_ID = :hicbiri
    NONE = Choice.new(
      id: NONE_ID,
      label: "Hiçbiri / Diğer",
      hint: "Listedeki seçeneklerin hiçbiri durumu doğru anlatmıyor."
    )

    def self.sol(id, label, triz, hint) = Solution.new(id: id, label: label, hint: hint, triz: triz)

    def self.con(id, label, hint, solutions) = Contradiction.new(id: id, label: label, hint: hint, solutions: solutions)

    def self.prob(id, label, hint, contradictions) = Problem.new(id: id, label: label, hint: hint, contradictions: contradictions)

    PROBLEMS = [
      prob(:yavas_uygulama, "Uygulama yavaş", "Yanıt süreleri uzun, kullanıcılar bekliyor.", [
        con(:tazelik_kaybi, "Veri tazeliği / doğruluğu bozulur", "Hızlanırken kullanıcı eski ya da yanlış veri görebilir.", [
          sol(:onbellekleme, "Önbellekleme (cache) + TTL", "Önceden etki / Dinamiklik", "Sık okunan sonucu önceden saklar, süre dolunca yeniler."),
          sol(:paralellestirme, "Paralelleştirme", "Bölme", "İşi parçalara bölüp aynı anda yürütür."),
          sol(:sunucu_ekle, "Daha fazla sunucu ekle", "Kaba kuvvet (TRIZ dışı)", "Kapasiteyi artırır, mimariyi değiştirmez.")
        ]),
        con(:bellek_maliyeti, "Bellek ve altyapı maliyeti artar", "Hız için daha çok bellek ve makine gerekir.", [
          sol(:tembel_yukleme, "Tembel yükleme (lazy loading)", "Çıkarma", "Veriyi sadece gerektiğinde yükler."),
          sol(:akis_isleme, "Akış (streaming) ile işleme", "Bölme", "Veriyi parça parça işler, tamamını belleğe almaz."),
          sol(:buyuk_makine, "Daha büyük makine al", "Kaba kuvvet (TRIZ dışı)", "Belleği donanımla çözer.")
        ]),
        con(:karmasiklik, "Kod karmaşıklığı artar", "Optimizasyonlar kodu okunmaz hale getirir.", [
          sol(:profil_ve_duzelt, "Profil çıkar, tek darboğazı düzelt", "Yerel kalite", "Sadece ölçülen en yavaş noktayı değiştirir."),
          sol(:asenkron_kuyruk, "Asenkron kuyruk", "Aracı", "Ağır işi arka plana taşır, istek hızlı döner."),
          sol(:bastan_yaz, "Sistemi baştan yaz", "Kaba kuvvet (TRIZ dışı)", "Radikal yeniden yazım.")
        ])
      ]),
      prob(:review_darbogazi, "AI ile çok kod üretiliyor, code review darboğaz oldu", "Günde binlerce satır üretiliyor, insan review yetişemiyor.", [
        con(:teknik_hakimiyet, "Ekibin kodu anlaması ve teknik hakimiyet kaybolur", "Okunmayan kod sahiplenilmez.", [
          sol(:kucuk_pr, "Küçük, odaklı PR'lar", "Bölme", "Review'u küçük parçalara böler."),
          sol(:kademeli_dogrulama, "Kademeli doğrulama (otomatik kapı sonra insan)", "Önceden etki", "Önce makine kontrolleri, sonra sadece kalan risk insana."),
          sol(:review_kaldir, "Review'u kaldır", "Çıkarma (riskli)", "Doğrulama adımını tamamen siler.")
        ]),
        con(:hata_kacirma, "Hata kaçırma riski artar", "Hızlı geçen kodda hatalar prod'a sızar.", [
          sol(:otomatik_test_kapisi, "Otomatik test ve statik analiz kapısı", "Önceden etki", "Hataları review öncesi yakalar."),
          sol(:ikinci_ai_review, "İkinci bir AI'a review yaptır", "Kopyalama", "Üreticiden bağımsız ikinci göz ekler."),
          sol(:daha_cok_reviewer, "Daha çok reviewer ata", "Kaba kuvvet (TRIZ dışı)", "İnsan sayısını artırır.")
        ]),
        con(:teslim_gecikmesi, "Teslim süresi uzar", "PR'lar kuyrukta bekler.", [
          sol(:risk_triyaji, "Karar modeliyle risk triyajı", "Aracı / Ön eleme", "Düşük riskli değişikliği otomatik geçirir, riskliyi insana yollar."),
          sol(:asenkron_review, "Asenkron review kuyruğu", "Aracı", "Review'u engelleyici olmaktan çıkarır."),
          sol(:mesai_uzat, "Mesaiyi uzat", "Kaba kuvvet (TRIZ dışı)", "İnsan emeğini artırır.")
        ])
      ]),
      prob(:yavas_test, "Test süiti çok uzun sürüyor", "CI dakikalarca, hatta saatlerce bekliyor.", [
        con(:guven_kaybi, "Güven azalır, testler atlanır", "Yavaş testler çalıştırılmamaya başlar.", [
          sol(:test_secimi, "Etkilenen testleri seç (test impact analysis)", "Yerel kalite", "Sadece değişikliğe bağlı testleri koşar."),
          sol(:paralel_test, "Testleri paralel koş", "Bölme", "Süiti parçalayıp eşzamanlı çalıştırır."),
          sol(:testleri_sil, "Yavaş testleri sil", "Çıkarma (riskli)", "Kapsamı düşürerek hızlanır.")
        ]),
        con(:ci_maliyeti, "CI maliyeti artar", "Daha çok paralel iş, daha çok fatura.", [
          sol(:ci_onbellegi, "Bağımlılık ve derleme önbelleği", "Önceden etki", "Tekrarlanan hazırlık işini atlar."),
          sol(:test_piramidi, "Test piramidi: çok unit, az uçtan uca", "Yerel kalite", "Pahalı testleri azaltır."),
          sol(:cok_runner, "Daha fazla runner ekle", "Kaba kuvvet (TRIZ dışı)", "Donanımla hızlandırır.")
        ]),
        con(:kararsiz_test, "Kararsız (flaky) test sayısı artar", "Paralellik gizli bağımlılıkları ortaya çıkarır.", [
          sol(:test_izolasyonu, "Testleri izole et (sahte veri ve ağ)", "Ayırma", "Testler birbirinden bağımsız çalışır."),
          sol(:otomatik_tekrar, "Başarısız testi otomatik tekrar çalıştır", "Periyodik eylem", "Geçici hataları maskeler."),
          sol(:flaky_yoksay, "Flaky testleri yok say", "Çıkarma (riskli)", "Sinyali kaybeder.")
        ])
      ]),
      prob(:riskli_yayin, "Yayına çıkmak riskli ve yavaş", "Her deploy korku yaratıyor, yayınlar seyrek.", [
        con(:hiz_guvenlik, "Sık yayın yapınca hata riski artar", "Hız arttıkça prod'a hatalı kod gitme olasılığı yükselir.", [
          sol(:feature_flag, "Feature flag ile kademeli açılış", "Dinamiklik", "Kodu yayınla, özelliği sonra aç."),
          sol(:canary, "Canary dağıtım", "Bölme", "Önce küçük trafik dilimine yayınlar."),
          sol(:yayin_donmasi, "Yayın donması (haftada bir)", "Periyodik eylem", "Yayın sıklığını sınırlar.")
        ]),
        con(:geri_alma, "Geri almak zorlaşır", "Sorun çıkınca eski sürüme dönmek yavaştır.", [
          sol(:mavi_yesil, "Mavi-yeşil dağıtım", "Kopyalama", "Eski sürüm hazır bekler, trafik geri çevrilir."),
          sol(:otomatik_rollback, "Otomatik geri alma (metrik tabanlı)", "Geri besleme", "Hata metriği eşiği aşınca kendiliğinden döner."),
          sol(:elle_plan, "Geri alma planını elle yaz", "Kaba kuvvet (TRIZ dışı)", "İnsan prosedürüne dayanır.")
        ]),
        con(:koordinasyon, "Takımlar arası koordinasyon yükü artar", "Yayın için çok kişi hizalanmalı.", [
          sol(:trunk_based, "Trunk-based geliştirme ve sürekli entegrasyon", "Önceden etki", "Uzun ömürlü dalları ortadan kaldırır."),
          sol(:sozlesme_testi, "Sözleşme (contract) testleri", "Aracı", "Servisler birbirini beklemeden doğrulanır."),
          sol(:yayin_komitesi, "Yayın komitesi kur", "Kaba kuvvet (TRIZ dışı)", "Onay sürecini ağırlaştırır.")
        ])
      ]),
      prob(:bagimlilik_artisi, "Kod tekrarını azaltmak için kütüphane ekledik, dış bağımlılıklar çoğaldı", "Tekrar azaldı ama bağımlılık zinciri büyüdü.", [
        con(:guvenlik_riski, "Dış bağımlılık ve tedarik zinciri güvenlik riski", "Her paket yeni bir saldırı yüzeyi.", [
          sol(:soyutlama_katmani, "Soyutlama katmanı (adapter)", "Aracı", "Bağımlılığı tek noktada izole eder, değiştirmeyi kolaylaştırır."),
          sol(:kilit_ve_tarama, "Sürüm kilidi ve otomatik güvenlik taraması", "Geri besleme", "Bilinen açıkları sürekli denetler."),
          sol(:hepsini_yaz, "Her şeyi kendimiz yazalım", "Tersine çevirme", "Bağımlılığı bırakıp bakım yükünü üstlenir.")
        ]),
        con(:surum_catismasi, "Sürüm çakışmaları ve güncelleme yükü", "Paketler birbirini kırar.", [
          sol(:otomatik_guncelleme, "Otomatik bağımlılık güncelleme PR'ları", "Periyodik eylem", "Küçük adımlarla güncel tutar."),
          sol(:moduler_monolit, "Modüler monolit sınırları", "Bölme", "Bağımlılıkları modül sınırlarında tutar."),
          sol(:surum_dondur, "Sürümleri sonsuza dek dondur", "Çıkarma (riskli)", "Güncellemeyi bırakır.")
        ]),
        con(:ogrenme_maliyeti, "Ekip için öğrenme maliyeti artar", "Her kütüphanenin kendi mantığı var.", [
          sol(:standart_kutuphane, "Mümkün olduğunca standart kütüphaneyi kullan", "Evrensellik", "Tanıdık araçlarla ortak dil kurar."),
          sol(:sablon_repo, "İç örnek ve şablon repo", "Kopyalama", "Doğru kullanımı kopyalanabilir hale getirir."),
          sol(:uzun_egitim, "Uzun eğitim programı", "Kaba kuvvet (TRIZ dışı)", "İnsan zamanına yük bindirir.")
        ])
      ])
    ].freeze

    def self.problems = PROBLEMS

    def self.problem(id) = PROBLEMS.to_h { |p| [p.id, p] }.fetch(id)

    def self.contradiction(problem, id) = problem.contradictions.to_h { |c| [c.id, c] }.fetch(id)

    def self.with_none(options) = options + [NONE]
  end
end
