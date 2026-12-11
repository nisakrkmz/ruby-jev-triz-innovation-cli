# frozen_string_literal: true

require "json"
require "net/http"
require "openssl"
require "uri"

module Randevu
  class KararHatasi < StandardError; end
  class AgHatasi < KararHatasi; end

  # Karar modelinin tek bir "choice" sorusuna verdiği tipli yanıt.
  Karar = Data.define(:secim, :olasiliklar, :guven, :sure_ms) do
    # [[id, olasılık], ...] en yüksekten en düşüğe
    def sirali = olasiliklar.sort_by { |_id, olasilik| -olasilik }

    def hicbiri? = secim == Veri::HICBIRI
  end

  # OpenRouter Decisions API (alpha) üzerinden TypeSafe Jev'e tek soruluk "choice" isteği atar.
  # Şema kaynağı: https://openrouter.ai/docs/guides/community/jev-tutorial.md
  # API anahtarı ASLA koda yazılmaz; ENV.fetch ile okunur (bkz. .ortamdan).
  class KararIstemcisi
    VARSAYILAN_URL   = "https://openrouter.ai/api/alpha/decisions"
    VARSAYILAN_MODEL = "typesafe/jev-1.13"
    SORU_ID          = :karar
    DENEME_HAKKI     = 3
    AG_HATALARI      = [SocketError, Timeout::Error, SystemCallError, OpenSSL::SSL::SSLError, EOFError].freeze

    def self.ortamdan
      anahtar = ENV.fetch("OPENROUTER_API_KEY") do
        abort <<~MESAJ
          OPENROUTER_API_KEY tanımlı değil.
            PowerShell : $env:OPENROUTER_API_KEY="sk-or-..."
            bash       : export OPENROUTER_API_KEY=sk-or-...
          Anahtarı koda, README'ye veya git geçmişine yazmayın.
        MESAJ
      end
      new(
        anahtar: anahtar,
        url: ENV.fetch("DECISION_API_URL", VARSAYILAN_URL),
        model: ENV.fetch("DECISION_MODEL", VARSAYILAN_MODEL)
      )
    end

    attr_reader :model

    # tasiyici: test için enjekte edilir; (uri, json_govde, basliklar) -> [durum_kodu, ham_govde]
    def initialize(anahtar:, url: VARSAYILAN_URL, model: VARSAYILAN_MODEL, tasiyici: nil)
      @anahtar = anahtar
      @uri = URI.parse(url)
      @model = model
      @tasiyici = tasiyici || method(:net_http_tasiyici)
    end

    # secenekler: id / ipucu cevabı veren nesneler (Secenek)
    def sec(durum:, talimat:, secenekler:)
      govde = JSON.generate(istek_govdesi(durum, talimat, secenekler))
      deneme = 0
      begin
        deneme += 1
        baslangic = simdi_ms
        kod, ham = @tasiyici.call(@uri, govde, basliklar)
        sure_ms = simdi_ms - baslangic
      rescue *AG_HATALARI => e
        retry if deneme < DENEME_HAKKI
        raise AgHatasi, "Karar modeline ulaşılamadı (#{e.class}). Bağlantınızı kontrol edin."
      end

      raise KararHatasi, "Decision API HTTP #{kod} döndü" unless (200..299).cover?(kod)

      ayristir(ham, secenekler, sure_ms)
    end

    private

    def istek_govdesi(durum, talimat, secenekler)
      {
        model: @model,
        state: durum,
        questions: {
          SORU_ID => {
            type: "choice",
            instructions: talimat,
            # API'de criteria anahtarları String; kodda Symbol kullanıyoruz.
            criteria: secenekler.to_h { [it.id.to_s, it.ipucu] }
          }
        }
      }
    end

    def basliklar
      { "Authorization" => "Bearer #{@anahtar}", "Content-Type" => "application/json" }
    end

    # Yanıtın şeklini pattern matching ile doğrular (cookbook Tarif 5). Beklenmeyen şekil gürültülü hata verir.
    def ayristir(ham, secenekler, sure_ms)
      veri = JSON.parse(ham, symbolize_names: true)
      case veri
      in { answers: { karar: { choice: String => secim, probabilities: Hash => olasiliklar, confidence: Numeric => guven } } }
        bilinen = secenekler.map(&:id)
        secim = secim.to_sym
        raise KararHatasi, "Model listede olmayan bir seçenek döndürdü" unless bilinen.include?(secim)

        Karar.new(
          secim: secim,
          olasiliklar: bilinen.to_h { [it, Float(olasiliklar.fetch(it, 0.0))] },
          guven: Float(guven),
          sure_ms: sure_ms
        )
      else
        raise KararHatasi, "Yanıtta answers.#{SORU_ID} beklenen şekilde değil"
      end
    rescue JSON::ParserError, TypeError, ArgumentError => e
      raise KararHatasi, "Yanıt çözümlenemedi (#{e.class})"
    end

    def net_http_tasiyici(uri, govde, istek_basliklari)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 5
      http.read_timeout = 20

      istek = Net::HTTP::Post.new(uri, istek_basliklari)
      istek.body = govde
      yanit = http.request(istek)
      [yanit.code.to_i, yanit.body.to_s]
    end

    def simdi_ms = Process.clock_gettime(Process::CLOCK_MONOTONIC, :millisecond)
  end
end
