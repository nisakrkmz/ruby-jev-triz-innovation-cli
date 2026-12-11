# frozen_string_literal: true

require "json"

module Randevu
  # Komut satırı: ruby uygulama.rb [demo|olc|oyna|tahmin|yardim] [--gun N] [--kosu N] [--ayar]
  class CLI
    KOMUTLAR = %w[demo olc oyna tahmin yardim].freeze
    OLCUM_KLASORU = File.expand_path("../../olcumler", __dir__)

    def initialize(argv, cikti: $stdout, girdi: $stdin, istemci: nil, klinik: Veri.klinik, gunler: Veri.gunler, soru: Veri.soru,
                   olcum_klasoru: OLCUM_KLASORU)
      @olcum_klasoru = olcum_klasoru
      @komut = argv.first && !argv.first.start_with?("--") ? argv.first : "demo"
      @secenekler = secenekleri_ayir(argv)
      @ayar = argv.include?("--ayar")
      @cikti = cikti
      @girdi = girdi
      @istemci = istemci
      @klinik = klinik
      @gunler = gunler
      @soru = soru
    end

    def calistir
      case @komut
      when "demo" then demo
      when "olc" then olc
      when "oyna" then TurOyunu.new(istemci: istemci, gunler: oyun_gunleri, soru: @soru, klinik: @klinik, girdi: @girdi, cikti: @cikti).oyna
      when "tahmin" then Oyun.new(istemci: istemci, gun: gun_sec, soru: @soru, klinik: @klinik, girdi: @girdi, cikti: @cikti).oyna
      when "yardim" then yardim
      else
        @cikti.puts "Bilinmeyen komut: #{@komut}"
        yardim
      end
    end

    private

    def istemci = @istemci ||= KararIstemcisi.ortamdan

    def secenekleri_ayir(argv)
      argv.each_cons(2).each_with_object({}) do |(anahtar, deger), sonuc|
        next unless %w[--gun --kosu].include?(anahtar)

        sayi = Integer(deger, 10, exception: false)
        sonuc[anahtar.delete_prefix("--").to_sym] = sayi if sayi&.positive?
      end
    end

    def gun_sec
      no = @secenekler.fetch(:gun, 1)
      @gunler.detect { it.no == no } || abort("Gün #{no} yok. Geçerli günler: #{@gunler.map(&:no).join(', ')}")
    end

    # Oyun --gun ile seçilen günden başlar, sonraki günlerle devam eder.
    def oyun_gunleri = @gunler.rotate(@gunler.index(gun_sec)).first(TurOyunu::TUR_SAYISI)

    # Kurallar (bütçe, eşikler) yalnızca ayar günlerine bakılarak seçildi; README'deki sonuç test günlerinden gelir.
    def olcum_seti = @ayar ? [:ayar, @klinik.ayar_gunleri] : [:test, @klinik.test_gunleri]

    def vaka_basligi
      @cikti.puts <<~BASLIK
        ==================================================================
        VAKA: Hastane randevusunda fazla kayıt (Dahiliye, tek doktor, #{@klinik.slot_sayisi} slot x #{@klinik.slot_dk} dk)
        ↑ İyileşen: poliklinik doluluğu (%)   ↓ Bozulan: hasta bekleme süresi (dk)
        TRIZ: #11 Önceden önlem + #16 Kısmi eylem + koşulda ayırma (yalnızca riskli slota ek hasta)
        Jev karar noktası: "#{@soru.fetch(:soru)}" → [Gelir, Belki, Gelmez, Hiçbiri]
        Model: #{istemci.respond_to?(:model) ? istemci.model : 'sahte model'}
        ==================================================================
      BASLIK
    end

    # Canlı demo: bir günün 20 hastasını Jev'e sorar, kararları geldikçe (ms ile) basar,
    # sonra aynı günü üç politikayla simüle eder.
    def demo
      gun = gun_sec
      vaka_basligi
      @cikti.puts "Gün #{gun.no}: #{gun.randevulu.size} hasta Jev'e soruluyor (#{@klinik.paralel_istek} paralel istek)...\n\n"
      degerlendirmeler, duvar_ms = olc_ms { triyaj(gun) }
      karar_ozeti(degerlendirmeler, duvar_ms)

      kosu = Olcum.kosu(gun, degerlendirmeler, @klinik)
      @cikti.puts "\nGün #{gun.no} simülasyonu (#{@klinik.tekrar} tekrar ortalaması):\n\n"
      @cikti.puts gun_tablosu(kosu)
      karne_bas(kosu)
      @cikti.puts "\n5 koşuluk ölçüm için: ruby uygulama.rb olc   ·   oyun için: ruby uygulama.rb oyna"
    end

    def olc
      set, numaralar = olcum_seti
      gunler = @gunler.select { numaralar.include?(it.no) }.first(@secenekler.fetch(:kosu, numaralar.size))
      vaka_basligi
      @cikti.puts "Ölçüm (#{set} günleri #{gunler.map(&:no).join(', ')}): #{gunler.size} koşu " \
                  "(her koşu = 1 simüle gün, #{@klinik.tekrar} tekrar)\n\n"
      kosular = gunler.map do |gun|
        @cikti.puts "Koşu #{gun.no}: triyaj..."
        degerlendirmeler, duvar_ms = olc_ms { triyaj(gun, sessiz: true) }
        @cikti.puts "  #{degerlendirmeler.size} karar, #{duvar_ms} ms (duvar saati)"
        Olcum.kosu(gun, degerlendirmeler, @klinik)
      end

      ozet = Olcum.ozet_tablosu(kosular)
      detay = Olcum.kosu_tablosu(kosular)
      @cikti.puts "\n#{ozet}\n\n#{detay}\n"
      kaydet(set, kosular, ozet, detay)
    end

    def triyaj(gun, sessiz: false)
      Triyaj.calistir(gun.randevulu, istemci: istemci, soru: @soru, klinik: @klinik) do |d|
        @cikti.puts karar_satiri(d, gun) unless sessiz
      end
    end

    def karar_satiri(d, gun)
      slot = gun.randevulu.index(d.hasta)
      bas = format("%-6s %s", d.hasta.id, @klinik.saat(slot * @klinik.slot_dk))
      case d.etiket
      in :hata
        "#{bas}  [  hata ] #{d.hata} → fazla kayıt YOK"
      else
        dagilim = d.karar.sirali.first(3).map { |id, p| format("%s %%%d", id, (p * 100).round) }.join(" | ")
        risk = d.risk ? format("risk %.2f", d.risk) : "risk —"
        format("%s  [%5d ms] %-34s %s → %s", bas, d.karar.sure_ms, dagilim, risk, etiket_aciklama(d))
      end
    end

    def etiket_aciklama(d)
      case d.etiket
      in :tampon then "TAMPON (bekleme listesinden ek hasta)"
      in :normal then "normal"
      in :belirsiz if d.karar.hicbiri? then "Hiçbiri: cevap uydurulmadı, fazla kayıt YOK"
      in :belirsiz then format("emin değil (güven %%%d), fazla kayıt YOK", (d.karar.guven * 100).round)
      end
    end

    def karar_ozeti(degerlendirmeler, duvar_ms)
      sureler = degerlendirmeler.filter_map { it.karar&.sure_ms }
      etiketler = degerlendirmeler.map(&:etiket).tally
      @cikti.puts "\nKarar süresi: ort. #{sureler.empty? ? '—' : (sureler.sum / sureler.size)} ms " \
                  "(min #{sureler.min || '—'}, maks #{sureler.max || '—'}) · #{degerlendirmeler.size} hasta toplam #{duvar_ms} ms"
      @cikti.puts "Etiketler: " + %i[tampon normal belirsiz hata].map { "#{it} #{etiketler.fetch(it, 0)}" }.join(", ")
    end

    def gun_tablosu(kosu)
      basliklar = ["Politika", "Doluluk %", "Ort. bekleme dk", "P90 bekleme dk", "Fazla mesai dk", "Ek hasta", "Puan"]
      satirlar = kosu.metrikler.map do |ad, m|
        puan = Karne.puan(m)
        [Politika::ADLAR.fetch(ad), format("%.1f", m.doluluk * 100), format("%.1f", m.ort_bekleme),
         format("%.1f", m.p90_bekleme), format("%.1f", m.fazla_mesai), m.ek_hasta.round.to_s, "#{puan} (#{Karne.harf(puan)})"]
      end
      metin_tablosu(basliklar, satirlar)
    end

    def karne_bas(kosu)
      once = kosu.metrikler.fetch(:kor_fazla_kayit)
      sonra = kosu.metrikler.fetch(:jev_tampon)
      @cikti.puts "\nKARNE"
      kosu.metrikler.each do |ad, m|
        rozetler = Karne.rozetler(m)
        @cikti.puts "  #{Politika::ADLAR.fetch(ad).ljust(26)} rozetler: #{rozetler.empty? ? '—' : rozetler.join(', ')}"
      end
      if Karne.celiski_asildi?(once, sonra)
        @cikti.puts "  Çelişki Avcısı: doluluk korunurken (#{format('%.1f', once.doluluk * 100)} → #{format('%.1f', sonra.doluluk * 100)}%) " \
                    "bekleme azaldı (#{format('%.1f', once.ort_bekleme)} → #{format('%.1f', sonra.ort_bekleme)} dk)."
      else
        @cikti.puts "  Bu gün çelişki aşılamadı: Jev + TRIZ, kör fazla kayda göre doluluğu korurken beklemeyi düşüremedi."
      end
    end

    def metin_tablosu(basliklar, satirlar)
      tum = [basliklar, *satirlar]
      genislik = basliklar.each_index.map { |i| tum.map { it[i].length }.max }
      cizgi = "+#{genislik.map { '-' * (it + 2) }.join('+')}+"
      satir = ->(hucreler) { "| #{hucreler.each_with_index.map { |h, i| h.ljust(genislik[i]) }.join(' | ')} |" }
      [cizgi, satir.(basliklar), cizgi, *satirlar.map(&satir), cizgi].join("\n")
    end

    def kaydet(set, kosular, ozet, detay)
      Dir.mkdir(@olcum_klasoru) unless Dir.exist?(@olcum_klasoru)
      model = istemci.respond_to?(:model) ? istemci.model : "sahte"
      komut = set == :ayar ? "ruby uygulama.rb olc --ayar" : "ruby uygulama.rb olc"
      File.write(File.join(@olcum_klasoru, "olcum_#{set}.md"), <<~MD)
        # Ölçüm: #{set} günleri (#{kosular.map(&:gun).join(', ')})

        Model: `#{model}` · #{kosular.size} koşu · her koşu #{@klinik.tekrar} tekrar · Jev günlük bütçe #{@klinik.jev_gunluk_butce} · komut: `#{komut}`

        #{ozet}

        #{detay}
      MD
      kararlar = kosular.flat_map(&:degerlendirmeler).map do |d|
        { hasta: d.hasta.id, etiket: d.etiket, risk: d.risk&.round(3), hata: d.hata,
          secim: d.karar&.secim, guven: d.karar&.guven, sure_ms: d.karar&.sure_ms, olasiliklar: d.karar&.olasiliklar }
      end
      File.write(File.join(@olcum_klasoru, "jev_kararlari_#{set}.json"), JSON.pretty_generate(kararlar) + "\n")
      @cikti.puts "Kaydedildi: olcumler/olcum_#{set}.md, olcumler/jev_kararlari_#{set}.json"
    end

    def olc_ms
      t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC, :millisecond)
      sonuc = yield
      [sonuc, Process.clock_gettime(Process::CLOCK_MONOTONIC, :millisecond) - t0]
    end

    def yardim
      @cikti.puts <<~YARDIM
        Kullanım: ruby uygulama.rb [komut] [--gun N] [--kosu N] [--ayar]
          demo   (varsayılan) Bir günün hastalarını Jev'e sorar, kararları ms ile canlı basar, 3 politikayı simüle eder
          olc    Öncesi/sonrası ölçüm, test günleri 6-10 (--ayar: kuralların ayarlandığı 1-5. günler); olcumler/ klasörüne yazar
          oyna   #{TurOyunu::TUR_SAYISI} turlu fazla kayıt oyunu: ek hastaları sen ve Jev yerleştirir, simülasyon puanlar
          tahmin Sekreter tahmin oyunu: 5 hasta için "gelir mi?" tahmini, sen vs Jev
          yardim Bu mesaj
        Gerekli: OPENROUTER_API_KEY ortam değişkeni (koda yazılmaz).
      YARDIM
    end
  end
end
