#!/usr/bin/env ruby
# frozen_string_literal: true

# Vaka #3 — Hastane randevusunda fazla kayıt (Jev + TRIZ)
#   ruby uygulama.rb          canlı demo (karar süreleri ms ile ekranda)
#   ruby uygulama.rb olc      5 koşuluk öncesi/sonrası ölçüm
#   ruby uygulama.rb oyna     sekreter oyunu (sen vs Jev)

$stdout.sync = true
require_relative "lib/randevu"

Randevu::CLI.new(ARGV).calistir
