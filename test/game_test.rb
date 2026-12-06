# frozen_string_literal: true

require_relative "test_helper"

class GameTest < Minitest::Test
  include TestSupport

  PROBLEM  = { yavas_uygulama: 0.90, review_darbogazi: 0.04, yavas_test: 0.03, riskli_yayin: 0.02, bagimlilik_artisi: 0.01, hicbiri: 0.0 }.freeze
  CONTRA   = { tazelik_kaybi: 0.70, bellek_maliyeti: 0.20, karmasiklik: 0.10, hicbiri: 0.0 }.freeze
  SOLUTION = { onbellekleme: 0.80, paralellestirme: 0.15, sunucu_ekle: 0.05, hicbiri: 0.0 }.freeze

  def scripted_client
    FakeClient.new(
      decision(:yavas_uygulama, PROBLEM),
      decision(:tazelik_kaybi, CONTRA),
      decision(:onbellekleme, SOLUTION)
    )
  end

  def play(input_text, client)
    output = StringIO.new
    Yenilik::Game.new(client: client, input: StringIO.new(input_text), output: output).run
    output.string
  end

  def test_full_round_prints_karne_with_penalty_for_disagreement
    # niyet, problem=1, çelişki=1, çözüm=2 (Paralelleştirme), tekrar yok
    out = play("Uygulamam çok yavaş\n1\n1\n2\nh\n", scripted_client)

    assert_includes out, "KARNE"
    assert_includes out, "Model %80 Önbellekleme (cache) + TTL dedi (2. güçlü: %15 Paralelleştirme)"
    assert_includes out, "Sen Paralelleştirme dedin"
    assert_includes out, "2 ceza puanı"
    assert_includes out, "Model gecikmesi"
  end

  def test_model_receives_user_intent_and_never_user_choice_in_state
    client = scripted_client
    play("Uygulamam çok yavaş\n1\n1\n1\nh\n", client)

    assert_equal 3, client.calls.size
    assert_equal({ kullanici_niyeti: "Uygulamam çok yavaş" }, client.calls.first[:state])
    assert_equal :hicbiri, client.calls.first[:option_ids].last
  end

  def test_invalid_input_is_reprompted
    out = play("Yavaş\n9\nabc\n1\n1\n1\nh\n", scripted_client)

    assert_equal 2, out.scan("Geçersiz seçim.").size
  end

  def test_user_picking_none_for_problem_ends_the_round_early
    client = FakeClient.new(decision(:yavas_uygulama, PROBLEM))
    out = play("Garip bir problem\n6\nh\n", client)

    assert_includes out, "tur sonlandırıldı"
    assert_equal 1, client.calls.size
  end

  def test_model_none_answer_triggers_fail_closed_warning_and_no_score
    client = FakeClient.new(
      decision(:hicbiri, PROBLEM.merge(hicbiri: 0.9, yavas_uygulama: 0.05)),
      decision(:tazelik_kaybi, CONTRA),
      decision(:onbellekleme, SOLUTION)
    )
    out = play("Yavaş\n1\n1\n1\nh\n", client)

    assert_includes out, "UYARI (fail-closed) - Model 'Hiçbiri' dedi"
    assert_includes out, "Toplam puan : 15 / 20"
  end

  def test_api_failure_is_survivable_and_marked
    client = FakeClient.new(nil) # nil -> shift boş döner -> DecisionError
    out = play("Yavaş\n1\n1\n1\nh\n", client)

    assert_includes out, "ulaşılamadı"
  end

  def test_second_round_supported_and_karne_lists_rounds
    client = FakeClient.new(
      decision(:yavas_uygulama, PROBLEM), decision(:tazelik_kaybi, CONTRA), decision(:onbellekleme, SOLUTION),
      decision(:yavas_uygulama, PROBLEM), decision(:tazelik_kaybi, CONTRA), decision(:onbellekleme, SOLUTION)
    )
    out = play("Yavaş\n1\n1\n1\ne\nTekrar yavaş\n1\n1\n1\nh\n", client)

    assert_includes out, "Tur 1"
    assert_includes out, "Tur 2"
  end

  def test_closed_input_still_prints_partial_karne
    out = play("Yavaş\n1\n1\n", scripted_client)

    assert_includes out, "Giriş sona erdi"
    assert_includes out, "KARNE"
  end
end
