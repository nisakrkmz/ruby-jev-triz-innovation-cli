# frozen_string_literal: true

require_relative "test_helper"

class DecisionClientTest < Minitest::Test
  OPTIONS = Yenilik::Catalog.with_none(Yenilik::Catalog.problems.first.contradictions.first.solutions)

  def api_response(choice: "onbellekleme", confidence: 0.72, probabilities: nil)
    probabilities ||= { "onbellekleme" => 0.81, "paralellestirme" => 0.15, "sunucu_ekle" => 0.04, "hicbiri" => 0 }
    JSON.generate(
      model: "typesafe/jev-1.13-20260917",
      answers: { karar: { type: "choice", choice: choice, confidence: confidence, probabilities: probabilities } },
      usage: { input_tokens: 400, output_tokens: 20 }
    )
  end

  # Ağa çıkmayan sahte transport; gelen isteği kaydeder.
  def stub_client(status: 200, body: api_response)
    seen = {}
    transport = lambda do |uri, json_body, headers|
      seen.update(uri: uri, body: JSON.parse(json_body, symbolize_names: true), headers: headers)
      [status, body]
    end
    [Yenilik::DecisionClient.new(api_key: "test-key", transport: transport), seen]
  end

  def choose(client) = client.choose(state: { niyet: "yavas" }, instructions: "Hangisi?", options: OPTIONS)

  def test_parses_choice_probabilities_and_confidence_with_symbol_keys
    client, = stub_client
    decision = choose(client)

    assert_equal :onbellekleme, decision.choice
    assert_in_delta 0.81, decision.probabilities.fetch(:onbellekleme)
    assert_in_delta 0.0, decision.probabilities.fetch(:hicbiri)
    assert_in_delta 0.72, decision.confidence
    assert_kind_of Integer, decision.latency_ms
  end

  def test_request_matches_decisions_api_schema
    client, seen = stub_client
    choose(client)

    question = seen.dig(:body, :questions, :karar)
    assert_equal "choice", question[:type]
    assert_equal "Hangisi?", question[:instructions]
    assert_equal %i[onbellekleme paralellestirme sunucu_ekle hicbiri], question[:criteria].keys
    assert_equal "typesafe/jev-1.13", seen.dig(:body, :model)
    assert_equal "Bearer test-key", seen.dig(:headers, "Authorization")
  end

  def test_http_error_raises_decision_error_without_leaking_key
    client, = stub_client(status: 401, body: "{}")
    error = assert_raises(Yenilik::DecisionError) { choose(client) }

    assert_includes error.message, "401"
    refute_includes error.message, "test-key"
  end

  def test_malformed_json_raises_decision_error
    client, = stub_client(body: "bu json degil")

    assert_raises(Yenilik::DecisionError) { choose(client) }
  end

  def test_missing_answer_raises_decision_error
    client, = stub_client(body: JSON.generate(answers: {}))

    assert_raises(Yenilik::DecisionError) { choose(client) }
  end

  def test_choice_outside_option_list_raises_decision_error
    client, = stub_client(body: api_response(choice: "baska_bir_sey"))

    assert_raises(Yenilik::DecisionError) { choose(client) }
  end

  def test_network_failure_becomes_decision_error
    transport = ->(_uri, _body, _headers) { raise SocketError, "getaddrinfo" }
    client = Yenilik::DecisionClient.new(api_key: "k", transport: transport)

    assert_raises(Yenilik::DecisionError) { choose(client) }
  end

  def test_from_env_requires_api_key_and_never_hardcodes_it
    original = ENV.delete("OPENROUTER_API_KEY")
    assert_raises(KeyError) { Yenilik::DecisionClient.from_env }

    ENV["OPENROUTER_API_KEY"] = "sk-test"
    assert_instance_of Yenilik::DecisionClient, Yenilik::DecisionClient.from_env
  ensure
    original ? ENV["OPENROUTER_API_KEY"] = original : ENV.delete("OPENROUTER_API_KEY")
  end
end
