# frozen_string_literal: true

require_relative "test_helper"

class CliOyunTest < Minitest::Test
  include TestYardimcisi

  def sahte_model = TestYardimcisi::SahteModel.new(varsayilan: gelmez_karari)

  def calistir(argv, model: sahte_model, girdi: "")
    cikti = StringIO.new
    Randevu::CLI.new(argv, cikti: cikti, girdi: StringIO.new(girdi), istemci: model).calistir
    cikti.string
  end

  def test_demo_karar_surelerini_ms_ile_basar_ve_uc_politikayi_karsilastirir
    out = calistir(["demo", "--gun", "2"])

    assert_includes out, "VAKA: Hastane randevusunda fazla kayıt"
    assert_includes out, "[  120 ms]"
    assert_includes out, "Karar süresi: ort. 120 ms"
    assert_includes out, "Kör fazla kayıt (önce)"
    assert_includes out, "Jev + TRIZ tampon (sonra)"
    assert_includes out, "KARNE"
  end

  def test_demo_hicbiri_durumunu_acikca_soyler
    out = calistir(["demo"], model: TestYardimcisi::SahteModel.new(varsayilan: hicbiri_karari))

    assert_includes out, "Hiçbiri: cevap uydurulmadı, fazla kayıt YOK"
    assert_includes out, "belirsiz 20"
  end

  def test_api_hatasinda_program_cokmez_fazla_kayit_yapmaz
    out = calistir(["demo"], model: TestYardimcisi::SahteModel.new(hata: "Decision API HTTP 503 döndü"))

    assert_includes out, "hata 20"
    assert_includes out, "fazla kayıt YOK"
  end

  def test_tahmin_oyunu_gecersiz_girdiyi_tekrar_sorar_ve_karne_basar
    out = calistir(["tahmin"], girdi: "08\nabc\n3\n3\n1\n2\n4\n")

    assert_equal 2, out.scan("1-4 arası bir sayı gir.").size
    assert_includes out, "SEKRETER KARNESİ"
    assert_match(/Jev : [+-]\d+ puan · ort. karar süresi 120 ms/, out)
  end

  def test_tahmin_oyunu_girdi_biterse_kismi_karne_basar
    out = calistir(["tahmin"], girdi: "3\n")

    assert_includes out, "Giriş sona erdi"
    assert_includes out, "SEKRETER KARNESİ"
  end

  def test_tur_oyunu_uc_tur_oynar_gecersiz_slotlari_reddeder_ve_karne_basar
    # 1. tur: 4 slot (bütçe 3) ve 25 (aralık dışı) reddedilir; 2. tur: 0 = ek hasta yok; 3. tur: tekrar eden numara reddedilir.
    out = calistir(["oyna"], girdi: "1,2,3,4\n25\n3, 8 15\n0\n5,5\n5\n")

    assert_equal 3, out.scan(/TUR \d\/3/).size
    assert_equal 3, out.scan("Geçersiz:").size
    assert_includes out, "Senin slotların: 3, 8, 15"
    assert_includes out, "Senin slotların: yok"
    assert_includes out, "FAZLA KAYIT KARNESİ"
    assert_match(/Toplam puan: Sen \d+ · Jev \d+ · Kör fazla kayıt \d+/, out)
  end

  def test_tur_oyununda_jev_hicbiri_derse_hic_ek_hasta_yazmaz
    out = calistir(["oyna"], model: TestYardimcisi::SahteModel.new(varsayilan: hicbiri_karari), girdi: "0\n0\n0\n")

    assert_equal 3, out.scan("Jev'in slotları: yok").size
    assert_includes out, "20 hasta Hiçbiri/emin değil → dokunulmadı"
  end

  def test_tur_oyunu_girdi_biterse_oynanan_turlarla_karne_basar
    out = calistir(["oyna"], girdi: "3\n")

    assert_includes out, "Giriş sona erdi"
    assert_includes out, "Tur: 1 ·"
  end

  def olc_calistir(argv)
    Dir.mktmpdir do |klasor|
      cikti = StringIO.new
      Randevu::CLI.new(argv, cikti: cikti, istemci: sahte_model, olcum_klasoru: klasor).calistir
      [cikti.string, Dir.children(klasor).sort]
    end
  end

  def test_olc_varsayilan_olarak_test_gunlerini_olcer
    out, dosyalar = olc_calistir(["olc", "--kosu", "1"])

    assert_includes out, "Ölçüm (test günleri 6): 1 koşu"
    assert_equal %w[jev_kararlari_test.json olcum_test.md], dosyalar
  end

  def test_olc_ayar_bayragi_ayar_gunlerini_olcer
    out, dosyalar = olc_calistir(["olc", "--ayar", "--kosu", "2"])

    assert_includes out, "Ölçüm (ayar günleri 1, 2): 2 koşu"
    assert_equal %w[jev_kararlari_ayar.json olcum_ayar.md], dosyalar
  end

  def test_bilinmeyen_komut_yardim_gosterir
    assert_includes calistir(["uc"]), "Kullanım: ruby uygulama.rb"
  end

  def test_veri_dosyalarinda_hicbiri_secenegi_ve_bes_gun_var
    assert_equal %i[gelir belki gelmez hicbiri], SORU.fetch(:secenekler).map(&:id)
    assert_operator Randevu::Veri.gunler.size, :>=, 5
  end
end
