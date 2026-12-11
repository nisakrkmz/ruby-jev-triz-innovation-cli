# frozen_string_literal: true

require "minitest/autorun"
require "stringio"
require "tmpdir"
require_relative "../lib/randevu"

module TestYardimcisi
  KLINIK = Randevu::Veri.klinik
  SORU = Randevu::Veri.soru

  def karar(secim, olasiliklar, guven: 0.8, sure_ms: 120)
    Randevu::Karar.new(secim: secim, olasiliklar: olasiliklar, guven: guven, sure_ms: sure_ms)
  end

  def gelmez_karari = karar(:gelmez, { gelir: 0.1, belki: 0.1, gelmez: 0.8, hicbiri: 0.0 })

  def gelir_karari = karar(:gelir, { gelir: 0.85, belki: 0.1, gelmez: 0.05, hicbiri: 0.0 })

  def hicbiri_karari = karar(:hicbiri, { gelir: 0.05, belki: 0.05, gelmez: 0.1, hicbiri: 0.8 })

  def hasta(id, **degisen)
    Randevu::Hasta.new(id: id, yas: 40, onceki_randevu: 4, onceki_gelmeme: 0, gun_once: 7, sms_onay: true, mesafe_km: 10, **degisen)
  end

  def gun(randevulu: 20, bekleme: 8)
    Randevu::Gun.new(
      no: 1,
      randevulu: (1..randevulu).map { hasta(format("T-%02d", it)) },
      bekleme_listesi: (1..bekleme).map { hasta("T-B#{it}") }
    )
  end

  # Gerçek istemciyle aynı "ördek": #sec. Hastaya göre hazır karar döndürür, ağa çıkmaz.
  class SahteModel
    attr_reader :cagrilar

    def initialize(kararlar = {}, varsayilan: nil, hata: nil)
      @kararlar = kararlar
      @varsayilan = varsayilan
      @hata = hata
      @cagrilar = Queue.new
    end

    def model = "sahte-jev"

    def sec(durum:, talimat:, secenekler:)
      @cagrilar << { durum: durum, talimat: talimat, secenekler: secenekler.map(&:id) }
      raise Randevu::KararHatasi, @hata if @hata

      @kararlar.fetch(durum, @varsayilan) || raise(Randevu::KararHatasi, "SahteModel: hazır yanıt yok")
    end
  end
end
