# frozen_string_literal: true

require_relative "test_helper"

class ScoringTest < Minitest::Test
  include TestSupport

  LABELS = { onbellekleme: "Önbellekleme", paralellestirme: "Paralelleştirme", hicbiri: "Hiçbiri" }.freeze

  def model_decision(**overrides)
    decision(:onbellekleme, { onbellekleme: 0.80, paralellestirme: 0.15, hicbiri: 0.05 }, **overrides)
  end

  def score(choice, dec = model_decision)
    Yenilik::Scoring.score(step: "Adım 3", user_choice: choice, decision: dec, labels: LABELS)
  end

  def test_agreement_gives_probability_points_and_no_penalty
    result = score(:onbellekleme)

    assert_equal :agree, result.status
    assert_equal 8, result.points
    assert_equal 0, result.penalty
    assert_equal 8, result.net
  end

  def test_disagreement_gives_small_points_and_penalty
    result = score(:paralellestirme)

    assert_equal :disagree, result.status
    assert_equal 2, result.points
    assert_equal Yenilik::Scoring::PENALTY, result.penalty
    assert_equal 0, result.net
  end

  def test_none_choice_by_model_is_fail_closed
    dec = decision(:hicbiri, { onbellekleme: 0.2, paralellestirme: 0.1, hicbiri: 0.7 })
    result = score(:onbellekleme, dec)

    assert_equal :unreliable, result.status
    assert_equal 0, result.net
    refute result.scored?
  end

  def test_low_confidence_is_fail_closed
    result = score(:onbellekleme, model_decision(confidence: 0.2))

    assert_equal :unreliable, result.status
    assert_equal 0, result.points
  end

  def test_missing_decision_is_error_not_a_score
    result = score(:onbellekleme, nil)

    assert_equal :error, result.status
    assert_equal 0, result.net
  end

  def test_totals_level_and_badges
    results = [score(:onbellekleme), score(:onbellekleme)]

    assert_equal 16, Yenilik::Scoring.total(results)
    assert_equal 20, Yenilik::Scoring.maximum(results)
    assert_equal "Usta Mucit (Altshuller)", Yenilik::Scoring.level(results)
    assert_includes Yenilik::Scoring.badges(results), "Refleks (hepsi modelle uyumlu)"
  end

  def test_critical_thinker_badge_requires_informed_disagreement
    close_call = decision(:onbellekleme, { onbellekleme: 0.55, paralellestirme: 0.35, hicbiri: 0.10 })
    informed = [score(:paralellestirme, close_call)]
    uninformed = [score(:paralellestirme)] # modelin olasılığı sadece %15

    assert(Yenilik::Scoring.badges(informed).any? { |b| b.start_with?("Kritik Düşünür") })
    refute(Yenilik::Scoring.badges(uninformed).any? { |b| b.start_with?("Kritik Düşünür") })
  end

  def test_level_never_crashes_when_penalties_make_total_negative
    results = [score(:hicbiri)] # model %5 vermişti: +1 puan, -2 ceza

    assert_operator Yenilik::Scoring.total(results), :<, 0
    assert_equal "Acemi", Yenilik::Scoring.level(results)
  end

  def test_ratio_is_zero_when_nothing_was_scored
    assert_in_delta 0.0, Yenilik::Scoring.ratio([score(:onbellekleme, nil)])
  end
end
