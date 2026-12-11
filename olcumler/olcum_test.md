# Ölçüm: test günleri (6, 7, 8, 9, 10)

Model: `typesafe/jev-1.13` · 5 koşu · her koşu 30 tekrar · Jev günlük bütçe 3 · komut: `ruby uygulama.rb olc`

| Ölçüm (5 koşu ort. ± ss) | Fazla kayıt yok | Kör fazla kayıt (önce) | Jev + TRIZ tampon (sonra) |
| --- | --- | --- | --- |
| ↑ Poliklinik doluluğu (%) | 76.5 ± 7.2 | 89.0 ± 5.3 | 85.6 ± 4.8 |
| ↓ Ortalama hasta bekleme (dk) | 2.7 ± 0.9 | 11.3 ± 3.9 | 6.7 ± 1.6 |
| P90 hasta bekleme (dk) | 7.2 ± 1.6 | 23.8 ± 5.9 | 15.4 ± 2.8 |
| Doktor fazla mesaisi (dk) | 3.4 ± 1.8 | 21.8 ± 9.0 | 12.4 ± 2.9 |
| Muayene edilen hasta (kişi/gün) | 15.4 ± 1.5 | 19.2 ± 1.6 | 17.8 ± 1.0 |
| Fazla kayıt (ek hasta/gün) | 0.0 ± 0.0 | 4.0 ± 0.0 | 2.6 ± 0.9 |
| Karar süresi (ms / hasta) | — | — | 369 (min 289, maks 568) |

| Koşu (gün) | Kör: doluluk % / bekleme dk | Jev: doluluk % / bekleme dk | Jev etiketleri (tampon/normal/Hiçbiri-belirsiz/hata) |
| --- | --- | --- | --- |
| 6 | 89.1 / 7.7 | 83.5 / 4.2 | 5 / 13 / 2 / 0 |
| 7 | 81.1 / 7.7 | 78.5 / 6.4 | 6 / 11 / 3 / 0 |
| 8 | 89.6 / 13.2 | 86.9 / 7.9 | 4 / 13 / 3 / 0 |
| 9 | 89.2 / 11.0 | 88.4 / 8.3 | 3 / 15 / 2 / 0 |
| 10 | 96.1 / 16.8 | 90.7 / 6.7 | 1 / 16 / 3 / 0 |
