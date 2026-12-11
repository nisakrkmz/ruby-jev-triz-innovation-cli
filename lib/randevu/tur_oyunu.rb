# frozen_string_literal: true

module Randevu
  # Turlu fazla kayıt oyunu: vakanın kendi kararını oynatır. Her tur bir gün:
  # sen hasta kartlarına bakıp bekleme listesinden en çok `jev_gunluk_butce` ek hastayı hangi slotlara
  # yazacağını seçersin; Jev aynı anda (arka plan thread'inde) 20 hastayı triyaj eder. Sonra üç plan
  # (sen, Jev + TRIZ, kör fazla kayıt) aynı dünya tohumlarıyla simüle edilip puanlanır.
  class TurOyunu
    TUR_SAYISI = 3

    TurSonucu = Data.define(:gun, :metrikler, :sen_slotlar, :jev_slotlar, :kor_slotlar, :sen_ms, :jev_ms, :belirsiz) do
      def puan(oyuncu) = Karne.puan(metrikler.fetch(oyuncu))

      def kazanan
        case puan(:sen) <=> puan(:jev)
        in 1 then :sen
        in -1 then :jev
        in 0 then :berabere
        end
      end
    end

    OYUNCULAR = { sen: "Sen", jev: "Jev + TRIZ", kor: "Kör fazla kayıt" }.freeze

    def initialize(istemci:, gunler:, soru:, klinik:, girdi: $stdin, cikti: $stdout)
      @istemci = istemci
      @gunler = gunler
      @soru = soru
      @klinik = klinik
      @girdi = girdi
      @cikti = cikti
      @sonuclar = []
    end

    def sonuclar = @sonuclar.dup

    def oyna
      @cikti.puts <<~GIRIS

        FAZLA KAYIT OYUNU — #{@gunler.size} tur
        Her turda bir günün 20 hastasını görürsün. Bekleme listesinden en çok #{@klinik.jev_gunluk_butce} ek hastayı
        hangi slotlara yazacağını seç: gelmeyecek hastanın slotunu doldurursan doluluk artar, gelecek hastanınkini
        doldurursan bekleme ve fazla mesai artar. Jev aynı anda karar veriyor. Puan = doluluk(%) − 2×bekleme(dk) − 0,5×mesai(dk).
      GIRIS
      @gunler.each.with_index(1) { |gun, no| tur(gun, no) }
    rescue Oyun::GirdiBitti
      @cikti.puts "\nGiriş sona erdi."
    ensure
      karne_bas
    end

    private

    def butce(gun) = [@klinik.jev_gunluk_butce, gun.bekleme_listesi.size].min

    def tur(gun, no)
      jev = Thread.new { olc { Triyaj.calistir(gun.randevulu, istemci: @istemci, soru: @soru, klinik: @klinik) } }
      jev.report_on_exception = false

      @cikti.puts "\n#{'=' * 18} TUR #{no}/#{@gunler.size} · Gün #{gun.no} #{'=' * 18}"
      gun.randevulu.each.with_index(1) do |hasta, slot|
        @cikti.puts format("  %2d) %s  %s", slot, @klinik.saat((slot - 1) * @klinik.slot_dk), hasta.ozet)
      end
      sen_slotlar, sen_ms = olc { slot_iste(gun) }
      degerlendirmeler, jev_ms = jev.value

      planlar = {
        sen: Politika.slotlara_ekle(gun, sen_slotlar),
        jev: Politika.jev_tampon(gun, degerlendirmeler, @klinik),
        kor: Politika.kor_fazla_kayit(gun, @klinik)
      }
      ek_slotlar = planlar.transform_values { |plan| plan.select(&:ek).map(&:slot) }
      tohumlar = (1..@klinik.tekrar).map { gun.no * 1000 + it }
      sonuc = TurSonucu.new(
        gun: gun.no,
        metrikler: planlar.transform_values { Simulasyon.tekrarla(it, @klinik, tohumlar) },
        sen_slotlar: ek_slotlar.fetch(:sen),
        jev_slotlar: ek_slotlar.fetch(:jev),
        kor_slotlar: ek_slotlar.fetch(:kor),
        sen_ms: sen_ms,
        jev_ms: jev_ms,
        belirsiz: degerlendirmeler.count { %i[belirsiz hata].include?(it.etiket) }
      )
      @sonuclar << sonuc
      tur_sonucu_bas(sonuc)
    end

    def slot_iste(gun)
      ust = butce(gun)
      loop do
        @cikti.print "Ek hasta yazacağın slotlar (en çok #{ust}, ör. 3,8,15; hiç istemiyorsan 0): "
        satir = @girdi.gets or raise Oyun::GirdiBitti
        slotlar = slotlari_ayir(satir, gun.randevulu.size, ust)
        return slotlar if slotlar

        @cikti.puts "Geçersiz: 1-#{gun.randevulu.size} arası, en çok #{ust} farklı numara gir ya da 0."
      end
    end

    def slotlari_ayir(satir, slot_sayisi, ust)
      parcalar = satir.split(/[\s,]+/).reject(&:empty?)
      return [] if parcalar == ["0"]

      sayilar = parcalar.map { Integer(it, 10, exception: false) }
      return nil if sayilar.empty? || sayilar.any? { it.nil? || !it.between?(1, slot_sayisi) }
      return nil if sayilar.uniq.size != sayilar.size || sayilar.size > ust

      sayilar.sort.map { it - 1 }
    end

    def tur_sonucu_bas(sonuc)
      @cikti.puts "\n  Senin slotların: #{slot_metni(sonuc.sen_slotlar)} (#{sonuc.sen_ms} ms düşündün)"
      @cikti.puts "  Jev'in slotları: #{slot_metni(sonuc.jev_slotlar)} (20 karar #{sonuc.jev_ms} ms" \
                  "#{sonuc.belirsiz.positive? ? ", #{sonuc.belirsiz} hasta Hiçbiri/emin değil → dokunulmadı" : ''})"
      @cikti.puts "  Kör fazla kayıt: #{slot_metni(sonuc.kor_slotlar)} (hastaya bakmadan, eşit aralıklarla)"
      @cikti.puts
      OYUNCULAR.each do |oyuncu, ad|
        m = sonuc.metrikler.fetch(oyuncu)
        puan = Karne.puan(m)
        @cikti.puts format("  %-16s doluluk %5.1f%%  bekleme %4.1f dk  mesai %4.1f dk  ceza -%-3d puan %3d (%s)",
                           ad, m.doluluk * 100, m.ort_bekleme, m.fazla_mesai, Karne.ceza(m), puan, Karne.harf(puan))
      end
      @cikti.puts "  Turu kazanan: #{{ sen: 'SEN', jev: 'JEV', berabere: 'berabere' }.fetch(sonuc.kazanan)}"
      @cikti.puts "  Çelişki Avcısı: kör fazla kayda göre doluluğu koruyup beklemeyi düşürdün!" if
        Karne.celiski_asildi?(sonuc.metrikler.fetch(:kor), sonuc.metrikler.fetch(:sen))
    end

    def slot_metni(slotlar) = slotlar.empty? ? "yok" : slotlar.map { it + 1 }.join(", ")

    def karne_bas
      return if @sonuclar.empty?

      toplam = OYUNCULAR.keys.to_h { |o| [o, @sonuclar.sum { it.puan(o) }] }
      kazanilan = @sonuclar.map(&:kazanan).tally
      rozetler = rozetler(kazanilan)
      @cikti.puts <<~KARNE

        ================ FAZLA KAYIT KARNESİ ================
        Tur: #{@sonuclar.size} · Sen #{kazanilan.fetch(:sen, 0)} - #{kazanilan.fetch(:jev, 0)} Jev (berabere #{kazanilan.fetch(:berabere, 0)})
        Toplam puan: Sen #{toplam[:sen]} · Jev #{toplam[:jev]} · Kör fazla kayıt #{toplam[:kor]}
        Karar süresi: sen ort. #{ortalama(@sonuclar.map(&:sen_ms))} ms/tur · Jev ort. #{ortalama(@sonuclar.map(&:jev_ms))} ms/tur (20 hasta)
        Rozetler: #{rozetler.join(', ')}
        =====================================================
      KARNE
    end

    def rozetler(kazanilan)
      sen = kazanilan.fetch(:sen, 0)
      jev = kazanilan.fetch(:jev, 0)
      liste = [if sen > jev then "Baş Sekreter (Jev'i geçtin)"
               elsif sen == jev then "Jev'le Başa Baş"
               else "Çırak Sekreter (Jev #{jev - sen} tur önde)"
               end]
      kor_yenildi = @sonuclar.all? { it.puan(:sen) > it.puan(:kor) }
      liste << "Kör Kayda Son (her turda kör fazla kaydı geçtin)" if kor_yenildi
      liste << "Çelişki Avcısı" if @sonuclar.any? { Karne.celiski_asildi?(it.metrikler.fetch(:kor), it.metrikler.fetch(:sen)) }
      liste
    end

    def ortalama(sayilar) = sayilar.empty? ? 0 : sayilar.sum.fdiv(sayilar.size).round

    def olc
      t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC, :millisecond)
      sonuc = yield
      [sonuc, Process.clock_gettime(Process::CLOCK_MONOTONIC, :millisecond) - t0]
    end
  end
end
