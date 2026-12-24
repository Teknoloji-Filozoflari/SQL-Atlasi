-- Deneme satırları: kontrol, tutan bir cevabı bir de bunlar tablolardayken çalıştırır, sonra hepsini geri alır.
-- Amaç rastlantıyla tutan cevabı yakalamak: tam sınırda duran sayılar, gece yarısına denk gelen tarihler,
-- hiç kaydı olmayan şube ve müşteri, sıfır prim, aynı adda iki kişi, geçen yılın aynı ayı gibi.
-- En büyük, en yeni gibi uçlarda eşitlik yoktur; eşitliğin sorulduğu alıştırma kendi satırını "ek:" ile yazar.
INSERT INTO sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id) VALUES
  (91, 'Meram', 'Konya', 'İç Anadolu', DATE '2021-06-07', 3),
  (92, 'Bornova', 'İzmir', 'Ege', DATE '2022-01-01', 2);

INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, prim, ise_giris, ayrilis) VALUES
  (901, 'Ceren', 'Er', 'Kurye', 92, 107, 50000, NULL, DATE '2022-01-01', NULL),
  (902, 'Murat', 'Bal', 'Gişe Görevlisi', 92, 107, 45000, 0, DATE '2026-01-01', NULL),
  (903, 'Nur', 'Çam', 'Kurye', 92, 107, 52000, 5000, DATE '2019-12-31', DATE '2025-12-31'),
  (904, 'Deniz', 'Kır', 'Kurye', 4, 105, 48000, 0, DATE '2025-12-31', NULL);

INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, eposta, kayit_tarihi) VALUES
  (901, 'Burak Keskin', 'BIREYSEL', 'Konya', '0533 000 09 01', NULL, DATE '2026-01-01'),
  (902, '%50 İndirim Market', 'KURUMSAL', 'Konya', NULL, 'yuzde50@market.example', DATE '2025-12-31'),
  (903, 'leylek optik', 'KURUMSAL', 'Rize', '0464 000 09 03', NULL, DATE '2021-01-01');

INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, kurye_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, teslim_tarihi, ucret) VALUES
  (9001, 'LK2690001', 901, 'Umay Çelik', 4, 92, 901, 'STANDART', 10, 10, 'TESLIM', TIMESTAMP '2025-12-31 23:50:00', DATE '2026-01-03', TIMESTAMP '2026-01-03 00:00:00', 140),
  (9002, 'LK2690002', 901, 'Taner Koç', 92, 4, 904, 'HIZLI', 5, 5, 'TESLIM', TIMESTAMP '2026-02-01 00:00:00', DATE '2026-02-02', TIMESTAMP '2026-02-02 09:00:00', 200),
  (9003, 'LK2690003', 902, 'Ege Taş', 92, 6, 901, 'STANDART', 30, 30, 'IADE', TIMESTAMP '2026-01-31 23:59:00', DATE '2026-02-03', NULL, 210),
  (9004, 'LK2690004', 4, 'Gani Soy', 7, 92, NULL, 'HIZLI', 6, 6, 'KABUL', TIMESTAMP '2026-03-01 00:00:00', DATE '2026-03-26', NULL, 300),
  (9005, 'LK2690005', 6, 'Ege Taş', 92, 92, 904, 'AYNI_GUN', 15, 15, 'TESLIM', TIMESTAMP '2025-03-15 10:00:00', DATE '2025-03-15', TIMESTAMP '2025-03-16 08:00:00', 320),
  (9006, 'LK2690006', 902, 'umay çelik', 4, 9, NULL, 'STANDART', 0.5, 0, 'YOLDA', TIMESTAMP '2026-03-25 23:30:00', DATE '2026-03-28', NULL, 95);

INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES
  (9001, 9001, 4, 'KABUL', TIMESTAMP '2025-12-31 23:50:00'),
  (9002, 9001, 92, 'TESLIM', TIMESTAMP '2026-01-03 00:00:00'),
  (9003, 9002, 92, 'KABUL', TIMESTAMP '2026-02-01 00:00:00'),
  (9004, 9002, 4, 'VARIS', TIMESTAMP '2026-02-01 08:00:00'),
  (9005, 9002, 4, 'DAGITIM', TIMESTAMP '2026-02-02 08:00:00'),
  (9006, 9002, 4, 'TESLIM', TIMESTAMP '2026-02-02 09:00:00'),
  (9007, 9003, 92, 'KABUL', TIMESTAMP '2026-01-31 23:59:00'),
  (9008, 9006, 4, 'KABUL', TIMESTAMP '2026-03-25 23:30:00'),
  (9009, 9006, 2, 'AKTARMA', TIMESTAMP '2026-03-26 00:00:00');

INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES
  (9001, 9001, 'HAVALE', 140, TIMESTAMP '2026-01-01 00:00:00'),
  (9002, 9002, 'KART', 100, TIMESTAMP '2026-02-01 00:00:00'),
  (9003, 9002, 'HAVALE', 100, TIMESTAMP '2026-02-28 23:59:00'),
  (9004, 9005, 'NAKIT', 100, TIMESTAMP '2025-03-15 10:00:00');

INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis, kapanis, puan) VALUES
  (9001, 9001, 'Gecikme', DATE '2026-01-03', DATE '2026-01-03', 3),
  (9002, 9001, 'Hasar', DATE '2026-01-04', NULL, NULL),
  (9003, 9003, 'Hasar', DATE '2026-02-03', DATE '2026-02-10', 1);
