# frozen_string_literal: true

module Yenilik
  # Kullanıcının seçimini karar modelinin kalibreli olasılıklarıyla karşılaştırır.
  #
  # Kurallar:
  #   * puan  = modelin senin seçimine verdiği olasılık x 10 (yuvarlanır; en çok 10)
  #   * ceza  = modelin en olası seçeneğinden farklı seçtiysen PENALTY (2)
  #   * fail-closed: model "Hiçbiri" dediyse, güveni düşükse veya hiç yanıt vermediyse
  #     adım PUANLANMAZ (:unreliable / :error). Belirsiz bir kararla ödül/ceza dağıtılmaz.
  module Scoring
    PENALTY        = 2
    MAX_POINTS     = 10
    MIN_CONFIDENCE = 0.40
    CRITICAL_MIN_PROBABILITY = 0.20

    LEVELS = [
      [0.8, "Usta Mucit (Altshuller)"],
      [0.5, "Mühendis"],
      [0.25, "Çırak"],
      [0.0, "Acemi"]
    ].freeze

    # status: :agree, :disagree, :unreliable, :error
    Result = Data.define(:step, :user_choice, :decision, :points, :penalty, :status, :labels) do
      def scored? = %i[agree disagree].include?(status)

      def net = points - penalty
    end

    def self.score(step:, user_choice:, decision:, labels:, min_confidence: MIN_CONFIDENCE)
      return build(step, user_choice, decision, labels, 0, 0, :error) if decision.nil?
      return build(step, user_choice, decision, labels, 0, 0, :unreliable) unless decision.reliable?(min_confidence)

      points = (decision.probabilities.fetch(user_choice, 0.0) * MAX_POINTS).round
      agrees = user_choice == decision.choice
      build(step, user_choice, decision, labels, points, agrees ? 0 : PENALTY, agrees ? :agree : :disagree)
    end

    def self.total(results) = results.sum(&:net)

    def self.maximum(results) = results.count(&:scored?) * MAX_POINTS

    def self.ratio(results)
      max = maximum(results)
      max.zero? ? 0.0 : total(results).to_f / max
    end

    def self.level(results)
      value = [ratio(results), 0.0].max # ceza toplamı negatife düşürebilir
      LEVELS.find { |minimum, _name| value >= minimum }.last
    end

    def self.badges(results)
      scored = results.select(&:scored?)
      badges = []
      badges << "Refleks (hepsi modelle uyumlu)" if scored.any? && scored.all? { |r| r.status == :agree }
      badges << "Kritik Düşünür (bilinçli farklı seçim)" if scored.any? { |r| critical_disagreement?(r) }
      badges << "Temkinli Sistem (fail-closed uyarısı yakalandı)" if results.any? { |r| !r.scored? }
      badges
    end

    def self.critical_disagreement?(result)
      result.status == :disagree &&
        result.decision.probabilities.fetch(result.user_choice, 0.0) >= CRITICAL_MIN_PROBABILITY
    end

    def self.build(step, user_choice, decision, labels, points, penalty, status)
      Result.new(step: step, user_choice: user_choice, decision: decision,
                 points: points, penalty: penalty, status: status, labels: labels)
    end
    private_class_method :build
  end
end
