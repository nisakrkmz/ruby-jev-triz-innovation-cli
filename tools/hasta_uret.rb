# frozen_string_literal: true

# Sentetik hasta verisi üretir: data/hastalar.json
# Gerçek kişi verisi YOKTUR; her alan sabit tohumlu Random ile üretilir, aynı komut aynı dosyayı verir.
#
#   ruby tools/hasta_uret.rb
#
# Not: Buradaki rastgelelik "dünyayı" (hasta profillerini) kurar. Karar olasılıkları yine Jev'den gelir.

require "json"

TOHUM = 20_261_214
GUN_SAYISI = 10 # 1-5 ayar günleri, 6-10 test günleri (bkz. data/klinik.json)
RANDEVULU = 20
BEKLEME_LISTESI = 8

def randevulu_hasta(rng, gun, sira)
  onceki = rng.rand(0..12)
  # Bir grup hastanın geçmişi gelmemelerle dolu, çoğu düzenli gelir.
  gelmeme_egilimi = rng.rand < 0.25 ? rng.rand(0.3..0.8) : rng.rand(0.0..0.15)
  {
    id: format("G%d-%02d", gun, sira),
    yas: rng.rand(18..85),
    onceki_randevu: onceki,
    onceki_gelmeme: (onceki * gelmeme_egilimi).round,
    gun_once: [1, 2, 3, 7, 10, 14, 21, 30, 45, 60].sample(random: rng),
    sms_onay: rng.rand < 0.6,
    mesafe_km: rng.rand(1..60)
  }
end

# Bekleme listesindekiler bir gün önce aranıp teyit alınmış hastalardır.
def bekleme_hastasi(rng, gun, sira)
  onceki = rng.rand(0..8)
  {
    id: format("G%d-B%d", gun, sira),
    yas: rng.rand(18..85),
    onceki_randevu: onceki,
    onceki_gelmeme: (onceki * rng.rand(0.0..0.2)).round,
    gun_once: 1,
    sms_onay: true,
    mesafe_km: rng.rand(1..30)
  }
end

rng = Random.new(TOHUM)
gunler = (1..GUN_SAYISI).map do |gun|
  {
    gun: gun,
    randevulu: (1..RANDEVULU).map { randevulu_hasta(rng, gun, it) },
    bekleme_listesi: (1..BEKLEME_LISTESI).map { bekleme_hastasi(rng, gun, it) }
  }
end

yol = File.expand_path("../data/hastalar.json", __dir__)
File.write(yol, JSON.pretty_generate({ aciklama: "Sentetik veri (tohum #{TOHUM}). Gerçek hasta değildir.", gunler: gunler }) + "\n")
puts "#{yol} yazıldı: #{GUN_SAYISI} gün x (#{RANDEVULU} randevulu + #{BEKLEME_LISTESI} bekleme listesi)"
