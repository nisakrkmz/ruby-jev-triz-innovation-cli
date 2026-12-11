# frozen_string_literal: true

module Randevu
  # "Randevu sekreteri" oyunu: her hasta için sen ve Jev aynı anda "gelir mi?" diye tahmin edersiniz,
  # sonra simülasyon o günün gerçeğini açıklar. Puan, ceza ve karar süresi (ms) karnede.
  class Oyun
    class GirdiBitti < StandardError; end

    Tur = Data.define(:hasta, :sen, :sen_ms, :degerlendirme, :geldi) do
      def jev_secim = degerlendirme.karar&.secim
    end

    def initialize(istemci:, gun:, soru:, klinik:, girdi: $stdin, cikti: $stdout, hasta_sayisi: 5, tohum: 2026)
      @istemci = istemci
      @hastalar = gun.randevulu.first(hasta_sayisi)
      @soru = soru
      @klinik = klinik
      @girdi = girdi
      @cikti = cikti
      @gercekler = Dunya.ornekle(@hastalar, tohum: tohum, klinik: klinik)
      @turlar = []
    end

    def oyna
      @cikti.puts "\nRANDEVU SEKRETERİ OYUNU — #{@soru.fetch(:soru)}"
      @cikti.puts "Her hasta için tahminini seç. Jev aynı anda (arka planda) karar veriyor; cevabını sonra göreceksin."
      @hastalar.each_with_index { |hasta, sira| tur(hasta, sira) }
    rescue GirdiBitti
      @cikti.puts "\nGiriş sona erdi."
    ensure
      karne_bas
    end

    def turlar = @turlar.dup

    private

    def tur(hasta, sira)
      @cikti.puts "\nHasta #{sira + 1}/#{@hastalar.size} (#{hasta.id}, randevu #{@klinik.saat(sira * @klinik.slot_dk)}): #{hasta.ozet}"
      is_parcacigi = Thread.new { Triyaj.tek(hasta, istemci: @istemci, soru: @soru, klinik: @klinik) }
      is_parcacigi.report_on_exception = false
      sen, sen_ms = olc { secim_iste }
      degerlendirme = is_parcacigi.value
      geldi = @gercekler.fetch(hasta.id).geldi
      @turlar << Tur.new(hasta: hasta, sen: sen, sen_ms: sen_ms, degerlendirme: degerlendirme, geldi: geldi)
      tur_sonucu_bas(@turlar.last)
    end

    def secim_iste
      secenekler = @soru.fetch(:secenekler)
      secenekler.each.with_index(1) { |secenek, no| @cikti.puts "  #{no}) #{secenek.etiket}" }
      loop do
        @cikti.print "Tahminin (1-#{secenekler.size}): "
        satir = @girdi.gets or raise GirdiBitti
        no = Integer(satir.strip, 10, exception: false)
        return secenekler.fetch(no - 1).id if no&.between?(1, secenekler.size)

        @cikti.puts "1-#{secenekler.size} arası bir sayı gir."
      end
    end

    def tur_sonucu_bas(tur)
      d = tur.degerlendirme
      jev = case d.etiket
            in :hata then "Jev'e ulaşılamadı (#{d.hata}) → tahmin yok"
            in _ if d.karar.hicbiri? then "Jev: Hiçbiri (#{d.karar.sure_ms} ms) → bu hasta için cevap uydurmuyor"
            else "Jev: #{dagilim(d.karar)} (#{d.karar.sure_ms} ms)"
            end
      @cikti.puts "   #{jev}"
      @cikti.puts "   Gerçek: hasta #{tur.geldi ? 'GELDİ' : 'GELMEDİ'} | sen #{etiket(tur.sen)} (#{tur.sen_ms} ms) " \
                  "#{isaretli(Karne.tahmin_puani(tur.sen, tur.geldi))} · Jev #{isaretli(Karne.tahmin_puani(tur.jev_secim, tur.geldi))}"
    end

    def karne_bas
      return if @turlar.empty?

      sen = @turlar.sum { Karne.tahmin_puani(it.sen, it.geldi) }
      jev = @turlar.sum { Karne.tahmin_puani(it.jev_secim, it.geldi) }
      ceza = @turlar.count { Karne.tahmin_puani(it.sen, it.geldi).negative? } * 2
      jev_ms = @turlar.filter_map { it.degerlendirme.karar&.sure_ms }
      sen_ms = @turlar.map(&:sen_ms)

      @cikti.puts <<~KARNE

        ================ SEKRETER KARNESİ ================
        Sen : #{format('%+d', sen)} puan (ceza: -#{ceza}) · ort. karar süren #{ortalama(sen_ms)} ms
        Jev : #{format('%+d', jev)} puan · ort. karar süresi #{jev_ms.empty? ? '—' : "#{ortalama(jev_ms)} ms"}
        Rozet: #{rozet(sen, jev)}
        ==================================================
      KARNE
    end

    def rozet(sen, jev)
      return "Jev'i Geçen Sekreter" if sen > jev
      return "Jev'in İkizi" if sen == jev

      "Çırak Sekreter (Jev #{jev - sen} puan önde)"
    end

    def dagilim(karar) = karar.sirali.first(3).map { |id, olasilik| "%#{(olasilik * 100).round} #{etiket(id)}" }.join(" | ")

    def etiket(id) = @soru.fetch(:secenekler).detect { it.id == id }&.etiket || "—"

    def isaretli(puan) = format("%+d", puan)

    def ortalama(sayilar) = sayilar.empty? ? 0 : (sayilar.sum.fdiv(sayilar.size)).round

    def olc
      t0 = Process.clock_gettime(Process::CLOCK_MONOTONIC, :millisecond)
      sonuc = yield
      [sonuc, Process.clock_gettime(Process::CLOCK_MONOTONIC, :millisecond) - t0]
    end
  end
end
