# frozen_string_literal: true

module Randevu
  # Bir hasta için Jev kararı ve programın ondan çıkardığı etiket.
  #   :tampon   -> gelmeme riski yüksek, slota bekleme listesinden ek hasta yazılabilir
  #   :normal   -> slot olduğu gibi kalır
  #   :belirsiz -> model "Hiçbiri" dedi ya da emin değil: program cevap UYDURMAZ, fazla kayıt yapmaz
  #   :hata     -> modele ulaşılamadı: yine fazla kayıt yapılmaz (fail-closed)
  Degerlendirme = Data.define(:hasta, :karar, :risk, :etiket, :hata) do
    def tampon? = etiket == :tampon
  end

  # Jev karar noktası: "Bu hasta randevusuna gelir mi?" -> [gelir, belki, gelmez, Hiçbiri]
  module Triyaj
    # Gelmeme riski = P(gelmez) + 0.5 x P(belki), "Hiçbiri" kütlesi dışarıda bırakılarak normalize edilir.
    # Olasılıkların tamamı karar modelinden gelir; burada sabit sayı ya da rand yoktur.
    def self.risk(karar)
      olas = karar.olasiliklar
      bilinen = 1.0 - olas.fetch(Veri::HICBIRI, 0.0)
      return nil if bilinen <= 0.0

      (olas.fetch(:gelmez, 0.0) + 0.5 * olas.fetch(:belki, 0.0)) / bilinen
    end

    # Koşulda ayırma (TRIZ): fazla kayıt yalnızca "gelmeme riski yüksek VE model emin" koşulunda yapılır.
    def self.etiketle(karar, esik:, min_guven:)
      return :hata if karar.nil?
      return :belirsiz if karar.hicbiri? || karar.guven < min_guven

      risk(karar) >= esik ? :tampon : :normal
    end

    def self.degerlendir(hasta, karar, klinik, hata: nil)
      Degerlendirme.new(
        hasta: hasta,
        karar: karar,
        risk: karar && !karar.hicbiri? ? risk(karar) : nil,
        etiket: etiketle(karar, esik: klinik.jev_risk_esigi, min_guven: klinik.jev_min_guven),
        hata: hata
      )
    end

    # Hastaları küçük bir thread havuzuyla paralel sorar (G/Ç beklerken GVL serbest kalır).
    # Her karar geldiğinde blok çağrılır (canlı ekran için). Sonuç, hastaların ilk sırasıyla döner.
    def self.calistir(hastalar, istemci:, soru:, klinik:, paralel: klinik.paralel_istek)
      kuyruk = Queue.new
      hastalar.each_with_index { |hasta, sira| kuyruk << [hasta, sira] }
      sonuclar = Array.new(hastalar.size)
      kilit = Mutex.new

      isciler = Array.new([paralel, 1].max) do
        Thread.new do
          loop do
            hasta, sira = kuyruk.pop(true)
            degerlendirme = tek(hasta, istemci: istemci, soru: soru, klinik: klinik)
            kilit.synchronize do
              sonuclar[sira] = degerlendirme
              yield degerlendirme if block_given?
            end
          end
        rescue ThreadError
          nil # kuyruk boşaldı
        end
      end
      isciler.each(&:join)
      sonuclar
    end

    def self.tek(hasta, istemci:, soru:, klinik:)
      karar = istemci.sec(durum: hasta.durum, talimat: soru.fetch(:talimat), secenekler: soru.fetch(:secenekler))
      degerlendir(hasta, karar, klinik)
    rescue KararHatasi => e
      degerlendir(hasta, nil, klinik, hata: e.message)
    end
  end
end
