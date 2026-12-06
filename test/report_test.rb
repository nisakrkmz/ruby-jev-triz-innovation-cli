# frozen_string_literal: true

require_relative "test_helper"

class ReportTest < Minitest::Test
  include TestSupport

  LABELS = { onbellekleme: "Önbellekleme", paralellestirme: "Paralelleştirme", hicbiri: "Hiçbiri" }.freeze

  def result_for(choice, dec)
    Yenilik::Scoring.score(step: "Adım 3 (Çözüm)", user_choice: choice, decision: dec, labels: LABELS)
  end

  def model_decision
    decision(:onbellekleme, { onbellekleme: 0.80, paralellestirme: 0.15, hicbiri: 0.05 })
  end

  def test_disagreement_line_matches_assignment_example
    line = Yenilik::Report.step_line(result_for(:paralellestirme, model_decision))

    assert_includes line, "Model %80 Önbellekleme dedi (2. güçlü: %15 Paralelleştirme)"
    assert_includes line, "Sen Paralelleştirme dedin"
    assert_includes line, "2 ceza puanı"
  end

  def test_agreement_line_has_no_penalty
    line = Yenilik::Report.step_line(result_for(:onbellekleme, model_decision))

    assert_includes line, "+8 puan"
    refute_includes line, "ceza"
  end

  def test_fail_closed_warning_lines
    none = decision(:hicbiri, { onbellekleme: 0.1, paralellestirme: 0.1, hicbiri: 0.8 })

    assert_includes Yenilik::Report.step_line(result_for(:onbellekleme, none)), "'Hiçbiri' dedi"
    assert_includes Yenilik::Report.step_line(result_for(:onbellekleme, nil)), "ulaşılamadı"
  end

  def test_latency_summary_compares_with_llm_reference
    text = Yenilik::Report.latency_summary([result_for(:onbellekleme, model_decision)])

    assert_includes text, "ort. 120 ms"
    assert_includes text, "42-92 kat"
  end

  def test_karne_contains_total_level_and_each_round
    rounds = [[result_for(:onbellekleme, model_decision)], [result_for(:paralellestirme, model_decision)]]
    karne = Yenilik::Report.karne(rounds: rounds)

    assert_includes karne, "Tur 1"
    assert_includes karne, "Tur 2"
    assert_includes karne, "Toplam puan : 8 / 20"
  end
end
