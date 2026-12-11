# frozen_string_literal: true

require_relative "test_helper"

class TriyajTest < Minitest::Test
  include TestYardimcisi

  def etiket(k) = Randevu::Triyaj.etiketle(k, esik: 0.5, min_guven: 0.4)

  def test_risk_gelmez_arti_yarim_belki_hicbiri_haric_normalize
    k = karar(:gelmez, { gelir: 0.2, belki: 0.2, gelmez: 0.4, hicbiri: 0.2 })

    assert_in_delta (0.4 + 0.1) / 0.8, Randevu::Triyaj.risk(k)
  end

  def test_yuksek_riskli_ve_emin_hasta_tampon_olur
    assert_equal :tampon, etiket(gelmez_karari)
    assert_equal :normal, etiket(gelir_karari)
  end

  def test_hicbiri_derse_program_cevap_uydurmaz
    assert_equal :belirsiz, etiket(hicbiri_karari)
    d = Randevu::Triyaj.degerlendir(hasta("X"), hicbiri_karari, KLINIK)
    assert_nil d.risk, "Hiçbiri durumunda risk uydurulmaz"
    refute_predicate d, :tampon?
  end

  def test_dusuk_guvende_fazla_kayit_yapilmaz
    assert_equal :belirsiz, etiket(karar(:gelmez, { gelmez: 0.5, belki: 0.3, gelir: 0.2 }, guven: 0.3))
  end

  def test_karar_yoksa_hata_etiketi
    assert_equal :hata, etiket(nil)
  end

  def test_calistir_sirayi_korur_ve_hatayi_yutup_fail_closed_isaretler
    h1 = hasta("A", yas: 20)
    h2 = hasta("B", yas: 70)
    h3 = hasta("C", yas: 33)
    model = TestYardimcisi::SahteModel.new({ h1.durum => gelmez_karari, h2.durum => gelir_karari })
    goruldu = []

    sonuc = Randevu::Triyaj.calistir([h1, h2, h3], istemci: model, soru: SORU, klinik: KLINIK, paralel: 3) { goruldu << it }

    assert_equal %w[A B C], sonuc.map { it.hasta.id }
    assert_equal %i[tampon normal hata], sonuc.map(&:etiket)
    assert_equal 3, goruldu.size
    assert_includes sonuc.last.hata, "hazır yanıt yok"
  end

  def test_jev_gercek_gelme_olasiligini_gormez
    h = hasta("A")
    model = TestYardimcisi::SahteModel.new(varsayilan: gelir_karari)
    Randevu::Triyaj.tek(h, istemci: model, soru: SORU, klinik: KLINIK)
    cagri = model.cagrilar.pop

    refute cagri.fetch(:durum).keys.any? { it.to_s.include?("olasilik") || it.to_s.include?("geldi") }
    assert_equal %i[gelir belki gelmez hicbiri], cagri.fetch(:secenekler)
  end
end
