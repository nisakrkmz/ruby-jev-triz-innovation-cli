# frozen_string_literal: true

require_relative "test_helper"

class KararIstemcisiTest < Minitest::Test
  include TestYardimcisi

  def api_yaniti(secim: "gelmez", guven: 0.72, olasiliklar: nil)
    olasiliklar ||= { "gelir" => 0.1, "belki" => 0.18, "gelmez" => 0.7, "hicbiri" => 0.02 }
    JSON.generate(
      model: "typesafe/jev-1.13-20260917",
      answers: { karar: { type: "choice", choice: secim, confidence: guven, probabilities: olasiliklar } },
      usage: { input_tokens: 400, output_tokens: 20 }
    )
  end

  # Ağa çıkmayan sahte taşıyıcı; gelen isteği kaydeder.
  def sahte_istemci(kod: 200, govde: api_yaniti)
    gorulen = {}
    tasiyici = lambda do |uri, json, basliklar|
      gorulen.update(uri: uri, govde: JSON.parse(json, symbolize_names: true), basliklar: basliklar)
      [kod, govde]
    end
    [Randevu::KararIstemcisi.new(anahtar: "test-anahtari", tasiyici: tasiyici), gorulen]
  end

  def sor(istemci) = istemci.sec(durum: hasta("X").durum, talimat: SORU.fetch(:talimat), secenekler: SORU.fetch(:secenekler))

  def test_secim_olasilik_ve_guven_symbol_anahtarla_ayristirilir
    istemci, = sahte_istemci
    k = sor(istemci)

    assert_equal :gelmez, k.secim
    assert_in_delta 0.7, k.olasiliklar.fetch(:gelmez)
    assert_in_delta 0.02, k.olasiliklar.fetch(:hicbiri)
    assert_in_delta 0.72, k.guven
    assert_kind_of Integer, k.sure_ms
    assert_equal :gelmez, k.sirali.first.first
  end

  def test_hicbiri_yaniti_hicbiri_karari_olur
    istemci, = sahte_istemci(govde: api_yaniti(secim: "hicbiri", olasiliklar: { "hicbiri" => 0.9, "gelir" => 0.1 }))
    k = sor(istemci)

    assert_predicate k, :hicbiri?
    assert_in_delta 0.0, k.olasiliklar.fetch(:gelmez), 0.001, "eksik olasılık 0 sayılır, nil olmaz"
  end

  def test_istek_decisions_api_semasina_uyar_ve_hasta_durumunu_tasir
    istemci, gorulen = sahte_istemci
    sor(istemci)

    soru = gorulen.dig(:govde, :questions, :karar)
    assert_equal "choice", soru[:type]
    assert_equal %i[gelir belki gelmez hicbiri], soru[:criteria].keys
    assert_equal 40, gorulen.dig(:govde, :state, :yas)
    assert_equal "typesafe/jev-1.13", gorulen.dig(:govde, :model)
    assert_equal "Bearer test-anahtari", gorulen.dig(:basliklar, "Authorization")
  end

  def test_http_hatasi_anahtari_sizdirmadan_karar_hatasi_verir
    istemci, = sahte_istemci(kod: 401, govde: "{}")
    hata = assert_raises(Randevu::KararHatasi) { sor(istemci) }

    assert_includes hata.message, "401"
    refute_includes hata.message, "test-anahtari"
  end

  def test_bozuk_json_ve_eksik_alan_gurultulu_hata_verir
    [sahte_istemci(govde: "json değil"), sahte_istemci(govde: JSON.generate(answers: {}))].each do |istemci, _|
      assert_raises(Randevu::KararHatasi) { sor(istemci) }
    end
  end

  def test_listede_olmayan_secim_reddedilir
    istemci, = sahte_istemci(govde: api_yaniti(secim: "belki_de"))

    assert_raises(Randevu::KararHatasi) { sor(istemci) }
  end

  def test_ag_hatasi_yeniden_denenir_sonra_anlasilir_mesaj_verir
    deneme = 0
    tasiyici = lambda do |*|
      deneme += 1
      raise SocketError, "getaddrinfo"
    end
    istemci = Randevu::KararIstemcisi.new(anahtar: "k", tasiyici: tasiyici)

    hata = assert_raises(Randevu::AgHatasi) { sor(istemci) }
    assert_equal Randevu::KararIstemcisi::DENEME_HAKKI, deneme
    assert_includes hata.message, "ulaşılamadı"
    assert_instance_of SocketError, hata.cause
  end

  def test_gecici_ag_hatasindan_sonra_basarili_yanit_kullanilir
    deneme = 0
    tasiyici = lambda do |*|
      deneme += 1
      raise Errno::ECONNRESET if deneme == 1

      [200, api_yaniti]
    end
    k = sor(Randevu::KararIstemcisi.new(anahtar: "k", tasiyici: tasiyici))

    assert_equal :gelmez, k.secim
    assert_equal 2, deneme
  end
end
