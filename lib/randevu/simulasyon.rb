# frozen_string_literal: true

module Randevu
  # Bir günün ölçümü. Çelişkinin iki ucu: doluluk (%) ↑ ↔ bekleme (dk) ↓
  Metrik = Data.define(:doluluk, :ort_bekleme, :p90_bekleme, :fazla_mesai, :gorulen, :ek_hasta) do
    def self.ortalama(metrikler)
      alanlar = members.to_h { |alan| [alan, metrikler.sum { it.public_send(alan) }.fdiv(metrikler.size)] }
      new(**alanlar)
    end
  end

  # Tek doktorlu poliklinik kuyruğu. Doktor, gelmiş hastaları varış sırasıyla muayene eder.
  module Simulasyon
    def self.gun(atamalar, gercekler, klinik)
      seans = klinik.seans_dk
      gelenler = atamalar.filter_map do |atama|
        gercek = gercekler.fetch(atama.hasta.id)
        next unless gercek.geldi

        randevu = atama.slot * klinik.slot_dk
        { randevu: randevu, varis: randevu + gercek.varis_sapma_dk, muayene: gercek.muayene_dk, slot: atama.slot }
      end

      doktor_bos = 0.0
      mesgul = 0.0
      beklemeler = gelenler.sort_by { [it[:varis], it[:slot]] }.map do |hasta|
        baslama = [doktor_bos, hasta[:varis]].max
        bitis = baslama + hasta[:muayene]
        mesgul += [[bitis, seans].min - [baslama, seans].min, 0.0].max # seans içindeki çalışma
        doktor_bos = bitis
        # Hastanın beklediği süre: randevu saatini (erken geldiyse) ya da varışını (geç geldiyse) aşan kısım.
        [baslama - [hasta[:varis], hasta[:randevu]].max, 0.0].max
      end

      Metrik.new(
        doluluk: mesgul / seans,
        ort_bekleme: beklemeler.empty? ? 0.0 : beklemeler.sum / beklemeler.size,
        p90_bekleme: yuzdelik(beklemeler, 0.9),
        fazla_mesai: [doktor_bos - seans, 0.0].max,
        gorulen: gelenler.size,
        ek_hasta: atamalar.count(&:ek)
      )
    end

    # Aynı programı farklı dünya tohumlarıyla tekrar tekrar oynatıp ortalamasını alır.
    def self.tekrarla(atamalar, klinik, tohumlar)
      hastalar = atamalar.map(&:hasta)
      Metrik.ortalama(tohumlar.map { gun(atamalar, Dunya.ornekle(hastalar, tohum: it, klinik: klinik), klinik) })
    end

    def self.yuzdelik(degerler, oran)
      return 0.0 if degerler.empty?

      sirali = degerler.sort
      sirali[((sirali.size - 1) * oran).round]
    end
  end
end
