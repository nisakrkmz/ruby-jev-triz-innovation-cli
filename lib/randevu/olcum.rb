# frozen_string_literal: true

module Randevu
  # Bir koşu = bir simüle gün (20 randevu, kendi hasta listesi). Her koşu, aynı programı
  # `klinik.tekrar` farklı dünya tohumuyla oynatıp ortalar. Tek koşu gürültüdür; en az 5 koşu raporlanır.
  Kosu = Data.define(:gun, :metrikler, :degerlendirmeler)

  module Olcum
    SATIRLAR = [
      [:doluluk, "↑ Poliklinik doluluğu (%)", 100.0],
      [:ort_bekleme, "↓ Ortalama hasta bekleme (dk)", 1.0],
      [:p90_bekleme, "P90 hasta bekleme (dk)", 1.0],
      [:fazla_mesai, "Doktor fazla mesaisi (dk)", 1.0],
      [:gorulen, "Muayene edilen hasta (kişi/gün)", 1.0],
      [:ek_hasta, "Fazla kayıt (ek hasta/gün)", 1.0]
    ].freeze

    def self.kosu(gun, degerlendirmeler, klinik)
      tohumlar = (1..klinik.tekrar).map { gun.no * 1000 + it }
      planlar = Politika.hepsi(gun, klinik, degerlendirmeler)
      Kosu.new(gun: gun.no, metrikler: planlar.transform_values { Simulasyon.tekrarla(it, klinik, tohumlar) },
               degerlendirmeler: degerlendirmeler)
    end

    def self.degerler(kosular, politika, alan) = kosular.map { it.metrikler.fetch(politika).public_send(alan) }

    def self.ortalama(sayilar) = sayilar.sum.fdiv(sayilar.size)

    def self.sapma(sayilar)
      return 0.0 if sayilar.size < 2

      ort = ortalama(sayilar)
      Math.sqrt(sayilar.sum { (it - ort)**2 } / (sayilar.size - 1))
    end

    def self.karar_sureleri(kosular) = kosular.flat_map(&:degerlendirmeler).filter_map { it.karar&.sure_ms }

    def self.hucre(sayilar, carpan) = format("%.1f ± %.1f", ortalama(sayilar) * carpan, sapma(sayilar) * carpan)

    # README'nin ilk ekranındaki öncesi/sonrası tablosu (markdown).
    def self.ozet_tablosu(kosular)
      basliklar = ["Ölçüm (#{kosular.size} koşu ort. ± ss)", *Politika::ADLAR.values]
      satirlar = SATIRLAR.map do |alan, ad, carpan|
        [ad, *Politika::ADLAR.keys.map { hucre(degerler(kosular, it, alan), carpan) }]
      end
      sureler = karar_sureleri(kosular)
      jev_sure = sureler.empty? ? "ölçüm yok" : "#{ortalama(sureler).round} (min #{sureler.min}, maks #{sureler.max})"
      satirlar << ["Karar süresi (ms / hasta)", "—", "—", jev_sure]
      markdown(basliklar, satirlar)
    end

    def self.kosu_tablosu(kosular)
      basliklar = ["Koşu (gün)", "Kör: doluluk % / bekleme dk", "Jev: doluluk % / bekleme dk", "Jev etiketleri (tampon/normal/Hiçbiri-belirsiz/hata)"]
      satirlar = kosular.map do |kosu|
        kor = kosu.metrikler.fetch(:kor_fazla_kayit)
        jev = kosu.metrikler.fetch(:jev_tampon)
        etiket = kosu.degerlendirmeler.map(&:etiket).tally
        [kosu.gun.to_s,
         format("%.1f / %.1f", kor.doluluk * 100, kor.ort_bekleme),
         format("%.1f / %.1f", jev.doluluk * 100, jev.ort_bekleme),
         %i[tampon normal belirsiz hata].map { etiket.fetch(it, 0) }.join(" / ")]
      end
      markdown(basliklar, satirlar)
    end

    def self.markdown(basliklar, satirlar)
      [basliklar, basliklar.map { "---" }, *satirlar].map { "| #{it.join(' | ')} |" }.join("\n")
    end
  end
end
