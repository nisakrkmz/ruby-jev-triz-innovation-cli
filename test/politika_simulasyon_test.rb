# frozen_string_literal: true

require_relative "test_helper"

class PolitikaSimulasyonTest < Minitest::Test
  include TestYardimcisi

  def degerlendirmeler(gun, tampon_slotlari:, hicbiri_slotlari: [])
    gun.randevulu.each_with_index.map do |h, slot|
      k = if tampon_slotlari.include?(slot) then gelmez_karari
          elsif hicbiri_slotlari.include?(slot) then hicbiri_karari
          else gelir_karari
          end
      Randevu::Triyaj.degerlendir(h, k, KLINIK)
    end
  end

  def test_kor_fazla_kayit_kapasitenin_yuzde_yirmisini_esit_araliklarla_ekler
    plan = Randevu::Politika.kor_fazla_kayit(gun, KLINIK)
    ekler = plan.select(&:ek)

    assert_equal 4, ekler.size
    assert_equal [4, 9, 14, 19], ekler.map(&:slot)
  end

  def test_jev_tampon_yalnizca_riskli_slotlara_ek_hasta_yazar
    g = gun
    plan = Randevu::Politika.jev_tampon(g, degerlendirmeler(g, tampon_slotlari: [2, 11]), KLINIK)

    assert_equal [2, 11], plan.select(&:ek).map(&:slot)
    assert_equal 22, plan.size
  end

  def test_hicbiri_denen_slota_asla_ek_hasta_yazilmaz
    g = gun
    plan = Randevu::Politika.jev_tampon(g, degerlendirmeler(g, tampon_slotlari: [], hicbiri_slotlari: [0, 1, 2]), KLINIK)

    assert_empty plan.select(&:ek)
  end

  def test_ek_hasta_sayisi_bekleme_listesini_asmaz
    g = gun(bekleme: 2)
    plan = Randevu::Politika.jev_tampon(g, degerlendirmeler(g, tampon_slotlari: (0..9).to_a), KLINIK)

    assert_equal 2, plan.count(&:ek)
  end

  def test_butce_asilirsa_en_riskli_slotlar_secilir
    g = gun
    gelmez_olasiligi = { 1 => 0.55, 4 => 0.95, 7 => 0.6, 12 => 0.9, 18 => 0.85 }
    degerlendirmeler = g.randevulu.each_with_index.map do |h, slot|
      p = gelmez_olasiligi.fetch(slot, 0.05)
      k = karar(p >= 0.5 ? :gelmez : :gelir, { gelir: 1 - p, belki: 0.0, gelmez: p, hicbiri: 0.0 })
      Randevu::Triyaj.degerlendir(h, k, KLINIK)
    end
    plan = Randevu::Politika.jev_tampon(g, degerlendirmeler, KLINIK)

    assert_equal 3, KLINIK.jev_gunluk_butce
    assert_equal [4, 12, 18], plan.select(&:ek).map(&:slot)
  end

  def test_ayar_ve_test_gunleri_ayrik_ve_veride_var
    assert_empty KLINIK.ayar_gunleri & KLINIK.test_gunleri
    numaralar = Randevu::Veri.gunler.map(&:no)
    assert_empty (KLINIK.ayar_gunleri + KLINIK.test_gunleri) - numaralar
  end

  # Elle kurulmuş gün: 3 slot, 15 dk muayene, zamanında geliş.
  def gercekler(gelenler, muayene: 15.0)
    gelenler.to_h { |id, geldi| [id, Randevu::Gercek.new(geldi: geldi, varis_sapma_dk: 0.0, muayene_dk: muayene)] }
  end

  def test_gelmeyen_hasta_doktoru_bos_birakir
    atamalar = %w[A B C].each_with_index.map { |id, slot| Randevu::Atama.new(hasta: hasta(id), slot: slot, ek: false) }
    m = Randevu::Simulasyon.gun(atamalar, gercekler({ "A" => true, "B" => false, "C" => true }), KLINIK)

    assert_in_delta 30.0 / KLINIK.seans_dk, m.doluluk
    assert_in_delta 0.0, m.ort_bekleme
    assert_equal 2, m.gorulen
  end

  def test_iki_kisilik_slotta_ikisi_de_gelirse_bekleme_olusur
    atamalar = [Randevu::Atama.new(hasta: hasta("A"), slot: 0, ek: false), Randevu::Atama.new(hasta: hasta("E"), slot: 0, ek: true)]
    m = Randevu::Simulasyon.gun(atamalar, gercekler({ "A" => true, "E" => true }), KLINIK)

    assert_in_delta 7.5, m.ort_bekleme, 0.001, "biri 0, diğeri 15 dk bekler"
    assert_in_delta 15.0, m.p90_bekleme
    assert_equal 1, m.ek_hasta
  end

  def test_seans_sonrasi_muayene_fazla_mesai_sayilir
    son = KLINIK.slot_sayisi - 1
    atamalar = [Randevu::Atama.new(hasta: hasta("A"), slot: son, ek: false), Randevu::Atama.new(hasta: hasta("B"), slot: son, ek: true)]
    m = Randevu::Simulasyon.gun(atamalar, gercekler({ "A" => true, "B" => true }), KLINIK)

    assert_in_delta 15.0, m.fazla_mesai
  end

  def test_dunya_ayni_tohumla_ayni_sonucu_verir_ve_politikadan_bagimsizdir
    hastalar = Randevu::Veri.gunler.first.randevulu
    a = Randevu::Dunya.ornekle(hastalar, tohum: 7, klinik: KLINIK)
    b = Randevu::Dunya.ornekle(hastalar.reverse, tohum: 7, klinik: KLINIK)

    assert_equal a, b
  end

  def test_gecmisi_gelmemelerle_dolu_hastanin_gelme_olasiligi_dusuktur
    duzenli = hasta("D", onceki_randevu: 10, onceki_gelmeme: 0, sms_onay: true, gun_once: 2)
    riskli = hasta("R", onceki_randevu: 10, onceki_gelmeme: 7, sms_onay: false, gun_once: 45)

    assert_operator Randevu::Dunya.gelme_olasiligi(duzenli), :>, 0.9
    assert_operator Randevu::Dunya.gelme_olasiligi(riskli), :<, 0.2
  end
end
