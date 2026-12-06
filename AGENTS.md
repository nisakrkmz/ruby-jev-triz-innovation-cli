# AGENTS.md - Yenilik Algoritması

Ruby 3.4 CLI: Hız (System 1 karar modeli = TypeSafe Jev / Decision API) + Altshuller TRIZ.
Akış: Niyet -> Problem -> Çelişki -> TRIZ çözümü -> Karne. Her seçimde kullanıcı ve karar modeli paralel seçer.

## Çalıştırma
```
export OPENROUTER_API_KEY=sk-or-...        # asla koda/git'e yazma
ruby yenilik.rb
```
İsteğe bağlı: `DECISION_API_URL`, `DECISION_MODEL` (varsayılan `typesafe/jev-1.13`), `NO_COLOR=1`.

## Test (ağsız, API anahtarı gerekmez)
```
ruby -Ilib -Itest -e 'Dir["test/**/*_test.rb"].sort.each { |f| require File.expand_path(f) }'
```
Tüm testler yeşil olmadan commit/teslim yok.

## Yapı
- `yenilik.rb` giriş noktası (ince). Mantık `lib/yenilik/` altında:
  `catalog.rb` (problem/çelişki/çözüm verisi), `decision_client.rb` (Net::HTTP+JSON),
  `scoring.rb` (puan/ceza/fail-closed), `report.rb` (karne), `game.rb` (akış, G/Ç enjekte edilir).
- Testler `test/` altında, Minitest; ağ yerine sahte transport / FakeClient kullanılır.
- `CLAUDE.md`, `AGENTS.md` dosyasına sembolik bağdır (`ln -s AGENTS.md CLAUDE.md`).

## Kurallar
- Sadece standart kütüphane (net/http, uri, json, minitest). Gem ekleme.
- API anahtarı sadece `ENV.fetch`. Hata mesajlarına, log'a, teste anahtarı yazma. `.env` git'e girmez.
- Sessiz `nil` tuzaklarına karşı `dig` / `fetch` / `&.` kullan; eksik veri sessizce geçmesin, `DecisionError` olsun.
- Symbol vs String: kod içinde id'ler Symbol. API'ye giderken `to_s`; yanıtta `JSON.parse(symbolize_names: true)`
  olasılık anahtarlarını Symbol yapar ama `choice` değeri String gelir, `.to_sym` gerekir.
- Enumerable ve bloklar (`sort_by`, `max_by`, `select`, `filter_map`, `to_h`) tercih edilir.
- Monkey patch ve `method_missing` YASAK.
- Fail-closed: model "Hiçbiri" derse, güven `Scoring::MIN_CONFIDENCE` altındaysa veya API hata verirse adım puanlanmaz, uyarı basılır.
- Puanlama: puan = modelin kullanıcı seçimine verdiği olasılık x 10 (yuvarlanır); modelin en olası seçeneğinden farklıysa -2 ceza.
