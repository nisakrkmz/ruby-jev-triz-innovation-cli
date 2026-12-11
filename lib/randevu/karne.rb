# frozen_string_literal: true

module Randevu
  # Oyunlaştırma: poliklinik karnesi, rozet ve ceza puanı. Saf hesap, G/Ç yok.
  module Karne
    # Poliklinik puanı: doluluğu ödüllendirir, bekleme ve fazla mesaiyi cezalandırır (0-100 arası kırpılır).
    BEKLEME_CEZASI = 2.0 # dakika başına
    MESAI_CEZASI   = 0.5 # dakika başına

    def self.puan(metrik)
      ham = metrik.doluluk * 100 - BEKLEME_CEZASI * metrik.ort_bekleme - MESAI_CEZASI * metrik.fazla_mesai
      ham.clamp(0, 100).round
    end

    def self.ceza(metrik) = (BEKLEME_CEZASI * metrik.ort_bekleme + MESAI_CEZASI * metrik.fazla_mesai).round

    def self.harf(puan)
      case puan
      when 80.. then "A"
      when 70...80 then "B"
      when 60...70 then "C"
      when 50...60 then "D"
      else "F"
      end
    end

    def self.rozetler(metrik)
      rozetler = []
      rozetler << "Dolu Salon (doluluk ≥ %85)" if metrik.doluluk >= 0.85
      rozetler << "Hasta Dostu (ort. bekleme ≤ 8 dk)" if metrik.ort_bekleme <= 8
      rozetler << "Mesai Bekçisi (fazla mesai ≤ 10 dk)" if metrik.fazla_mesai <= 10
      rozetler
    end

    # TRIZ'in amacı: bir parametreyi iyileştirirken diğerini bozmamak.
    # Jev, kör fazla kayda göre doluluğu en çok 3 puan kaybedip beklemeyi azalttıysa çelişki aşılmış sayılır.
    def self.celiski_asildi?(once, sonra)
      sonra.doluluk >= once.doluluk - 0.03 && sonra.ort_bekleme < once.ort_bekleme
    end

    # Sekreter oyunu: tahmin ile simülasyondaki gerçek sonucun karşılaştırılması.
    #   gelir/gelmez doğruysa +3, yanlışsa -2 ceza; belki +1 (temkin), Hiçbiri 0 (uydurma yok).
    def self.tahmin_puani(tahmin, geldi)
      case [tahmin, geldi]
      in [:gelir, true] | [:gelmez, false] then 3
      in [:gelir, false] | [:gelmez, true] then -2
      in [:belki, _] then 1
      in [:hicbiri, _] | [nil, _] then 0
      end
    end
  end
end
