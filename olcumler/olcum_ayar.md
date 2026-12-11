# Ölçüm: ayar günleri (1, 2, 3, 4, 5)

Model: `typesafe/jev-1.13` · 5 koşu · her koşu 30 tekrar · Jev günlük bütçe 3 · komut: `ruby uygulama.rb olc --ayar`

| Ölçüm (5 koşu ort. ± ss) | Fazla kayıt yok | Kör fazla kayıt (önce) | Jev + TRIZ tampon (sonra) |
| --- | --- | --- | --- |
| ↑ Poliklinik doluluğu (%) | 75.2 ± 7.6 | 88.4 ± 6.1 | 86.8 ± 5.6 |
| ↓ Ortalama hasta bekleme (dk) | 2.7 ± 0.5 | 11.6 ± 2.8 | 7.8 ± 3.5 |
| P90 hasta bekleme (dk) | 7.4 ± 0.9 | 23.8 ± 3.7 | 17.4 ± 6.9 |
| Doktor fazla mesaisi (dk) | 3.2 ± 1.5 | 22.0 ± 7.8 | 11.5 ± 7.9 |
| Muayene edilen hasta (kişi/gün) | 15.2 ± 1.5 | 19.0 ± 1.5 | 18.0 ± 1.5 |
| Fazla kayıt (ek hasta/gün) | 0.0 ± 0.0 | 4.0 ± 0.0 | 3.0 ± 0.0 |
| Karar süresi (ms / hasta) | — | — | 435 (min 314, maks 925) |

| Koşu (gün) | Kör: doluluk % / bekleme dk | Jev: doluluk % / bekleme dk | Jev etiketleri (tampon/normal/Hiçbiri-belirsiz/hata) |
| --- | --- | --- | --- |
| 1 | 93.5 / 15.2 | 91.8 / 10.3 | 4 / 15 / 1 / 0 |
| 2 | 80.5 / 9.8 | 82.2 / 4.5 | 6 / 13 / 1 / 0 |
| 3 | 93.0 / 12.5 | 91.4 / 10.3 | 4 / 12 / 4 / 0 |
| 4 | 83.0 / 8.0 | 79.6 / 3.5 | 8 / 9 / 3 / 0 |
| 5 | 91.9 / 12.4 | 89.1 / 10.3 | 3 / 13 / 4 / 0 |
