#!/usr/bin/env ruby
# frozen_string_literal: true

require_relative "lib/yenilik"

begin
  client = Yenilik::DecisionClient.from_env
rescue KeyError
  warn "OPENROUTER_API_KEY ortam değişkeni tanımlı değil. Örn: export OPENROUTER_API_KEY=sk-or-..."
  exit 1
end

color = $stdout.tty? && !ENV.key?("NO_COLOR")
Yenilik::Game.new(client: client, color: color).run
