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

  def test_table_is_aligned_and_shows_user_model_and_net_points
    results = [result_for(:onbellekleme, model_decision), result_for(:paralellestirme, model_decision)]
    lines = Yenilik::Report.table(results).lines.map(&:chomp)

    assert_equal 1, lines.map(&:length).uniq.size, "tüm satırlar aynı genişlikte olmalı"
    assert_includes lines[1], "Model (en olası)"
    assert_includes lines[3], "Önbellekleme %80"
    assert_includes lines[3], "+8"
    assert_includes lines[4], "Paralelleştirme"
    assert_includes lines[4], "0 |"
  end

  def test_table_marks_unscored_steps_and_shortens_long_labels
    long = { uzun: "Çok uzun bir seçenek adı ki tabloyu taşırır ve kısaltılmalıdır", hicbiri: "Hiçbiri" }
    none = decision(:hicbiri, { uzun: 0.1, hicbiri: 0.9 })
    result = Yenilik::Scoring.score(step: "Adım 2", user_choice: :uzun, decision: none, labels: long)
    table = Yenilik::Report.table([result])

    assert_includes table, "emin değil / Hiçbiri"
    assert_includes table, "…"
    assert_includes Yenilik::Report.table([result_for(:onbellekleme, nil)]), "yanıt yok"
  end

  def test_karne_includes_table_before_detail_lines
    karne = Yenilik::Report.karne(rounds: [[result_for(:onbellekleme, model_decision)]])

    assert_operator karne.index("| Adım"), :<, karne.index("Adım 3 (Çözüm): Model")
  end
end