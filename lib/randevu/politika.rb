# frozen_string_literal: true

module Randevu
  # Bir hastanın günlük programdaki yeri. ek: bekleme listesinden fazla kayıtla eklendi mi?
  Atama = Data.define(:hasta, :slot, :ek)

  # Aynı günü üç farklı kuralla programlar. Hiçbiri Random kullanmaz.
  module Politika
    ADLAR = {
      fazla_kayit_yok: "Fazla kayıt yok",
      kor_fazla_kayit: "Kör fazla kayıt (önce)",
      jev_tampon: "Jev + TRIZ tampon (sonra)"
    }.freeze

    # Referans: herkes kendi slotunda, boş kalan slot boş kalır.
    def self.fazla_kayit_yok(gun)
      gun.randevulu.each_with_index.map { |hasta, slot| Atama.new(hasta: hasta, slot: slot, ek: false) }
    end

    # Klasik çözüm (çelişkinin kaynağı): hastanın kim olduğuna bakmadan, kapasitenin sabit bir oranı kadar
    # slota eşit aralıklarla ikinci hasta yazılır. Doluluk artar, gelen herkes gelince bekleme patlar.
    def self.kor_fazla_kayit(gun, klinik)
      adet = [(klinik.slot_sayisi * klinik.kor_fazla_kayit_orani).round, gun.bekleme_listesi.size].min
      return fazla_kayit_yok(gun) if adet.zero?

      aralik = klinik.slot_sayisi.fdiv(adet)
      slotlar = (1..adet).map { (it * aralik).round - 1 }
      slotlara_ekle(gun, slotlar)
    end

    # TRIZ çözümü:
    #   #11 Önceden önlem  -> karar randevu gününden ÖNCE verilir, ek hasta bekleme listesinden önceden çağrılır.
    #   #16 Kısmi eylem    -> fazla kayıt "her yere biraz" değil, yalnızca riskli slotlara yapılır.
    #   Koşulda ayırma     -> slot, yalnızca Jev "gelmeme riski yüksek" ve emin olduğunda iki kişilik olur.
    # Jev riskleri olduğundan yüksek söyler (ayar günlerinde ölçüldü); bu yüzden adaylar risk sırasına
    # dizilir ve günde en çok `jev_gunluk_butce` ek hasta yazılır.
    # "Hiçbiri" / düşük güven / API hatası olan hastanın slotuna asla ek hasta yazılmaz (fail-closed).
    def self.jev_tampon(gun, degerlendirmeler, klinik)
      butce = [klinik.jev_gunluk_butce, gun.bekleme_listesi.size].min
      adaylar = degerlendirmeler.each_with_index.select { |d, _| d.tampon? }
      slotlar = adaylar.sort_by { |d, slot| [-d.risk, slot] }.first(butce).map(&:last).sort
      slotlara_ekle(gun, slotlar)
    end

    # Verilen slotlara bekleme listesinden sırayla ek hasta yazar (oyunda kullanıcının planı da budur).
    def self.slotlara_ekle(gun, slotlar)
      ekler = slotlar.zip(gun.bekleme_listesi).map { |slot, hasta| Atama.new(hasta: hasta, slot: slot, ek: true) }
      fazla_kayit_yok(gun) + ekler
    end

    def self.hepsi(gun, klinik, degerlendirmeler)
      {
        fazla_kayit_yok: fazla_kayit_yok(gun),
        kor_fazla_kayit: kor_fazla_kayit(gun, klinik),
        jev_tampon: jev_tampon(gun, degerlendirmeler, klinik)
      }
    end
  end
end
