# frozen_string_literal: true

module Yenilik
  # Karne çıktısı: saf biçimlendirme, G/Ç yok (kolay test edilir).
  module Report
    # Ders notundaki referans aralık (ölçülmedi): üretken LLM 5-11 sn.
    LLM_REFERENCE_MS = (5_000..11_000)
    ANSI = { green: 32, red: 31, yellow: 33, cyan: 36, bold: 1 }.freeze
    STATUS_STYLE = { agree: :green, disagree: :red, unreliable: :yellow, error: :yellow }.freeze
    RULE = ("=" * 64).freeze

    def self.paint(text, style, color) = color ? "\e[#{ANSI.fetch(style)}m#{text}\e[0m" : text

    def self.percent(probability) = format("%%%d", (probability * 100).round)

    def self.label(result, id) = result.labels.fetch(id, id.to_s)

    def self.step_line(result)
      case result.status
      when :error
        "#{result.step}: UYARI (fail-closed) - Karar modeline ulaşılamadı → adım puanlanmadı."
      when :unreliable
        "#{result.step}: UYARI (fail-closed) - #{unreliable_reason(result)} → adım puanlanmadı."
      else
        scored_line(result)
      end
    end

    def self.unreliable_reason(result)
      decision = result.decision
      if decision.choice == Catalog::NONE_ID
        "Model 'Hiçbiri' dedi, seçenekler durumu karşılamıyor olabilir"
      else
        "Model emin değil (güven #{percent(decision.confidence)})"
      end
    end

    def self.scored_line(result)
      ranked = result.decision.ranked
      top_id, top_probability = ranked.first
      runner_up = ranked[1]
      second = runner_up ? " (2. güçlü: #{percent(runner_up[1])} #{label(result, runner_up[0])})" : ""
      outcome = result.penalty.zero? ? "+#{result.points} puan" : "+#{result.points} puan, #{result.penalty} ceza puanı"

      "#{result.step}: Model #{percent(top_probability)} #{label(result, top_id)} dedi#{second}. " \
        "Sen #{label(result, result.user_choice)} dedin → #{outcome}."
    end

    def self.latency_summary(results)
      times = results.filter_map { |r| r.decision&.latency_ms }
      return "Model gecikmesi: ölçüm yok (yanıt alınamadı)." if times.empty?

      average = times.sum / times.size
      fast, slow = LLM_REFERENCE_MS.minmax.map { |reference| (reference.to_f / [average, 1].max).round }
      "Model gecikmesi: ort. #{average} ms (min #{times.min}, maks #{times.max}) | " \
        "üretken LLM referansı (ders notu, ölçülmedi): #{LLM_REFERENCE_MS.begin}-#{LLM_REFERENCE_MS.end} ms " \
        "→ yaklaşık #{fast}-#{slow} kat daha hızlı karar."
    end

    def self.karne(rounds:, color: false)
      all = rounds.flatten
      lines = [paint(RULE, :cyan, color), paint("KARNE - YENİLİK ALGORİTMASI", :bold, color), paint(RULE, :cyan, color)]

      rounds.each_with_index do |results, index|
        lines << paint("Tur #{index + 1}", :bold, color) if rounds.size > 1
        results.each { |r| lines << paint(step_line(r), STATUS_STYLE.fetch(r.status), color) }
      end

      lines << paint("-" * 64, :cyan, color)
      lines.concat(summary_lines(all))
      lines << latency_summary(all)
      lines.join("\n")
    end

    def self.summary_lines(results)
      badges = Scoring.badges(results)
      [
        "Toplam puan : #{Scoring.total(results)} / #{Scoring.maximum(results)} " \
        "(ceza: -#{results.sum(&:penalty)})",
        "Seviye      : #{Scoring.level(results)}",
        "Rozetler    : #{badges.empty? ? '-' : badges.join(', ')}"
      ]
    end
  end
end
