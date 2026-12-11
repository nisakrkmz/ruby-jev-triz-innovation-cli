# frozen_string_literal: true

require "zlib"

module Randevu
  # Bir hastanın o gün gerçekte ne yaptığı (simülasyonun "gerçeği").
  Gercek = Data.define(:geldi, :varis_sapma_dk, :muayene_dk)

  # SİMÜLE EDİLEN DÜNYA. Karar modeli bu modülü hiç görmez.
  #
  # Buradaki Random, hastaların gelip gelmediğini ve muayene sürelerini simüle eder (deney ortamı).
  # Kararın olasılıkları ise Jev'den gelir; politikalar Random kullanmaz.
  #
  # Gelme olasılığı, randevu gelmeme (no-show) literatüründe sık geçen etkenlerle kurulmuş basit bir
  # lojistik modeldir: geçmiş gelmeme oranı, randevunun ne kadar önce alındığı, hatırlatma teyidi,
  # uzaklık ve yaş. Katsayılar bu proje için seçilmiştir; gerçek bir hastaneden kalibre EDİLMEMİŞTİR.
  module Dunya
    def self.gelme_olasiligi(hasta)
      gelmeme_orani = hasta.onceki_randevu.zero? ? 0.15 : hasta.onceki_gelmeme.fdiv(hasta.onceki_randevu)
      z = 2.9 -
          4.0 * gelmeme_orani -
          0.03 * hasta.gun_once +
          (hasta.sms_onay ? 0.8 : -0.4) -
          0.015 * hasta.mesafe_km
      z += 0.3 if hasta.yas >= 65
      z -= 0.3 if hasta.yas < 30
      1.0 / (1.0 + Math.exp(-z))
    end

    # Aynı (tohum, hasta) çifti her politikada aynı sonucu verir (ortak rastgele sayılar):
    # politikalar arasındaki fark şanstan değil, karardan gelir.
    def self.ornekle(hastalar, tohum:, klinik:)
      alt, ust = klinik.varis_sapma_dk
      hastalar.to_h do |hasta|
        rng = Random.new(tohum * 1_000_003 + Zlib.crc32(hasta.id))
        geldi = rng.rand < gelme_olasiligi(hasta)
        varis = rng.rand(alt.to_f..ust.to_f)
        muayene = [normal(rng, klinik.muayene_dk_ortalama, klinik.muayene_dk_sapma), klinik.muayene_dk_min].max
        [hasta.id, Gercek.new(geldi: geldi, varis_sapma_dk: varis, muayene_dk: muayene)]
      end
    end

    # Box-Muller
    def self.normal(rng, ortalama, sapma)
      u1 = 1.0 - rng.rand # (0, 1]
      u2 = rng.rand
      ortalama + sapma * Math.sqrt(-2.0 * Math.log(u1)) * Math.cos(2.0 * Math::PI * u2)
    end
  end
end
