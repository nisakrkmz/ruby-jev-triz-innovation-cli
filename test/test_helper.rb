# frozen_string_literal: true

require "minitest/autorun"
require "stringio"
require_relative "../lib/yenilik"

module TestSupport
  # Ağsız testler için hazır Decision üretir.
  def decision(choice, probabilities, confidence: 0.8, latency_ms: 120)
    Yenilik::Decision.new(choice: choice, probabilities: probabilities, confidence: confidence, latency_ms: latency_ms)
  end

  # Sırayla önceden hazırlanmış Decision döndüren sahte istemci.
  class FakeClient
    attr_reader :calls

    def initialize(*decisions)
      @decisions = decisions
      @calls = []
    end

    def choose(state:, instructions:, options:)
      @calls << { state: state, instructions: instructions, option_ids: options.map(&:id) }
      @decisions.shift || raise(Yenilik::DecisionError, "FakeClient: hazır yanıt kalmadı")
    end
  end
end
