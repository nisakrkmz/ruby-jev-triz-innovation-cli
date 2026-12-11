# frozen_string_literal: true

require_relative "test_helper"

class OlcumKarneTest < Minitest::Test
  include TestYardimcisi

  def metrik(doluluk:, bekleme:, mesai: 0.0)
    Randevu::Metrik.new(doluluk: doluluk, ort_bekleme: bekleme, p90_bekleme: bekleme * 2, fazla_mesai: mesai, gorulen: 15, ek_hasta: 3)
  end

  def kosular
    Randevu::Veri.gunler.first(2).map do |g|
      d = g.randevulu.map { Randevu::Triyaj.degerlendir(it, Randevu::Dunya.gelme_olasiligi(it) < 0.5 ? gelmez_karari : gelir_karari, KLINIK) }
      Randevu::Olcum.kosu(g, d, KLINIK)
    end
  end

  def test_ozet_tablosu_uc_politikayi_ve_karar_suresini_gosterir
    tablo = Randevu::Olcum.ozet_tablosu(kosular)

    assert_includes tablo, "Ölçüm (2 koşu ort. ± ss)"
    assert_includes tablo, "Kör fazla kayıt (önce)"
    assert_includes tablo, "Jev + TRIZ tampon (sonra)"
    assert_includes tablo, "Karar süresi (ms / hasta) | — | — | 120 (min 120, maks 120)"
    assert_equal 9, tablo.lines.size # başlık + ayraç + 6 ölçüm + karar süresi
  end

  def test_kosu_tablosu_her_kosu_icin_satir_ve_etiket_sayilari_verir
    tablo = Randevu::Olcum.kosu_tablosu(kosular)

    assert_equal 4, tablo.lines.size
    assert_match(%r{\| 1 \| [\d.]+ / [\d.]+ \|}, tablo)
  end

  def test_sapma_ornek_standart_sapmasidir
    assert_in_delta 1.0, Randevu::Olcum.sapma([1.0, 2.0, 3.0])
    assert_in_delta 0.0, Randevu::Olcum.sapma([5.0])
  end

  def test_karne_puani_ve_harf_notu
    iyi = metrik(doluluk: 0.9, bekleme: 4)
    kotu = metrik(doluluk: 0.7, bekleme: 12, mesai: 20)

    assert_equal 82, Randevu::Karne.puan(iyi)
    assert_equal "A", Randevu::Karne.harf(82)
    assert_equal "F", Randevu::Karne.harf(Randevu::Karne.puan(kotu))
    assert_includes Randevu::Karne.rozetler(iyi), "Dolu Salon (doluluk ≥ %85)"
  end

  def test_celiski_asildi_doluluk_korunup_bekleme_dusunce
    once = metrik(doluluk: 0.87, bekleme: 10)

    assert Randevu::Karne.celiski_asildi?(once, metrik(doluluk: 0.85, bekleme: 6))
    refute Randevu::Karne.celiski_asildi?(once, metrik(doluluk: 0.80, bekleme: 3))
    refute Randevu::Karne.celiski_asildi?(once, metrik(doluluk: 0.90, bekleme: 11))
  end

  def test_tahmin_puani_dogru_yanlis_belki_hicbiri
    assert_equal 3, Randevu::Karne.tahmin_puani(:gelmez, false)
    assert_equal(-2, Randevu::Karne.tahmin_puani(:gelir, false))
    assert_equal 1, Randevu::Karne.tahmin_puani(:belki, true)
    assert_equal 0, Randevu::Karne.tahmin_puani(:hicbiri, true)
    assert_equal 0, Randevu::Karne.tahmin_puani(nil, false)
  end
end
