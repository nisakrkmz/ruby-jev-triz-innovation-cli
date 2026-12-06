# frozen_string_literal: true

require "json"
require "net/http"
require "openssl"
require "uri"

module Yenilik
  class DecisionError < StandardError; end

  # Bir karar modelinin tek bir "choice" sorusuna verdiği tipli yanıt.
  Decision = Data.define(:choice, :probabilities, :confidence, :latency_ms) do
    # [[id, olasılık], ...] en yüksekten en düşüğe
    def ranked = probabilities.sort_by { |_id, probability| -probability }

    def reliable?(min_confidence)
      choice != Catalog::NONE_ID && confidence >= min_confidence
    end
  end

  # OpenRouter Decisions API (alpha) üzerinden TypeSafe Jev'e (veya aynı şemayı
  # konuşan başka bir decision modeline) tek soruluk "choice" isteği atar.
  #
  # Şema kaynağı: https://openrouter.ai/docs/guides/community/jev-tutorial.md
  # API anahtarı ASLA koda yazılmaz; ENV.fetch ile okunur (bkz. .from_env).
  class DecisionClient
    DEFAULT_URL   = "https://openrouter.ai/api/alpha/decisions"
    DEFAULT_MODEL = "typesafe/jev-1.13"
    QUESTION_ID   = :karar

    def self.from_env
      new(
        api_key: ENV.fetch("OPENROUTER_API_KEY"),
        url: ENV.fetch("DECISION_API_URL", DEFAULT_URL),
        model: ENV.fetch("DECISION_MODEL", DEFAULT_MODEL)
      )
    end

    # transport: test için enjekte edilebilir; (uri, json_body, headers) -> [status, raw_body]
    def initialize(api_key:, url: DEFAULT_URL, model: DEFAULT_MODEL, transport: nil)
      @api_key = api_key
      @uri = URI.parse(url)
      @model = model
      @transport = transport || method(:net_http_transport)
    end

    # options: id/hint cevap veren nesneler (Choice, Problem, Contradiction, Solution)
    def choose(state:, instructions:, options:)
      body = build_body(state: state, instructions: instructions, options: options)
      started = monotonic_ms
      status, raw = @transport.call(@uri, JSON.generate(body), headers)
      latency_ms = monotonic_ms - started

      raise DecisionError, "Decision API HTTP #{status} döndü" unless (200..299).cover?(status)

      parse(raw, options, latency_ms)
    rescue SocketError, Timeout::Error, SystemCallError, OpenSSL::SSL::SSLError => e
      raise DecisionError, "Decision API'ye ulaşılamadı (#{e.class})"
    end

    private

    def build_body(state:, instructions:, options:)
      {
        model: @model,
        state: state,
        questions: {
          QUESTION_ID => {
            type: "choice",
            instructions: instructions,
            # API'de criteria anahtarları String; kodda Symbol kullanıyoruz.
            criteria: options.to_h { |option| [option.id.to_s, option.hint] }
          }
        }
      }
    end

    def headers
      {
        "Authorization" => "Bearer #{@api_key}",
        "Content-Type" => "application/json"
      }
    end

    def parse(raw, options, latency_ms)
      data = JSON.parse(raw, symbolize_names: true)
      answer = data.dig(:answers, QUESTION_ID)
      raise DecisionError, "Yanıtta answers.#{QUESTION_ID} yok" if answer.nil?

      # symbolize_names: olasılık anahtarları da Symbol olur; choice değeri ise String gelir.
      choice = answer.fetch(:choice).to_sym
      known_ids = options.map(&:id)
      raise DecisionError, "Model listede olmayan bir seçenek döndürdü" unless known_ids.include?(choice)

      reported = answer.fetch(:probabilities)
      probabilities = known_ids.to_h { |id| [id, Float(reported.fetch(id, 0.0))] }

      Decision.new(
        choice: choice,
        probabilities: probabilities,
        confidence: Float(answer.fetch(:confidence)),
        latency_ms: latency_ms
      )
    rescue JSON::ParserError, KeyError, TypeError, ArgumentError => e
      raise DecisionError, "Yanıt çözümlenemedi (#{e.class})"
    end

    def net_http_transport(uri, body, request_headers)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = 5
      http.read_timeout = 15

      request = Net::HTTP::Post.new(uri, request_headers)
      request.body = body
      response = http.request(request)
      [response.code.to_i, response.body.to_s]
    end

    def monotonic_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) * 1000).round
  end
end
