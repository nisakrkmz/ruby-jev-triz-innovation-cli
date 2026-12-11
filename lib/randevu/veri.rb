# frozen_string_literal: true

require "json"

module Randevu
  # Jev'e gösterilen hasta kartı. Gerçek gelme olasılığı burada YOKTUR (bkz. Dunya).
  Hasta = Data.define(:id, :yas, :onceki_randevu, :onceki_gelmeme, :gun_once, :sms_onay, :mesafe_km) do
    # Jev'e giden "state". Anahtarlar Türkçe ve açıklayıcı; model yalnızca bunları görür.
    def durum
      {
        yas: yas,
        onceki_randevu_sayisi: onceki_randevu,
        onceki_gelmedigi_randevu_sayisi: onceki_gelmeme,
        randevu_kac_gun_once_alindi: gun_once,
        sms_hatirlatmasini_onayladi: sms_onay,
        hastaneye_uzaklik_km: mesafe_km
      }
    end

    def ozet
      sms = sms_onay ? "SMS onaylı" : "SMS onaysız"
      "#{yas} yaş, #{onceki_gelmeme}/#{onceki_randevu} gelmeme, #{gun_once} gün önce, #{sms}, #{mesafe_km} km"
    end
  end

  Gun = Data.define(:no, :randevulu, :bekleme_listesi)

  Secenek = Data.define(:id, :etiket, :ipucu)

  Klinik = Data.define(
    :baslangic_saati, :slot_dk, :slot_sayisi, :muayene_dk_ortalama, :muayene_dk_sapma, :muayene_dk_min,
    :varis_sapma_dk, :kor_fazla_kayit_orani, :jev_risk_esigi, :jev_min_guven, :jev_gunluk_butce,
    :ayar_gunleri, :test_gunleri, :tekrar, :paralel_istek
  ) do
    def seans_dk = slot_dk * slot_sayisi

    # 0. dakikadan itibaren "09:15" gibi saat yazar.
    def saat(dakika)
      saat, dk = baslangic_saati.split(":").map { Integer(it, 10) }
      toplam = saat * 60 + dk + dakika.round
      format("%02d:%02d", toplam / 60, toplam % 60)
    end
  end

  # data/ altındaki JSON dosyalarını okur. Eksik alan sessizce nil olmaz: fetch / Data KeyError-ArgumentError verir.
  module Veri
    KLASOR = File.expand_path("../../data", __dir__)
    HICBIRI = :hicbiri

    def self.oku(ad, klasor: KLASOR) = JSON.parse(File.read(File.join(klasor, ad)), symbolize_names: true)

    def self.klinik(klasor: KLASOR)
      ham = oku("klinik.json", klasor: klasor)
      Klinik.new(**ham.except(:aciklama))
    end

    def self.soru(klasor: KLASOR)
      ham = oku("secenekler.json", klasor: klasor)
      secenekler = ham.fetch(:secenekler).map { Secenek.new(id: it.fetch(:id).to_sym, etiket: it.fetch(:etiket), ipucu: it.fetch(:ipucu)) }
      raise ArgumentError, "secenekler.json içinde 'hicbiri' seçeneği olmalı" unless secenekler.any? { it.id == HICBIRI }

      { soru: ham.fetch(:soru), talimat: ham.fetch(:talimat), secenekler: secenekler.freeze }
    end

    def self.gunler(klasor: KLASOR)
      oku("hastalar.json", klasor: klasor).fetch(:gunler).map do |gun|
        Gun.new(
          no: gun.fetch(:gun),
          randevulu: gun.fetch(:randevulu).map { Hasta.new(**it) }.freeze,
          bekleme_listesi: gun.fetch(:bekleme_listesi).map { Hasta.new(**it) }.freeze
        )
      end
    end
  end
end
