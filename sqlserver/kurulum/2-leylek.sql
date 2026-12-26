-- SQL Atlası: Leylek Kargo tabloları, verisi ve kontrol sistemi (SQL Server).
-- Bunu tek başına çalıştırma. Veriyi yüklemek ya da ilk haline döndürmek için:
--   Docker:      docker exec sql-atlasi-sqlserver bash /atlas/docker/yukle.sh
--   Docker'sız:  sqlcmd -S localhost -E -C -i sqlserver/kurulum/yukle.sql
-- Çözdüğün soruların kaydı silinmez. Yarıda hata çıkarsa hiçbir şey değişmez, her şey tek transaction içinde.
-- Bu dosya araclar/uret.py tarafından üretildi; değişikliği kaynak/, sqlserver/kaynak/ ve sqlserver/icerik/ klasörlerinde yap.

SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;
GO

-- Bu dosya baştan sona yeniden çalıştırılabilir: Leylek Kargo tablolarını
-- silip ilk hâline getirir. Çözdüğün soruların kaydı silinmez.
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

-- SQL Server, başka bir nesnenin sıkıca bağlandığı tabloyu silmez. Alıştırma yaparken kurduğun böyle görünümleri
-- (SCHEMABINDING) ve yabancı anahtarları önce kaldırır.
DECLARE @sil nvarchar(max) = N'';
SELECT @sil += CONCAT(N'DROP VIEW ', QUOTENAME(SCHEMA_NAME(v.schema_id)), N'.', QUOTENAME(v.name), N'; ')
FROM   sys.views v
WHERE  OBJECTPROPERTY(v.object_id, 'IsSchemaBound') = 1;
SELECT @sil += CONCAT(N'ALTER TABLE ', QUOTENAME(OBJECT_SCHEMA_NAME(f.parent_object_id)), N'.', QUOTENAME(OBJECT_NAME(f.parent_object_id)),
                      N' DROP CONSTRAINT ', QUOTENAME(f.name), N'; ')
FROM   sys.foreign_keys f
WHERE  OBJECT_NAME(f.referenced_object_id) IN (N'sube', N'calisan', N'musteri', N'gonderi');
EXEC (@sil);
GO

DROP TABLE IF EXISTS sikayet, odeme, hareket, gonderi, tarife, musteri, calisan, sube,
                     kontrol_yanlis, kontrol_sart, kontrol_ek, kontrol_soru;
GO

CREATE TABLE sube (
  sube_id      int           CONSTRAINT sube_pk PRIMARY KEY,
  ad           nvarchar(40)  NOT NULL,
  sehir        nvarchar(30)  NOT NULL,
  bolge        nvarchar(20)  NOT NULL,
  acilis       date          NOT NULL,
  ust_sube_id  int           CONSTRAINT sube_ust_fk REFERENCES sube
);

CREATE TABLE calisan (
  calisan_id   int           CONSTRAINT calisan_pk PRIMARY KEY,
  ad           nvarchar(30)  NOT NULL,
  soyad        nvarchar(30)  NOT NULL,
  gorev        nvarchar(30)  NOT NULL,
  sube_id      int           NOT NULL CONSTRAINT calisan_sube_fk REFERENCES sube,
  yonetici_id  int           CONSTRAINT calisan_yonetici_fk REFERENCES calisan,
  maas         decimal(9,2)  NOT NULL,
  prim         decimal(9,2),
  ise_giris    date          NOT NULL,
  ayrilis      date
);

CREATE TABLE musteri (
  musteri_id    int           CONSTRAINT musteri_pk PRIMARY KEY,
  ad            nvarchar(60)  NOT NULL,
  tip           nvarchar(10)  NOT NULL CONSTRAINT musteri_tip_ck CHECK (tip IN ('KURUMSAL', 'BIREYSEL')),
  sehir         nvarchar(30)  NOT NULL,
  telefon       nvarchar(20),
  eposta        nvarchar(80),
  kayit_tarihi  date          NOT NULL
);

CREATE TABLE tarife (
  hizmet    nvarchar(10)  NOT NULL,
  desi_alt  int           NOT NULL,
  desi_ust  int           NOT NULL,
  fiyat     decimal(8,2)  NOT NULL,
  CONSTRAINT tarife_pk PRIMARY KEY (hizmet, desi_alt)
);

CREATE TABLE gonderi (
  gonderi_id     int           CONSTRAINT gonderi_pk PRIMARY KEY,
  takip_no       nvarchar(12)  NOT NULL CONSTRAINT gonderi_takip_uk UNIQUE,
  gonderen_id    int           NOT NULL CONSTRAINT gonderi_musteri_fk REFERENCES musteri,
  alici_ad       nvarchar(60)  NOT NULL,
  cikis_sube_id  int           NOT NULL CONSTRAINT gonderi_cikis_fk REFERENCES sube,
  varis_sube_id  int           NOT NULL CONSTRAINT gonderi_varis_fk REFERENCES sube,
  kurye_id       int           CONSTRAINT gonderi_kurye_fk REFERENCES calisan,
  hizmet         nvarchar(10)  NOT NULL,
  agirlik        decimal(6,1)  NOT NULL,
  desi           int           NOT NULL,
  durum          nvarchar(10)  NOT NULL,
  kabul_tarihi   datetime2(0)  NOT NULL,
  soz_tarihi     date          NOT NULL,
  teslim_tarihi  datetime2(0),
  ucret          decimal(8,2)  NOT NULL
);

CREATE TABLE hareket (
  hareket_id  int           CONSTRAINT hareket_pk PRIMARY KEY,
  gonderi_id  int           NOT NULL CONSTRAINT hareket_gonderi_fk REFERENCES gonderi,
  sube_id     int           NOT NULL CONSTRAINT hareket_sube_fk REFERENCES sube,
  islem       nvarchar(10)  NOT NULL,
  zaman       datetime2(0)  NOT NULL
);

CREATE TABLE odeme (
  odeme_id      int           CONSTRAINT odeme_pk PRIMARY KEY,
  gonderi_id    int           NOT NULL CONSTRAINT odeme_gonderi_fk REFERENCES gonderi,
  yontem        nvarchar(10)  NOT NULL,
  tutar         decimal(8,2)  NOT NULL,
  odeme_tarihi  datetime2(0)  NOT NULL
);

CREATE TABLE sikayet (
  sikayet_id  int           CONSTRAINT sikayet_pk PRIMARY KEY,
  gonderi_id  int           NOT NULL CONSTRAINT sikayet_gonderi_fk REFERENCES gonderi,
  konu        nvarchar(30)  NOT NULL,
  acilis      date          NOT NULL,
  kapanis     date,
  puan        int
);

EXEC sp_addextendedproperty N'MS_Description', N'Şubeler ve aktarma merkezleri', N'SCHEMA', N'dbo', N'TABLE', N'sube';
EXEC sp_addextendedproperty N'MS_Description', N'Çalışanlar. yonetici_id aynı tablodaki başka bir çalışanı gösterir', N'SCHEMA', N'dbo', N'TABLE', N'calisan';
EXEC sp_addextendedproperty N'MS_Description', N'Gönderi veren müşteriler', N'SCHEMA', N'dbo', N'TABLE', N'musteri';
EXEC sp_addextendedproperty N'MS_Description', N'Hizmet ve desi aralığına göre liste fiyatı', N'SCHEMA', N'dbo', N'TABLE', N'tarife';
EXEC sp_addextendedproperty N'MS_Description', N'Kargolar', N'SCHEMA', N'dbo', N'TABLE', N'gonderi';
EXEC sp_addextendedproperty N'MS_Description', N'Bir kargonun geçtiği adımlar', N'SCHEMA', N'dbo', N'TABLE', N'hareket';
EXEC sp_addextendedproperty N'MS_Description', N'Kargolar için alınan ödemeler. Bir kargoya birden çok ödeme olabilir', N'SCHEMA', N'dbo', N'TABLE', N'odeme';
EXEC sp_addextendedproperty N'MS_Description', N'Kargolar için açılan şikâyetler', N'SCHEMA', N'dbo', N'TABLE', N'sikayet';
GO

INSERT INTO sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id) VALUES
  (1, 'Genel Merkez', 'İstanbul', 'Marmara', '2015-03-01', NULL),
  (2, 'İkitelli Aktarma', 'İstanbul', 'Marmara', '2015-06-01', 1),
  (3, 'Ostim Aktarma', 'Ankara', 'İç Anadolu', '2016-05-10', 1),
  (4, 'Kadıköy', 'İstanbul', 'Marmara', '2015-09-14', 2),
  (5, 'Nilüfer', 'Bursa', 'Marmara', '2018-02-05', 2),
  (6, 'Çankaya', 'Ankara', 'İç Anadolu', '2016-08-22', 3),
  (7, 'Karşıyaka', 'İzmir', 'Ege', '2017-04-03', 2),
  (8, 'Seyhan', 'Adana', 'Akdeniz', '2019-11-18', 3),
  (9, 'Ortahisar', 'Trabzon', 'Karadeniz', '2021-06-07', 3),
  (10, 'Tepebaşı', 'Eskişehir', 'İç Anadolu', '2026-03-23', 3);

INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, prim, ise_giris, ayrilis) VALUES
  (100, 'Nermin', 'Aksoy', 'Genel Müdür', 1, NULL, 185000, NULL, '2015-03-01', NULL),
  (101, 'Tarık', 'Bozdağ', 'Bölge Müdürü', 2, 100, 128000, NULL, '2015-06-15', NULL),
  (102, 'Selin', 'Karaca', 'Bölge Müdürü', 3, 100, 126000, NULL, '2016-05-10', NULL),
  (103, 'Levent', 'Uysal', 'Operasyon Uzmanı', 2, 101, 68000, NULL, '2017-01-09', NULL),
  (104, 'Derya', 'Şimşek', 'Operasyon Uzmanı', 3, 102, 66000, NULL, '2018-10-01', NULL),
  (105, 'Hakan', 'Yalın', 'Şube Müdürü', 4, 101, 92000, NULL, '2015-09-14', NULL),
  (106, 'Pınar', 'Toksöz', 'Şube Müdürü', 5, 101, 88000, NULL, '2018-02-05', NULL),
  (107, 'Emre', 'Güven', 'Şube Müdürü', 7, 101, 90000, NULL, '2017-04-03', NULL),
  (108, 'Aylin', 'Korkmaz', 'Şube Müdürü', 6, 102, 91000, NULL, '2016-08-22', NULL),
  (109, 'Cemil', 'Duru', 'Şube Müdürü', 8, 102, 86000, NULL, '2019-11-18', NULL),
  (110, 'İpek', 'Sarıhan', 'Şube Müdürü', 9, 102, 85000, NULL, '2021-06-07', NULL),
  (111, 'Murat', 'Tez', 'Kurye', 4, 105, 52000, 6500, '2019-03-11', NULL),
  (112, 'Oya', 'Demirtaş', 'Kurye', 4, 105, 54000, 7200, '2016-11-02', NULL),
  (113, 'Kaan', 'Işık', 'Kurye', 4, 105, 49000, NULL, '2026-03-16', NULL),
  (114, 'Zehra', 'Polat', 'Gişe Görevlisi', 4, 105, 46000, NULL, '2020-07-20', NULL),
  (115, 'Volkan', 'Er', 'Kurye', 5, 106, 51000, 5800, '2018-05-28', NULL),
  (116, 'Buse', 'Yıldırım', 'Gişe Görevlisi', 5, 106, 45000, NULL, '2022-09-05', NULL),
  (117, 'Rıza', 'Çetin', 'Kurye', 6, 108, 53000, 6100, '2017-02-13', NULL),
  (118, 'Elif', 'Sönmez', 'Kurye', 6, 108, 50000, 4300, '2021-01-18', NULL),
  (119, 'Gökhan', 'Ay', 'Gişe Görevlisi', 6, 108, 47000, NULL, '2019-08-26', NULL),
  (120, 'Deniz', 'Arı', 'Kurye', 7, 107, 52000, 5200, '2018-12-03', NULL),
  (121, 'Sibel', 'Ongun', 'Kurye', 7, 107, 48000, NULL, '2026-02-23', NULL),
  (122, 'Onur', 'Kılıç', 'Gişe Görevlisi', 7, 107, 44000, NULL, '2023-04-10', '2026-02-15'),
  (123, 'Yusuf', 'Bal', 'Kurye', 8, 109, 50000, 3900, '2020-02-17', NULL),
  (124, 'Melike', 'Taş', 'Gişe Görevlisi', 8, 109, 45000, NULL, '2021-10-11', NULL),
  (125, 'Tuncay', 'Sargın', 'Kurye', 9, 110, 49500, 3600, '2021-06-21', NULL);

INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, eposta, kayit_tarihi) VALUES
  (1, 'Defne Kitabevi', 'KURUMSAL', 'İstanbul', '0216 000 00 01', 'siparis@defnekitabevi.example', '2019-04-02'),
  (2, 'Mavi Fincan Seramik', 'KURUMSAL', 'İzmir', '+90 232 000 0002', 'bilgi@mavifincan.example', '2020-01-15'),
  (3, 'Toros Zeytin', 'KURUMSAL', 'Adana', '(0322) 000 00 03', NULL, '2020-06-30'),
  (4, 'Anka Elektronik', 'KURUMSAL', 'Ankara', '03120000004', 'depo@ankaelektronik.example', '2018-11-20'),
  (5, 'Yeşil Vadi Tekstil', 'KURUMSAL', 'Bursa', '0224-000-00-05', 'sevkiyat@yesilvadi.example', '2021-03-08'),
  (6, 'Karadeniz Fındık Evi', 'KURUMSAL', 'Trabzon', '0462 000 00 06', NULL, '2021-09-14'),
  (7, 'Minik Adımlar Oyuncak', 'KURUMSAL', 'İstanbul', '0212 000 00 07', 'info@minikadimlar.example', '2026-03-02'),
  (8, 'Ayşe Tunalı', 'BIREYSEL', 'İstanbul', '0532 000 00 08', 'ayse.tunali@posta.example', '2022-05-19'),
  (9, 'Burak Keskin', 'BIREYSEL', 'Ankara', '+90 533 000 0009', 'burakk@posta.example', '2023-01-07'),
  (10, 'Cansu Erol', 'BIREYSEL', 'İzmir', '5340000010', NULL, '2023-08-25'),
  (11, 'Doruk Aslan', 'BIREYSEL', 'Bursa', '0535 000 00 11', 'doruk.aslan@eposta.example', '2024-02-29'),
  (12, 'Esra Bilgin', 'BIREYSEL', 'Adana', NULL, 'esra@eposta.example', '2024-06-12'),
  (13, 'Ferit Oral', 'BIREYSEL', 'Trabzon', '0536 000 00 13', NULL, '2024-10-03'),
  (14, 'Gizem Acar', 'BIREYSEL', 'İstanbul', '0537-000-00-14', 'gizem_acar@posta.example', '2025-01-20'),
  (15, 'Halil Sezer', 'BIREYSEL', 'Ankara', '0538 000 00 15', NULL, '2025-04-23'),
  (16, 'Işıl Tekin', 'BIREYSEL', 'Eskişehir', '0539 000 00 16', 'isil.tekin@eposta.example', '2026-03-25'),
  (17, 'Jale Umut', 'BIREYSEL', 'İzmir', NULL, NULL, '2025-09-09'),
  (18, 'Kerem Soylu', 'BIREYSEL', 'İstanbul', '0541 000 00 18', 'kerem@posta', '2025-12-31');

INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat) VALUES
  ('STANDART', 0, 5, 95),
  ('STANDART', 6, 15, 140),
  ('STANDART', 16, 30, 210),
  ('STANDART', 31, 100, 340),
  ('HIZLI', 0, 5, 140),
  ('HIZLI', 6, 15, 205),
  ('HIZLI', 16, 30, 310),
  ('HIZLI', 31, 100, 480),
  ('AYNI_GUN', 0, 5, 220),
  ('AYNI_GUN', 6, 15, 320);

INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, kurye_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, teslim_tarihi, ucret) VALUES
  (1001, 'LK2600418', 10, 'Umay Çelik', 7, 6, 118, 'STANDART', 9.8, 12, 'TESLIM', '2026-01-06 11:15:00', '2026-01-09', '2026-01-11 12:50:00', 140),
  (1002, 'LK2600455', 12, 'Filiz Akın', 8, 9, 125, 'STANDART', 2.2, 3, 'TESLIM', '2026-01-07 09:05:00', '2026-01-10', '2026-01-11 14:33:00', 95),
  (1003, 'LK2600492', 1, 'Lale Bulut', 4, 5, 115, 'STANDART', 20, 22, 'TESLIM', '2026-01-08 11:10:00', '2026-01-11', '2026-01-15 12:57:00', 189),
  (1004, 'LK2600529', 3, 'Dilek Yaman', 8, 4, 112, 'STANDART', 3.1, 3, 'TESLIM', '2026-01-09 13:40:00', '2026-01-12', '2026-01-13 13:18:00', 85.5),
  (1005, 'LK2600566', 4, 'Rüzgar Tan', 6, 9, 125, 'STANDART', 0.9, 1, 'TESLIM', '2026-01-10 09:05:00', '2026-01-13', '2026-01-13 12:03:00', 85.5),
  (1006, 'LK2600603', 4, 'Ege Taş', 6, 6, 118, 'AYNI_GUN', 2.6, 4, 'TESLIM', '2026-01-12 11:10:00', '2026-01-12', '2026-01-12 15:02:00', 198),
  (1007, 'LK2600640', 9, 'Gani Soy', 6, 6, 118, 'AYNI_GUN', 3.4, 4, 'TESLIM', '2026-01-13 17:25:00', '2026-01-13', '2026-01-13 20:33:00', 220),
  (1008, 'LK2600677', 1, 'Rüzgar Tan', 4, 8, 123, 'STANDART', 11.4, 22, 'TESLIM', '2026-01-14 13:35:00', '2026-01-17', '2026-01-18 09:53:00', 189),
  (1009, 'LK2600714', 5, 'Rüzgar Tan', 5, 6, 118, 'HIZLI', 24.5, 27, 'IADE', '2026-01-15 17:50:00', '2026-01-16', NULL, 279),
  (1010, 'LK2600751', 2, 'Kadir Eren', 7, 9, 125, 'HIZLI', 8.6, 14, 'TESLIM', '2026-01-17 16:35:00', '2026-01-18', '2026-01-22 14:18:00', 184.5),
  (1011, 'LK2600788', 2, 'Rüzgar Tan', 7, 8, 123, 'STANDART', 3.8, 4, 'TESLIM', '2026-01-19 11:35:00', '2026-01-22', '2026-01-22 11:53:00', 85.5),
  (1012, 'LK2600825', 15, 'Perihan Kaya', 6, 5, 115, 'STANDART', 5.6, 9, 'TESLIM', '2026-01-20 17:50:00', '2026-01-23', '2026-01-25 13:03:00', 140),
  (1013, 'LK2600862', 6, 'Zafer Alp', 9, 4, 111, 'STANDART', 21.8, 27, 'TESLIM', '2026-01-21 16:25:00', '2026-01-24', '2026-01-24 12:42:00', 189),
  (1014, 'LK2600899', 12, 'Hale Orhan', 8, 8, 123, 'AYNI_GUN', 8.8, 14, 'TESLIM', '2026-01-23 09:40:00', '2026-01-23', '2026-01-23 13:20:00', 320),
  (1015, 'LK2600936', 3, 'Perihan Kaya', 8, 4, 111, 'STANDART', 7.6, 12, 'TESLIM', '2026-01-26 12:50:00', '2026-01-29', '2026-01-29 12:12:00', 126),
  (1016, 'LK2600973', 14, 'Beren Usta', 4, 4, 112, 'STANDART', 8.5, 9, 'TESLIM', '2026-01-27 13:20:00', '2026-01-30', '2026-01-30 13:03:00', 140),
  (1017, 'LK2601010', 10, 'Zafer Alp', 7, 7, 120, 'STANDART', 2.2, 4, 'TESLIM', '2026-01-28 09:05:00', '2026-01-31', '2026-01-31 13:27:00', 95),
  (1018, 'LK2601047', 14, 'Taner Koç', 4, 6, 117, 'HIZLI', 21.2, 35, 'TESLIM', '2026-01-30 14:25:00', '2026-01-31', '2026-01-31 18:34:00', 480),
  (1019, 'LK2601084', 8, 'Kadir Eren', 4, 7, 120, 'STANDART', 13.6, 22, 'TESLIM', '2026-02-02 14:40:00', '2026-02-05', '2026-02-05 11:33:00', 210),
  (1020, 'LK2601121', 17, 'Taner Koç', 7, 4, 112, 'HIZLI', 2.7, 5, 'IADE', '2026-02-04 09:20:00', '2026-02-05', NULL, 140),
  (1021, 'LK2601158', 2, 'Ege Taş', 7, 7, 120, 'STANDART', 2.8, 4, 'TESLIM', '2026-02-05 15:40:00', '2026-02-08', '2026-02-10 11:57:00', 85.5),
  (1022, 'LK2601195', 6, 'Vedat Gün', 9, 6, 117, 'STANDART', 1.7, 3, 'TESLIM', '2026-02-07 13:15:00', '2026-02-10', '2026-02-11 10:20:00', 85.5),
  (1023, 'LK2601232', 11, 'Kadir Eren', 5, 4, 112, 'HIZLI', 3.6, 4, 'TESLIM', '2026-02-09 15:25:00', '2026-02-10', '2026-02-12 10:32:00', 140),
  (1024, 'LK2601269', 1, 'Lale Bulut', 4, 8, 123, 'STANDART', 28.2, 35, 'TESLIM', '2026-02-10 17:25:00', '2026-02-13', '2026-02-15 10:20:00', 306),
  (1025, 'LK2601306', 1, 'Vedat Gün', 4, 4, 111, 'HIZLI', 18, 22, 'TESLIM', '2026-02-11 13:40:00', '2026-02-12', '2026-02-12 14:42:00', 279),
  (1026, 'LK2601343', 2, 'Sevgi Dal', 7, 7, 120, 'HIZLI', 2.9, 3, 'TESLIM', '2026-02-13 14:05:00', '2026-02-14', '2026-02-14 16:06:00', 126),
  (1027, 'LK2601380', 6, 'Umay Çelik', 9, 4, 111, 'STANDART', 1.2, 2, 'TESLIM', '2026-02-14 14:20:00', '2026-02-17', '2026-02-17 09:27:00', 85.5),
  (1028, 'LK2601417', 4, 'Beren Usta', 6, 6, 117, 'HIZLI', 2, 3, 'IADE', '2026-02-16 11:35:00', '2026-02-17', NULL, 126),
  (1029, 'LK2601454', 4, 'Rüzgar Tan', 6, 6, 117, 'HIZLI', 2.2, 2, 'TESLIM', '2026-02-17 13:15:00', '2026-02-18', '2026-02-18 12:18:00', 126),
  (1030, 'LK2601491', 2, 'Sevgi Dal', 7, 4, 112, 'STANDART', 21.4, 35, 'TESLIM', '2026-02-19 11:10:00', '2026-02-22', '2026-02-26 12:57:00', 306),
  (1031, 'LK2601528', 1, 'Nazlı Er', 4, 4, 112, 'STANDART', 6.6, 8, 'TESLIM', '2026-02-20 10:50:00', '2026-02-23', '2026-02-23 12:03:00', 126),
  (1032, 'LK2601565', 4, 'İlker Dinç', 6, 6, 117, 'STANDART', 11.2, 18, 'TESLIM', '2026-02-23 09:15:00', '2026-02-26', '2026-02-27 11:57:00', 189),
  (1033, 'LK2601602', 11, 'Sevgi Dal', 5, 9, 125, 'HIZLI', 2.7, 5, 'TESLIM', '2026-02-24 10:10:00', '2026-02-25', '2026-02-25 20:26:00', 140),
  (1034, 'LK2601639', 2, 'Umay Çelik', 7, 5, 115, 'HIZLI', 7.6, 9, 'TESLIM', '2026-02-25 12:10:00', '2026-02-26', '2026-02-26 14:50:00', 184.5),
  (1035, 'LK2601676', 1, 'Rüzgar Tan', 4, 4, 112, 'HIZLI', 1.7, 3, 'TESLIM', '2026-02-26 14:05:00', '2026-02-27', '2026-02-28 14:35:00', 126),
  (1036, 'LK2601713', 8, 'Gani Soy', 4, 9, 125, 'HIZLI', 2, 3, 'TESLIM', '2026-02-28 10:05:00', '2026-03-01', '2026-03-02 12:12:00', 140),
  (1037, 'LK2601750', 2, 'Vedat Gün', 7, 6, 117, 'STANDART', 2.2, 3, 'TESLIM', '2026-03-02 12:10:00', '2026-03-05', '2026-03-05 12:48:00', 85.5),
  (1038, 'LK2601787', 3, 'Okan Baş', 8, 4, 111, 'STANDART', 3.4, 4, 'TESLIM', '2026-03-03 18:40:00', '2026-03-06', '2026-03-06 11:03:00', 85.5),
  (1039, 'LK2601824', 1, 'Sevgi Dal', 4, 9, 125, 'HIZLI', 7.4, 8, 'IADE', '2026-03-05 11:40:00', '2026-03-06', NULL, 184.5),
  (1040, 'LK2601861', 3, 'Umay Çelik', 8, 8, 123, 'AYNI_GUN', 12.8, 14, 'TESLIM', '2026-03-06 13:25:00', '2026-03-06', '2026-03-06 20:17:00', 288),
  (1041, 'LK2601898', 4, 'Perihan Kaya', 6, 9, 125, 'STANDART', 1.6, 2, 'TESLIM', '2026-03-07 15:10:00', '2026-03-10', '2026-03-11 11:57:00', 85.5),
  (1042, 'LK2601935', 4, 'Rüzgar Tan', 6, 4, 111, 'STANDART', 3.8, 6, 'TESLIM', '2026-03-09 17:05:00', '2026-03-12', '2026-03-12 13:33:00', 126),
  (1043, 'LK2601972', 4, 'Ege Taş', 6, 9, 125, 'STANDART', 21.8, 27, 'TESLIM', '2026-03-11 10:35:00', '2026-03-14', '2026-03-14 10:38:00', 189),
  (1044, 'LK2602009', 8, 'Taner Koç', 4, 4, 111, 'STANDART', 31.9, 35, 'TESLIM', '2026-03-12 15:15:00', '2026-03-15', '2026-03-16 12:35:00', 340),
  (1045, 'LK2602046', 6, 'Perihan Kaya', 9, 4, 112, 'STANDART', 24.7, 27, 'IADE', '2026-03-13 11:40:00', '2026-03-16', NULL, 189),
  (1046, 'LK2602083', 14, 'Hale Orhan', 4, 4, 111, 'AYNI_GUN', 7.2, 14, 'TESLIM', '2026-03-14 17:20:00', '2026-03-14', '2026-03-14 22:32:00', 320),
  (1047, 'LK2602120', 8, 'Nazlı Er', 4, 5, 115, 'HIZLI', 11.4, 22, 'TESLIM', '2026-03-16 13:05:00', '2026-03-17', '2026-03-17 12:48:00', 310),
  (1048, 'LK2602157', 5, 'Lale Bulut', 5, 4, 111, 'STANDART', 2, 2, 'DAGITIMDA', '2026-03-17 09:50:00', '2026-03-20', NULL, 85.5),
  (1049, 'LK2602194', 10, 'Vedat Gün', 7, 7, 120, 'HIZLI', 2.2, 3, 'TESLIM', '2026-03-17 13:20:00', '2026-03-18', '2026-03-18 14:36:00', 140),
  (1050, 'LK2602231', 9, 'Ege Taş', 6, 6, NULL, 'STANDART', 9.2, 18, 'YOLDA', '2026-03-18 17:25:00', '2026-03-21', NULL, 210),
  (1051, 'LK2602268', 1, 'Umay Çelik', 4, 5, 115, 'STANDART', 8.8, 14, 'DAGITIMDA', '2026-03-19 14:35:00', '2026-03-22', NULL, 126),
  (1052, 'LK2602305', 1, 'Perihan Kaya', 4, 4, NULL, 'AYNI_GUN', 11.6, 14, 'YOLDA', '2026-03-19 18:25:00', '2026-03-19', NULL, 288),
  (1053, 'LK2602342', 5, 'Dilek Yaman', 5, 6, 118, 'STANDART', 4.7, 9, 'DAGITIMDA', '2026-03-20 17:15:00', '2026-03-23', NULL, 126),
  (1054, 'LK2602379', 5, 'Vedat Gün', 5, 5, NULL, 'AYNI_GUN', 1, 1, 'YOLDA', '2026-03-21 13:20:00', '2026-03-21', NULL, 198),
  (1055, 'LK2602416', 12, 'Sevgi Dal', 8, 8, NULL, 'AYNI_GUN', 12.8, 14, 'YOLDA', '2026-03-21 17:40:00', '2026-03-21', NULL, 320),
  (1056, 'LK2602453', 5, 'Ege Taş', 5, 4, 111, 'HIZLI', 4, 4, 'DAGITIMDA', '2026-03-23 15:25:00', '2026-03-24', NULL, 126),
  (1057, 'LK2602490', 3, 'Lale Bulut', 8, 8, NULL, 'AYNI_GUN', 11.4, 14, 'KABUL', '2026-03-24 12:25:00', '2026-03-24', NULL, 288),
  (1058, 'LK2602527', 4, 'Taner Koç', 6, 9, NULL, 'STANDART', 3.2, 6, 'YOLDA', '2026-03-24 14:25:00', '2026-03-27', NULL, 126),
  (1059, 'LK2602564', 9, 'Perihan Kaya', 6, 6, NULL, 'STANDART', 24.5, 27, 'KABUL', '2026-03-24 18:40:00', '2026-03-27', NULL, 210),
  (1060, 'LK2602601', 5, 'Ege Taş', 5, 6, NULL, 'HIZLI', 11.6, 14, 'KABUL', '2026-03-25 14:35:00', '2026-03-26', NULL, 184.5);

INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES
  (1, 1001, 7, 'KABUL', '2026-01-06 11:15:00'),
  (2, 1001, 2, 'AKTARMA', '2026-01-06 19:33:00'),
  (3, 1001, 3, 'AKTARMA', '2026-01-07 02:58:00'),
  (4, 1001, 6, 'VARIS', '2026-01-07 08:46:00'),
  (5, 1001, 6, 'DAGITIM', '2026-01-11 09:45:00'),
  (6, 1001, 6, 'TESLIM', '2026-01-11 12:50:00'),
  (7, 1002, 8, 'KABUL', '2026-01-07 09:05:00'),
  (8, 1002, 3, 'AKTARMA', '2026-01-07 15:24:00'),
  (9, 1002, 9, 'VARIS', '2026-01-08 02:39:00'),
  (10, 1002, 9, 'DAGITIM', '2026-01-11 09:45:00'),
  (11, 1002, 9, 'TESLIM', '2026-01-11 14:33:00'),
  (12, 1003, 4, 'KABUL', '2026-01-08 11:10:00'),
  (13, 1003, 2, 'AKTARMA', '2026-01-08 20:34:00'),
  (14, 1003, 5, 'VARIS', '2026-01-09 06:20:00'),
  (15, 1003, 5, 'DAGITIM', '2026-01-15 08:30:00'),
  (16, 1003, 5, 'TESLIM', '2026-01-15 12:57:00'),
  (17, 1004, 8, 'KABUL', '2026-01-09 13:40:00'),
  (18, 1004, 3, 'AKTARMA', '2026-01-09 20:08:00'),
  (19, 1004, 2, 'AKTARMA', '2026-01-10 05:31:00'),
  (20, 1004, 4, 'VARIS', '2026-01-10 11:12:00'),
  (21, 1004, 4, 'DAGITIM', '2026-01-13 09:45:00'),
  (22, 1004, 4, 'TESLIM', '2026-01-13 13:18:00'),
  (23, 1005, 6, 'KABUL', '2026-01-10 09:05:00'),
  (24, 1005, 3, 'AKTARMA', '2026-01-10 15:55:00'),
  (25, 1005, 9, 'VARIS', '2026-01-10 23:25:00'),
  (26, 1005, 9, 'DAGITIM', '2026-01-13 09:30:00'),
  (27, 1005, 9, 'TESLIM', '2026-01-13 12:03:00'),
  (28, 1006, 6, 'KABUL', '2026-01-12 11:10:00'),
  (29, 1006, 6, 'VARIS', '2026-01-12 13:10:00'),
  (30, 1006, 6, 'DAGITIM', '2026-01-12 13:35:00'),
  (31, 1006, 6, 'TESLIM', '2026-01-12 15:02:00'),
  (32, 1007, 6, 'KABUL', '2026-01-13 17:25:00'),
  (33, 1007, 6, 'VARIS', '2026-01-13 18:35:00'),
  (34, 1007, 6, 'DAGITIM', '2026-01-13 19:00:00'),
  (35, 1007, 6, 'TESLIM', '2026-01-13 20:33:00'),
  (36, 1008, 4, 'KABUL', '2026-01-14 13:35:00'),
  (37, 1008, 2, 'AKTARMA', '2026-01-14 22:55:00'),
  (38, 1008, 3, 'AKTARMA', '2026-01-15 06:20:00'),
  (39, 1008, 8, 'VARIS', '2026-01-15 14:24:00'),
  (40, 1008, 8, 'DAGITIM', '2026-01-18 08:05:00'),
  (41, 1008, 8, 'TESLIM', '2026-01-18 09:53:00'),
  (42, 1009, 5, 'KABUL', '2026-01-15 17:50:00'),
  (43, 1009, 2, 'AKTARMA', '2026-01-16 03:04:00'),
  (44, 1009, 3, 'AKTARMA', '2026-01-16 10:52:00'),
  (45, 1009, 6, 'VARIS', '2026-01-16 19:08:00'),
  (46, 1009, 6, 'DAGITIM', '2026-01-16 21:18:00'),
  (47, 1009, 6, 'IADE', '2026-01-16 23:06:00'),
  (48, 1010, 7, 'KABUL', '2026-01-17 16:35:00'),
  (49, 1010, 2, 'AKTARMA', '2026-01-18 01:46:00'),
  (50, 1010, 3, 'AKTARMA', '2026-01-18 12:59:00'),
  (51, 1010, 9, 'VARIS', '2026-01-18 18:40:00'),
  (52, 1010, 9, 'DAGITIM', '2026-01-22 09:45:00'),
  (53, 1010, 9, 'TESLIM', '2026-01-22 14:18:00'),
  (54, 1011, 7, 'KABUL', '2026-01-19 11:35:00'),
  (55, 1011, 2, 'AKTARMA', '2026-01-19 17:46:00'),
  (56, 1011, 3, 'AKTARMA', '2026-01-20 02:59:00'),
  (57, 1011, 8, 'VARIS', '2026-01-20 08:09:00'),
  (58, 1011, 8, 'DAGITIM', '2026-01-22 08:05:00'),
  (59, 1011, 8, 'TESLIM', '2026-01-22 11:53:00'),
  (60, 1012, 6, 'KABUL', '2026-01-20 17:50:00'),
  (61, 1012, 3, 'AKTARMA', '2026-01-21 02:30:00'),
  (62, 1012, 2, 'AKTARMA', '2026-01-21 10:06:00'),
  (63, 1012, 5, 'VARIS', '2026-01-21 18:30:00'),
  (64, 1012, 5, 'DAGITIM', '2026-01-25 10:30:00'),
  (65, 1012, 5, 'TESLIM', '2026-01-25 13:03:00'),
  (66, 1013, 9, 'KABUL', '2026-01-21 16:25:00'),
  (67, 1013, 3, 'AKTARMA', '2026-01-21 23:04:00'),
  (68, 1013, 2, 'AKTARMA', '2026-01-22 06:36:00'),
  (69, 1013, 4, 'VARIS', '2026-01-22 15:13:00'),
  (70, 1013, 4, 'DAGITIM', '2026-01-24 10:30:00'),
  (71, 1013, 4, 'TESLIM', '2026-01-24 12:42:00'),
  (72, 1014, 8, 'KABUL', '2026-01-23 09:40:00'),
  (73, 1014, 8, 'VARIS', '2026-01-23 10:50:00'),
  (74, 1014, 8, 'DAGITIM', '2026-01-23 11:15:00'),
  (75, 1014, 8, 'TESLIM', '2026-01-23 13:20:00'),
  (76, 1015, 8, 'KABUL', '2026-01-26 12:50:00'),
  (77, 1015, 3, 'AKTARMA', '2026-01-26 22:34:00'),
  (78, 1015, 2, 'AKTARMA', '2026-01-27 10:07:00'),
  (79, 1015, 4, 'VARIS', '2026-01-27 15:50:00'),
  (80, 1015, 4, 'DAGITIM', '2026-01-29 09:45:00'),
  (81, 1015, 4, 'TESLIM', '2026-01-29 12:12:00'),
  (82, 1016, 4, 'KABUL', '2026-01-27 13:20:00'),
  (83, 1016, 2, 'AKTARMA', '2026-01-27 19:48:00'),
  (84, 1016, 4, 'VARIS', '2026-01-28 03:17:00'),
  (85, 1016, 4, 'DAGITIM', '2026-01-30 08:30:00'),
  (86, 1016, 4, 'TESLIM', '2026-01-30 13:03:00'),
  (87, 1017, 7, 'KABUL', '2026-01-28 09:05:00'),
  (88, 1017, 2, 'AKTARMA', '2026-01-28 18:41:00'),
  (89, 1017, 7, 'VARIS', '2026-01-29 06:08:00'),
  (90, 1017, 7, 'DAGITIM', '2026-01-31 10:15:00'),
  (91, 1017, 7, 'TESLIM', '2026-01-31 13:27:00'),
  (92, 1018, 4, 'KABUL', '2026-01-30 14:25:00'),
  (93, 1018, 2, 'AKTARMA', '2026-01-30 23:15:00'),
  (94, 1018, 3, 'AKTARMA', '2026-01-31 06:35:00'),
  (95, 1018, 6, 'VARIS', '2026-01-31 12:19:00'),
  (96, 1018, 6, 'DAGITIM', '2026-01-31 14:29:00'),
  (97, 1018, 6, 'TESLIM', '2026-01-31 18:34:00'),
  (98, 1019, 4, 'KABUL', '2026-02-02 14:40:00'),
  (99, 1019, 2, 'AKTARMA', '2026-02-02 23:24:00'),
  (100, 1019, 7, 'VARIS', '2026-02-03 09:12:00');

INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES
  (101, 1019, 7, 'DAGITIM', '2026-02-05 08:45:00'),
  (102, 1019, 7, 'TESLIM', '2026-02-05 11:33:00'),
  (103, 1020, 7, 'KABUL', '2026-02-04 09:20:00'),
  (104, 1020, 2, 'AKTARMA', '2026-02-04 19:00:00'),
  (105, 1020, 4, 'VARIS', '2026-02-05 04:16:00'),
  (106, 1020, 4, 'DAGITIM', '2026-02-09 10:45:00'),
  (107, 1020, 4, 'IADE', '2026-02-09 13:57:00'),
  (108, 1021, 7, 'KABUL', '2026-02-05 15:40:00'),
  (109, 1021, 2, 'AKTARMA', '2026-02-06 01:02:00'),
  (110, 1021, 7, 'VARIS', '2026-02-06 08:49:00'),
  (111, 1021, 7, 'DAGITIM', '2026-02-10 09:30:00'),
  (112, 1021, 7, 'TESLIM', '2026-02-10 11:57:00'),
  (113, 1022, 9, 'KABUL', '2026-02-07 13:15:00'),
  (114, 1022, 3, 'AKTARMA', '2026-02-07 22:28:00'),
  (115, 1022, 6, 'VARIS', '2026-02-08 08:11:00'),
  (116, 1022, 6, 'DAGITIM', '2026-02-11 08:15:00'),
  (117, 1022, 6, 'TESLIM', '2026-02-11 10:20:00'),
  (118, 1023, 5, 'KABUL', '2026-02-09 15:25:00'),
  (119, 1023, 2, 'AKTARMA', '2026-02-09 22:13:00'),
  (120, 1023, 4, 'VARIS', '2026-02-10 07:30:00'),
  (121, 1023, 4, 'DAGITIM', '2026-02-12 08:05:00'),
  (122, 1023, 4, 'TESLIM', '2026-02-12 10:32:00'),
  (123, 1024, 4, 'KABUL', '2026-02-10 17:25:00'),
  (124, 1024, 2, 'AKTARMA', '2026-02-10 23:33:00'),
  (125, 1024, 3, 'AKTARMA', '2026-02-11 08:36:00'),
  (126, 1024, 8, 'VARIS', '2026-02-11 16:57:00'),
  (127, 1024, 8, 'DAGITIM', '2026-02-15 09:15:00'),
  (128, 1024, 8, 'TESLIM', '2026-02-15 10:20:00'),
  (129, 1025, 4, 'KABUL', '2026-02-11 13:40:00'),
  (130, 1025, 2, 'AKTARMA', '2026-02-11 22:43:00'),
  (131, 1025, 4, 'VARIS', '2026-02-12 10:05:00'),
  (132, 1025, 4, 'DAGITIM', '2026-02-12 10:15:00'),
  (133, 1025, 4, 'TESLIM', '2026-02-12 14:42:00'),
  (134, 1026, 7, 'KABUL', '2026-02-13 14:05:00'),
  (135, 1026, 2, 'AKTARMA', '2026-02-13 22:44:00'),
  (136, 1026, 7, 'VARIS', '2026-02-14 09:51:00'),
  (137, 1026, 7, 'DAGITIM', '2026-02-14 13:01:00'),
  (138, 1026, 7, 'TESLIM', '2026-02-14 16:06:00'),
  (139, 1027, 9, 'KABUL', '2026-02-14 14:20:00'),
  (140, 1027, 3, 'AKTARMA', '2026-02-14 23:27:00'),
  (141, 1027, 2, 'AKTARMA', '2026-02-15 08:36:00'),
  (142, 1027, 4, 'VARIS', '2026-02-15 14:04:00'),
  (143, 1027, 4, 'DAGITIM', '2026-02-17 08:15:00'),
  (144, 1027, 4, 'TESLIM', '2026-02-17 09:27:00'),
  (145, 1028, 6, 'KABUL', '2026-02-16 11:35:00'),
  (146, 1028, 3, 'AKTARMA', '2026-02-16 20:11:00'),
  (147, 1028, 6, 'VARIS', '2026-02-17 03:41:00'),
  (148, 1028, 6, 'DAGITIM', '2026-02-17 09:15:00'),
  (149, 1028, 6, 'IADE', '2026-02-17 11:27:00'),
  (150, 1029, 6, 'KABUL', '2026-02-17 13:15:00'),
  (151, 1029, 3, 'AKTARMA', '2026-02-17 23:04:00'),
  (152, 1029, 6, 'VARIS', '2026-02-18 06:35:00'),
  (153, 1029, 6, 'DAGITIM', '2026-02-18 08:45:00'),
  (154, 1029, 6, 'TESLIM', '2026-02-18 12:18:00'),
  (155, 1030, 7, 'KABUL', '2026-02-19 11:10:00'),
  (156, 1030, 2, 'AKTARMA', '2026-02-19 17:38:00'),
  (157, 1030, 4, 'VARIS', '2026-02-20 02:56:00'),
  (158, 1030, 4, 'DAGITIM', '2026-02-26 09:45:00'),
  (159, 1030, 4, 'TESLIM', '2026-02-26 12:57:00'),
  (160, 1031, 4, 'KABUL', '2026-02-20 10:50:00'),
  (161, 1031, 2, 'AKTARMA', '2026-02-20 17:32:00'),
  (162, 1031, 4, 'VARIS', '2026-02-21 02:44:00'),
  (163, 1031, 4, 'DAGITIM', '2026-02-23 10:15:00'),
  (164, 1031, 4, 'TESLIM', '2026-02-23 12:03:00'),
  (165, 1032, 6, 'KABUL', '2026-02-23 09:15:00'),
  (166, 1032, 3, 'AKTARMA', '2026-02-23 17:33:00'),
  (167, 1032, 6, 'VARIS', '2026-02-24 02:50:00'),
  (168, 1032, 6, 'DAGITIM', '2026-02-27 10:30:00'),
  (169, 1032, 6, 'TESLIM', '2026-02-27 11:57:00'),
  (170, 1033, 5, 'KABUL', '2026-02-24 10:10:00'),
  (171, 1033, 2, 'AKTARMA', '2026-02-24 19:44:00'),
  (172, 1033, 3, 'AKTARMA', '2026-02-25 07:00:00'),
  (173, 1033, 9, 'VARIS', '2026-02-25 12:43:00'),
  (174, 1033, 9, 'DAGITIM', '2026-02-25 15:53:00'),
  (175, 1033, 9, 'TESLIM', '2026-02-25 20:26:00'),
  (176, 1034, 7, 'KABUL', '2026-02-25 12:10:00'),
  (177, 1034, 2, 'AKTARMA', '2026-02-25 20:44:00'),
  (178, 1034, 5, 'VARIS', '2026-02-26 08:06:00'),
  (179, 1034, 5, 'DAGITIM', '2026-02-26 10:45:00'),
  (180, 1034, 5, 'TESLIM', '2026-02-26 14:50:00'),
  (181, 1035, 4, 'KABUL', '2026-02-26 14:05:00'),
  (182, 1035, 2, 'AKTARMA', '2026-02-26 20:54:00'),
  (183, 1035, 4, 'VARIS', '2026-02-27 06:06:00'),
  (184, 1035, 4, 'DAGITIM', '2026-02-28 10:30:00'),
  (185, 1035, 4, 'TESLIM', '2026-02-28 14:35:00'),
  (186, 1036, 4, 'KABUL', '2026-02-28 10:05:00'),
  (187, 1036, 2, 'AKTARMA', '2026-02-28 16:28:00'),
  (188, 1036, 3, 'AKTARMA', '2026-03-01 02:06:00'),
  (189, 1036, 9, 'VARIS', '2026-03-01 10:48:00'),
  (190, 1036, 9, 'DAGITIM', '2026-03-02 09:45:00'),
  (191, 1036, 9, 'TESLIM', '2026-03-02 12:12:00'),
  (192, 1037, 7, 'KABUL', '2026-03-02 12:10:00'),
  (193, 1037, 2, 'AKTARMA', '2026-03-02 20:57:00'),
  (194, 1037, 3, 'AKTARMA', '2026-03-03 06:41:00'),
  (195, 1037, 6, 'VARIS', '2026-03-03 11:52:00'),
  (196, 1037, 6, 'DAGITIM', '2026-03-05 08:15:00'),
  (197, 1037, 6, 'TESLIM', '2026-03-05 12:48:00'),
  (198, 1038, 8, 'KABUL', '2026-03-03 18:40:00'),
  (199, 1038, 3, 'AKTARMA', '2026-03-04 01:28:00'),
  (200, 1038, 2, 'AKTARMA', '2026-03-04 08:49:00');

INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES
  (201, 1038, 4, 'VARIS', '2026-03-04 17:17:00'),
  (202, 1038, 4, 'DAGITIM', '2026-03-06 08:30:00'),
  (203, 1038, 4, 'TESLIM', '2026-03-06 11:03:00'),
  (204, 1039, 4, 'KABUL', '2026-03-05 11:40:00'),
  (205, 1039, 2, 'AKTARMA', '2026-03-05 20:54:00'),
  (206, 1039, 3, 'AKTARMA', '2026-03-06 06:39:00'),
  (207, 1039, 9, 'VARIS', '2026-03-06 15:01:00'),
  (208, 1039, 9, 'DAGITIM', '2026-03-08 08:30:00'),
  (209, 1039, 9, 'IADE', '2026-03-08 09:35:00'),
  (210, 1040, 8, 'KABUL', '2026-03-06 13:25:00'),
  (211, 1040, 8, 'VARIS', '2026-03-06 15:25:00'),
  (212, 1040, 8, 'DAGITIM', '2026-03-06 15:50:00'),
  (213, 1040, 8, 'TESLIM', '2026-03-06 20:17:00'),
  (214, 1041, 6, 'KABUL', '2026-03-07 15:10:00'),
  (215, 1041, 3, 'AKTARMA', '2026-03-07 23:21:00'),
  (216, 1041, 9, 'VARIS', '2026-03-08 08:39:00'),
  (217, 1041, 9, 'DAGITIM', '2026-03-11 10:30:00'),
  (218, 1041, 9, 'TESLIM', '2026-03-11 11:57:00'),
  (219, 1042, 6, 'KABUL', '2026-03-09 17:05:00'),
  (220, 1042, 3, 'AKTARMA', '2026-03-10 02:17:00'),
  (221, 1042, 2, 'AKTARMA', '2026-03-10 12:07:00'),
  (222, 1042, 4, 'VARIS', '2026-03-10 20:50:00'),
  (223, 1042, 4, 'DAGITIM', '2026-03-12 08:45:00'),
  (224, 1042, 4, 'TESLIM', '2026-03-12 13:33:00'),
  (225, 1043, 6, 'KABUL', '2026-03-11 10:35:00'),
  (226, 1043, 3, 'AKTARMA', '2026-03-11 16:57:00'),
  (227, 1043, 9, 'VARIS', '2026-03-12 02:19:00'),
  (228, 1043, 9, 'DAGITIM', '2026-03-14 08:05:00'),
  (229, 1043, 9, 'TESLIM', '2026-03-14 10:38:00'),
  (230, 1044, 4, 'KABUL', '2026-03-12 15:15:00'),
  (231, 1044, 2, 'AKTARMA', '2026-03-12 21:34:00'),
  (232, 1044, 4, 'VARIS', '2026-03-13 06:51:00'),
  (233, 1044, 4, 'DAGITIM', '2026-03-16 10:30:00'),
  (234, 1044, 4, 'TESLIM', '2026-03-16 12:35:00'),
  (235, 1045, 9, 'KABUL', '2026-03-13 11:40:00'),
  (236, 1045, 3, 'AKTARMA', '2026-03-13 20:22:00'),
  (237, 1045, 2, 'AKTARMA', '2026-03-14 03:48:00'),
  (238, 1045, 4, 'VARIS', '2026-03-14 11:52:00'),
  (239, 1045, 4, 'DAGITIM', '2026-03-18 09:30:00'),
  (240, 1045, 4, 'IADE', '2026-03-18 11:42:00'),
  (241, 1046, 4, 'KABUL', '2026-03-14 17:20:00'),
  (242, 1046, 4, 'VARIS', '2026-03-14 18:55:00'),
  (243, 1046, 4, 'DAGITIM', '2026-03-14 19:20:00'),
  (244, 1046, 4, 'TESLIM', '2026-03-14 22:32:00'),
  (245, 1047, 4, 'KABUL', '2026-03-16 13:05:00'),
  (246, 1047, 2, 'AKTARMA', '2026-03-16 19:28:00'),
  (247, 1047, 5, 'VARIS', '2026-03-17 04:54:00'),
  (248, 1047, 5, 'DAGITIM', '2026-03-17 09:15:00'),
  (249, 1047, 5, 'TESLIM', '2026-03-17 12:48:00'),
  (250, 1048, 5, 'KABUL', '2026-03-17 09:50:00'),
  (251, 1048, 2, 'AKTARMA', '2026-03-17 19:29:00'),
  (252, 1048, 4, 'VARIS', '2026-03-18 05:19:00'),
  (253, 1048, 4, 'DAGITIM', '2026-03-20 09:45:00'),
  (254, 1049, 7, 'KABUL', '2026-03-17 13:20:00'),
  (255, 1049, 2, 'AKTARMA', '2026-03-17 22:32:00'),
  (256, 1049, 7, 'VARIS', '2026-03-18 10:14:00'),
  (257, 1049, 7, 'DAGITIM', '2026-03-18 13:24:00'),
  (258, 1049, 7, 'TESLIM', '2026-03-18 14:36:00'),
  (259, 1050, 6, 'KABUL', '2026-03-18 17:25:00'),
  (260, 1050, 3, 'AKTARMA', '2026-03-19 00:14:00'),
  (261, 1051, 4, 'KABUL', '2026-03-19 14:35:00'),
  (262, 1051, 2, 'AKTARMA', '2026-03-19 23:40:00'),
  (263, 1051, 5, 'VARIS', '2026-03-20 11:07:00'),
  (264, 1051, 5, 'DAGITIM', '2026-03-22 10:15:00'),
  (265, 1052, 4, 'KABUL', '2026-03-19 18:25:00'),
  (266, 1053, 5, 'KABUL', '2026-03-20 17:15:00'),
  (267, 1053, 2, 'AKTARMA', '2026-03-21 01:23:00'),
  (268, 1053, 3, 'AKTARMA', '2026-03-21 10:25:00'),
  (269, 1053, 6, 'VARIS', '2026-03-21 15:58:00'),
  (270, 1053, 6, 'DAGITIM', '2026-03-24 08:45:00'),
  (271, 1054, 5, 'KABUL', '2026-03-21 13:20:00'),
  (272, 1055, 8, 'KABUL', '2026-03-21 17:40:00'),
  (273, 1056, 5, 'KABUL', '2026-03-23 15:25:00'),
  (274, 1056, 2, 'AKTARMA', '2026-03-24 01:02:00'),
  (275, 1056, 4, 'VARIS', '2026-03-24 12:47:00'),
  (276, 1056, 4, 'DAGITIM', '2026-03-24 15:57:00'),
  (277, 1057, 8, 'KABUL', '2026-03-24 12:25:00'),
  (278, 1058, 6, 'KABUL', '2026-03-24 14:25:00'),
  (279, 1058, 3, 'AKTARMA', '2026-03-24 23:44:00'),
  (280, 1059, 6, 'KABUL', '2026-03-24 18:40:00'),
  (281, 1060, 5, 'KABUL', '2026-03-25 14:35:00');

INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES
  (1, 1001, 'NAKIT', 140, '2026-01-06 11:15:00'),
  (2, 1002, 'KART', 95, '2026-01-07 09:05:00'),
  (3, 1003, 'HAVALE', 189, '2026-01-20 11:10:00'),
  (4, 1004, 'KART', 85.5, '2026-01-16 13:40:00'),
  (5, 1005, 'HAVALE', 85.5, '2026-01-12 09:05:00'),
  (6, 1006, 'HAVALE', 99, '2026-01-17 11:10:00'),
  (7, 1006, 'HAVALE', 99, '2026-01-31 11:10:00'),
  (8, 1007, 'NAKIT', 220, '2026-01-13 17:25:00'),
  (9, 1008, 'KART', 189, '2026-01-16 13:35:00'),
  (10, 1011, 'HAVALE', 85.5, '2026-01-21 11:35:00'),
  (11, 1012, 'NAKIT', 140, '2026-01-20 17:50:00'),
  (12, 1013, 'HAVALE', 189, '2026-02-02 16:25:00'),
  (13, 1014, 'KART', 320, '2026-01-23 09:40:00'),
  (14, 1015, 'HAVALE', 126, '2026-02-02 12:50:00'),
  (15, 1016, 'KART', 140, '2026-01-27 13:20:00'),
  (16, 1017, 'KART', 95, '2026-01-28 09:05:00'),
  (17, 1018, 'KART', 480, '2026-01-30 14:25:00'),
  (18, 1019, 'KART', 210, '2026-02-02 14:40:00'),
  (19, 1021, 'HAVALE', 85.5, '2026-02-17 15:40:00'),
  (20, 1022, 'KART', 85.5, '2026-02-14 13:15:00'),
  (21, 1023, 'NAKIT', 140, '2026-02-09 15:25:00'),
  (22, 1024, 'HAVALE', 306, '2026-02-17 17:25:00'),
  (23, 1026, 'HAVALE', 126, '2026-02-25 14:05:00'),
  (24, 1028, 'HAVALE', 126, '2026-02-23 11:35:00'),
  (25, 1029, 'KART', 126, '2026-03-01 13:15:00'),
  (26, 1030, 'HAVALE', 306, '2026-03-03 11:10:00'),
  (27, 1031, 'HAVALE', 126, '2026-03-04 10:50:00'),
  (28, 1032, 'HAVALE', 189, '2026-02-25 09:15:00'),
  (29, 1033, 'KART', 140, '2026-02-24 10:10:00'),
  (30, 1034, 'HAVALE', 92.25, '2026-03-02 12:10:00'),
  (31, 1034, 'HAVALE', 92.25, '2026-03-16 12:10:00'),
  (32, 1035, 'HAVALE', 126, '2026-02-28 14:05:00'),
  (33, 1036, 'KART', 140, '2026-02-28 10:05:00'),
  (34, 1037, 'KART', 85.5, '2026-03-09 12:10:00'),
  (35, 1038, 'HAVALE', 42.75, '2026-03-08 18:40:00'),
  (36, 1040, 'HAVALE', 288, '2026-03-08 13:25:00'),
  (37, 1041, 'HAVALE', 85.5, '2026-03-19 15:10:00'),
  (38, 1042, 'HAVALE', 126, '2026-03-11 17:05:00'),
  (39, 1043, 'HAVALE', 94.5, '2026-03-16 10:35:00'),
  (40, 1044, 'KART', 340, '2026-03-12 15:15:00'),
  (41, 1046, 'KART', 320, '2026-03-14 17:20:00'),
  (42, 1047, 'KART', 310, '2026-03-16 13:05:00'),
  (43, 1048, 'HAVALE', 42.75, '2026-03-22 09:50:00'),
  (44, 1049, 'NAKIT', 140, '2026-03-17 13:20:00'),
  (45, 1050, 'NAKIT', 210, '2026-03-18 17:25:00'),
  (46, 1053, 'HAVALE', 126, '2026-03-22 17:15:00'),
  (47, 1054, 'HAVALE', 198, '2026-03-23 13:20:00'),
  (48, 1055, 'KART', 320, '2026-03-21 17:40:00'),
  (49, 1059, 'KART', 210, '2026-03-24 18:40:00');

INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis, kapanis, puan) VALUES
  (1, 1001, 'Gecikme', '2026-01-11', '2026-01-13', 4),
  (2, 1004, 'Gecikme', '2026-01-13', '2026-01-18', 2),
  (3, 1012, 'Hasar', '2026-01-25', NULL, NULL),
  (4, 1023, 'Gecikme', '2026-02-12', '2026-02-13', 5),
  (5, 1032, 'Ücret itirazı', '2026-02-27', '2026-03-02', 3),
  (6, 1009, 'Yanlış adres', '2026-01-20', '2026-01-29', 1),
  (7, 1020, 'Hasar', '2026-02-08', '2026-02-12', 3),
  (8, 1031, 'Kurye davranışı', '2026-02-24', NULL, NULL),
  (9, 1045, 'Gecikme', '2026-03-18', NULL, NULL);

GO

-- Kontrol sistemi: cevabını gerçek veriyle sınar ve sonucu Türkçe anlatır.
IF OBJECT_ID(N'kontrol_gunluk') IS NULL
  CREATE TABLE kontrol_gunluk (
    soru   nvarchar(10)  NOT NULL,
    gecti  bit           NOT NULL,
    zaman  datetime2(3)  NOT NULL DEFAULT SYSDATETIME(),
    surum  nvarchar(60)            -- cevap prosedürünün o anki hâli
  );
GO

CREATE TABLE kontrol_soru (
  soru     nvarchar(10)   CONSTRAINT kontrol_soru_pk PRIMARY KEY,
  bolum    int            NOT NULL,
  baslik   nvarchar(200)  NOT NULL,
  tur      nvarchar(10)   NOT NULL,
  sirali   bit            NOT NULL,
  cozum    nvarchar(max),
  nesne    nvarchar(128),
  testler  nvarchar(max),
  ek       bit            NOT NULL
);

-- Cevabın metninde bulunması ya da bulunmaması gereken yazılışlar (soru "EXISTS ile çöz" diyorsa).
CREATE TABLE kontrol_sart (
  soru     nvarchar(10)   NOT NULL,
  sira     int            NOT NULL,
  gerekli  bit            NOT NULL,
  desen    nvarchar(400)  NOT NULL,
  mesaj    nvarchar(900)  NOT NULL,
  CONSTRAINT kontrol_sart_pk PRIMARY KEY (soru, sira)
);

-- İkinci denemede tablolara geçici olarak eklenen satırlar. soru '*' ise her soruda eklenir.
CREATE TABLE kontrol_ek (
  soru   nvarchar(10)   NOT NULL,
  sira   int            NOT NULL,
  komut  nvarchar(max)  NOT NULL,
  CONSTRAINT kontrol_ek_pk PRIMARY KEY (soru, sira)
);

CREATE TABLE kontrol_yanlis (
  soru      nvarchar(10)   NOT NULL,
  sira      int            NOT NULL,
  sorgu     nvarchar(max)  NOT NULL,
  aciklama  nvarchar(max)  NOT NULL,
  CONSTRAINT kontrol_yanlis_pk PRIMARY KEY (soru, sira)
);
GO

IF SCHEMA_ID(N'kontrol_motor') IS NULL EXEC (N'CREATE SCHEMA kontrol_motor');
GO

------------------------------------------------------------ değerleri metne çevir
CREATE OR ALTER FUNCTION kontrol_motor.sayi_yaz(@p decimal(38,6)) RETURNS nvarchar(50) AS
BEGIN
  RETURN REPLACE(TRIM(TRAILING '.' FROM TRIM(TRAILING '0' FROM CONVERT(varchar(50), @p))), '.', ',');
END;
GO

CREATE OR ALTER FUNCTION kontrol_motor.tarih_yaz(@p datetime2(0)) RETURNS nvarchar(20) AS
BEGIN
  RETURN REPLACE(CONVERT(varchar(19), @p, 120), ' 00:00:00', '');
END;
GO

CREATE OR ALTER FUNCTION kontrol_motor.deger_yaz(@p sql_variant) RETURNS nvarchar(4000) AS
BEGIN
  DECLARE @tur sysname = CONVERT(sysname, SQL_VARIANT_PROPERTY(@p, 'BaseType'));
  RETURN CASE
    WHEN @p IS NULL THEN N'(boş)'
    WHEN @tur IN ('float', 'real') THEN kontrol_motor.sayi_yaz(ROUND(CONVERT(float, @p), 6))
    WHEN @tur IN ('decimal', 'numeric', 'money', 'smallmoney', 'bigint', 'int', 'smallint', 'tinyint', 'bit') THEN kontrol_motor.sayi_yaz(CONVERT(decimal(38,6), @p))
    WHEN @tur IN ('date', 'datetime', 'datetime2', 'smalldatetime', 'datetimeoffset') THEN kontrol_motor.tarih_yaz(CONVERT(datetime2(0), @p))
    WHEN @tur = 'time' THEN CONVERT(nvarchar(8), CONVERT(time(0), @p))
    WHEN DATALENGTH(CONVERT(nvarchar(4000), @p)) = 0 THEN N''''''
    ELSE CONVERT(nvarchar(4000), @p)
  END;
END;
GO

------------------------------------------------------------ testlerin içinde kullanılan yardımcılar
-- Sonuçlar oturum değişkenlerinde (SESSION_CONTEXT) birikir: testlerin yaptığı her şey geri alınırken onlar kalır.
CREATE OR ALTER PROCEDURE kontrol_motor.isle @tuttu bit, @mesaj nvarchar(4000) AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @ad nvarchar(128) = IIF(@tuttu = 1, N'kontrol_tamam', N'kontrol_kalan');
  DECLARE @n int = ISNULL(CONVERT(int, SESSION_CONTEXT(@ad)), 0) + 1;
  EXEC sp_set_session_context @ad, @n;
  IF @ad = N'kontrol_kalan'
  BEGIN
    SET @ad = CONCAT(N'kontrol_kalan_', @n);
    SET @mesaj = LEFT(@mesaj, 900);
    EXEC sp_set_session_context @ad, @mesaj;
  END;
END;
GO

CREATE OR ALTER PROCEDURE kontrol_motor.esit @ad nvarchar(400), @gelen sql_variant, @beklenen sql_variant AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @g nvarchar(4000) = kontrol_motor.deger_yaz(@gelen), @b nvarchar(4000) = kontrol_motor.deger_yaz(@beklenen);
  DECLARE @tuttu bit = IIF(@g = @b COLLATE Latin1_General_100_BIN2, 1, 0), @mesaj nvarchar(4000) = CONCAT(@ad, N' → beklenen: ', @b, N', gelen: ', @g);
  EXEC kontrol_motor.isle @tuttu, @mesaj;
END;
GO

CREATE OR ALTER PROCEDURE kontrol_motor.dogru @ad nvarchar(400), @kosul bit AS
BEGIN
  SET NOCOUNT ON;
  EXEC kontrol_motor.isle @kosul, @ad;
END;
GO

-- Komutun verilen numarayla hata vermesini bekler. Komutun yaptığı her durumda geri alınır.
CREATE OR ALTER PROCEDURE kontrol_motor.hata_bekle @ad nvarchar(400), @komut nvarchar(max), @kod int AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @gelen int = 0, @mesaj nvarchar(4000), @tuttu bit;
  SAVE TRANSACTION kontrol_hata;
  BEGIN TRY
    EXEC (@komut);
  END TRY
  BEGIN CATCH
    SELECT @gelen = ERROR_NUMBER(), @mesaj = ERROR_MESSAGE();
  END CATCH;
  IF XACT_STATE() = 1 ROLLBACK TRANSACTION kontrol_hata;
  -- Tekrar eden değer kısıtta 2627, tekil index'te 2601 verir. Sığmayan metin 2628, eski uyumluluk düzeyinde 8152.
  SET @tuttu = IIF(@gelen = @kod OR (@kod = 2627 AND @gelen = 2601) OR (@kod = 2628 AND @gelen = 8152), 1, 0);
  SET @mesaj = CONCAT(@ad, N' → ', @kod, IIF(@gelen = 0, N' numaralı hata bekleniyordu, hiç hata çıkmadı', CONCAT(N' numaralı hata bekleniyordu, gelen: ', @gelen, N' ', @mesaj)));
  EXEC kontrol_motor.isle @tuttu, @mesaj;
END;
GO

------------------------------------------------------------ bir sorgunun sonucunu metne çevir
-- Sonucu çağıranın #satir tablosuna yazar: her satır, değerleri | ile ayrılmış tek bir metin olur.
-- kim: s = senin cevabın, b = beklenen, y = bilinen bir yanlış
CREATE OR ALTER PROCEDURE kontrol_motor.oku @kim nchar(1), @sorgu nvarchar(max), @sutun nvarchar(max) = NULL OUTPUT, @sutun_sayisi int = NULL OUTPUT AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @kur nvarchar(max), @adlar nvarchar(max), @yaz nvarchar(max), @komut nvarchar(max);
  DELETE FROM #satir WHERE kim = @kim;

  SELECT @sutun_sayisi = COUNT(*),
         @sutun = STRING_AGG(CONVERT(nvarchar(max), ISNULL(NULLIF(name, N''), N'(adsız)')), N', ') WITHIN GROUP (ORDER BY column_ordinal),
         @adlar = STRING_AGG(CONVERT(nvarchar(max), c), N', ') WITHIN GROUP (ORDER BY column_ordinal),
         @kur = STRING_AGG(CONVERT(nvarchar(max), CONCAT(c, N' ', system_type_name, IIF(collation_name IS NULL, N'', N' COLLATE ' + collation_name), N' NULL')), N', ')
                WITHIN GROUP (ORDER BY column_ordinal),
         @yaz = STRING_AGG(CONVERT(nvarchar(max), CONCAT(N'ISNULL(', CASE
                  WHEN tur IN ('float', 'real') THEN CONCAT(N'kontrol_motor.sayi_yaz(ROUND(', c, N', 6))')
                  WHEN tur IN ('decimal', 'numeric', 'money', 'smallmoney', 'bigint', 'int', 'smallint', 'tinyint', 'bit') THEN CONCAT(N'kontrol_motor.sayi_yaz(', c, N')')
                  WHEN tur IN ('date', 'datetime', 'datetime2', 'smalldatetime', 'datetimeoffset') THEN CONCAT(N'kontrol_motor.tarih_yaz(', c, N')')
                  WHEN tur = 'time' THEN CONCAT(N'CONVERT(nvarchar(8), ', c, N', 108)')
                  WHEN tur IN ('binary', 'varbinary', 'timestamp') THEN CONCAT(N'CONVERT(nvarchar(max), CONVERT(varbinary(max), ', c, N'), 1)')
                  WHEN tur IN ('char', 'nchar') THEN CONCAT(N'CONVERT(nvarchar(max), RTRIM(', c, N'))')
                  ELSE CONCAT(N'CASE WHEN DATALENGTH(', c, N') = 0 THEN N'''''''''''' ELSE LEFT(CONVERT(nvarchar(max), ', c, N'), 1000) END') END,
                N', N''(boş)'')')), N', N'' | '', ') WITHIN GROUP (ORDER BY column_ordinal)
  FROM  (SELECT *, CONCAT(N'c', column_ordinal) AS c, LEFT(system_type_name, CHARINDEX('(', system_type_name + '(') - 1) AS tur
         FROM   sys.dm_exec_describe_first_result_set(@sorgu, NULL, 0)
         WHERE  system_type_name IS NOT NULL AND is_hidden = 0) x;

  IF @sutun_sayisi = 0
  BEGIN                                     -- sorgu çalışmıyor: çalıştırıp SQL Server'ın kendi hatasını çıkar
    CREATE TABLE #yok (x int);
    INSERT INTO #yok EXEC (@sorgu);
    THROW 50001, N'Sorgu bir sonuç tablosu döndürmüyor.', 1;
  END;
  SET @komut = CONCAT(N'CREATE TABLE #x (n int IDENTITY, ', @kur, N'); INSERT INTO #x (', @adlar, N') EXEC (@sorgu);
    INSERT INTO #satir (kim, n, satir) SELECT TOP (5000) @kim, n, LEFT(CONCAT(N'''', ', @yaz, N'), 1300) FROM #x ORDER BY n;');
  EXEC sp_executesql @komut, N'@sorgu nvarchar(max), @kim nchar(1)', @sorgu, @kim;
END;
GO

-- #satir içindeki iki sonucu karşılaştırır (tekrar sayısı da sayılır)
CREATE OR ALTER PROCEDURE kontrol_motor.karsilastir @a nchar(1), @b nchar(1), @sirali bit, @tuttu bit OUTPUT,
  @eksik int = NULL OUTPUT, @fazla int = NULL OUTPUT, @ilk_eksik nvarchar(1300) = NULL OUTPUT, @ilk_fazla nvarchar(1300) = NULL OUTPUT AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @fark TABLE (kim nchar(1), n int, satir nvarchar(1300));
  INSERT INTO @fark
  SELECT x.kim, x.n, x.satir
  FROM  (SELECT kim, n, satir, ROW_NUMBER() OVER (PARTITION BY kim, satir ORDER BY n) AS kacinci FROM #satir WHERE kim IN (@a, @b)) x
  LEFT   JOIN (SELECT kim, satir, COUNT(*) AS adet FROM #satir WHERE kim IN (@a, @b) GROUP BY kim, satir) y ON y.satir = x.satir AND y.kim <> x.kim
  WHERE  x.kacinci > ISNULL(y.adet, 0);
  SELECT @eksik = ISNULL(SUM(IIF(kim = @b, 1, 0)), 0), @fazla = ISNULL(SUM(IIF(kim = @a, 1, 0)), 0) FROM @fark;
  SET @ilk_eksik = (SELECT TOP (1) satir FROM @fark WHERE kim = @b ORDER BY n);
  SET @ilk_fazla = (SELECT TOP (1) satir FROM @fark WHERE kim = @a ORDER BY n);
  SET @tuttu = IIF(@eksik + @fazla = 0, 1, 0);
  IF @tuttu = 1 AND @sirali = 1 AND EXISTS (SELECT 1 FROM #satir x JOIN #satir y ON y.n = x.n AND y.kim = @b WHERE x.kim = @a AND x.satir <> y.satir)
    SET @tuttu = 0;
END;
GO

------------------------------------------------------------ yazılış koşulları
-- Cevabın metni. Yorumlar ve baştaki CREATE ... AS atılır: "-- JOIN yok" yazan ceza yemesin,
-- "WITH ile başlasın" diyen koşul da sorgunun kendisine baksın.
CREATE OR ALTER FUNCTION kontrol_motor.cevap_metni(@nesne nvarchar(128)) RETURNS nvarchar(4000) AS
BEGIN
  DECLARE @m nvarchar(4000) = CONVERT(nvarchar(4000), OBJECT_DEFINITION(OBJECT_ID(@nesne)));
  SET @m = REGEXP_REPLACE(@m, N'/\*.*?\*/', N' ', 1, 0, 's');
  SET @m = REGEXP_REPLACE(@m, N'--[^\n]*', N' ');
  RETURN REGEXP_REPLACE(@m, N'^\s*CREATE\s+(OR\s+ALTER\s+)?(PROCEDURE|PROC|VIEW)\s+[^\s(]+\s*(\([^)]*\)\s*)?AS\s', N'', 1, 1, 'i');
END;
GO

------------------------------------------------------------ SORGU
-- Aynı sonucu veren bilinen bir yanlış varsa açıklaması
CREATE OR ALTER PROCEDURE kontrol_motor.neden @soru nvarchar(10), @sirali bit, @neden nvarchar(max) OUTPUT AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @sira int = 0, @sorgu nvarchar(max), @aciklama nvarchar(max), @tuttu bit;
  SET @neden = NULL;
  WHILE 1 = 1
  BEGIN
    SELECT TOP (1) @sira = sira, @sorgu = sorgu, @aciklama = aciklama FROM kontrol_yanlis WHERE soru = @soru AND sira > @sira ORDER BY sira;
    IF @@ROWCOUNT = 0 RETURN;
    SET @tuttu = 0;
    BEGIN TRY
      EXEC kontrol_motor.oku N'y', @sorgu;
      EXEC kontrol_motor.karsilastir N's', N'y', @sirali, @tuttu OUTPUT;
    END TRY
    BEGIN CATCH
      IF XACT_STATE() = -1 RETURN;          -- örnek yanlış sorgu çalışmadıysa atla
    END CATCH;
    IF @tuttu = 1
    BEGIN
      SET @neden = @aciklama;
      RETURN;
    END;
  END;
END;
GO

-- Tutmayan bir sonucu anlatır. @ek: karşılaştırma eklenen deneme satırlarıyla yapıldı
CREATE OR ALTER PROCEDURE kontrol_motor.farki_anlat @soru nvarchar(10), @sirali bit, @ek bit, @s_sutun nvarchar(max), @b_sutun nvarchar(max) AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @tuttu bit, @eksik int, @fazla int, @ilk_eksik nvarchar(1300), @ilk_fazla nvarchar(1300), @neden nvarchar(max), @sirada bit, @n int,
          @s_say int = (SELECT COUNT(*) FROM #satir WHERE kim = N's'), @b_say int = (SELECT COUNT(*) FROM #satir WHERE kim = N'b');
  EXEC kontrol_motor.karsilastir N's', N'b', 0, @tuttu OUTPUT, @eksik OUTPUT, @fazla OUTPUT, @ilk_eksik OUTPUT, @ilk_fazla OUTPUT;
  SET @sirada = IIF(@sirali = 1 AND @eksik + @fazla = 0, 1, 0);

  INSERT INTO #sonuc (durum, aciklama)
  SELECT CASE WHEN @ek = 1 THEN N'BU VERİDE DOĞRU, AMA' WHEN @sirada = 1 THEN N'AZ KALDI' ELSE N'HENÜZ DEĞİL' END,
         CASE WHEN @ek = 1 THEN CONCAT(N'Tablolardaki satırlarla sonuç tutuyor. Kontrol birkaç deneme satırı ekleyip sorgunu bir kere daha çalıştırdı, ',
                                       IIF(@sirada = 1, N'bu sefer sıralama ayrıldı.', N'bu sefer sonuç ayrıldı.'), N' Eklenen satırlar geri alındı.')
              WHEN @sirada = 1 THEN N'Satırların hepsi doğru, sıralaması farklı. ORDER BY kısmına bak.'
              WHEN @s_say <> @b_say THEN CONCAT(N'Satır sayısı farklı: sende ', @s_say, N', beklenen ', @b_say, N'.')
              ELSE CONCAT(N'Satır sayısı doğru (', @b_say, N'), ama ', @eksik, N' satırın içeriği farklı.') END;

  EXEC kontrol_motor.neden @soru, @sirada, @neden OUTPUT;
  IF @neden IS NOT NULL
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'NEDEN', @neden);
  ELSE IF @s_sutun <> @b_sutun AND NOT EXISTS (SELECT value FROM STRING_SPLIT(@b_sutun, N',') EXCEPT SELECT value FROM STRING_SPLIT(N' ' + @s_sutun, N',')
                                              EXCEPT SELECT LTRIM(value) FROM STRING_SPLIT(@s_sutun, N','))
  BEGIN
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'NEDEN', CONCAT(N'Sütunların sırası farklı. Beklenen sıra: ', @b_sutun));
    RETURN;
  END;
  IF @sirada = 1
  BEGIN
    IF @ek = 1
    BEGIN
      SELECT TOP (1) @n = x.n, @ilk_fazla = x.satir, @ilk_eksik = y.satir
      FROM   #satir x JOIN #satir y ON y.n = x.n AND y.kim = N'b' WHERE x.kim = N's' AND x.satir <> y.satir ORDER BY x.n;
      INSERT INTO #sonuc (durum, aciklama) VALUES (CONCAT(N'BEKLENEN ', @n, N'. SATIR'), @ilk_eksik), (CONCAT(N'SENDEKİ ', @n, N'. SATIR'), @ilk_fazla);
    END;
    RETURN;
  END;
  IF @eksik > 0 INSERT INTO #sonuc (durum, aciklama) VALUES (N'SENDE OLMAYAN SATIR', @ilk_eksik);
  IF @fazla > 0 INSERT INTO #sonuc (durum, aciklama) VALUES (N'SENDE FAZLA OLAN SATIR', @ilk_fazla);
END;
GO

-- Eldeki veride rastlantıyla tutan cevabı yakalar: tablolara sınırda duran, boş ya da tekrar eden
-- satırlar ekler, iki sorguyu yeniden karşılaştırır, sonra eklediği her şeyi geri alır.
-- Geri alırken #sonuc tablosuna yazılanlar da gider, bu yüzden sonuç önce bir değişkene alınır.
CREATE OR ALTER PROCEDURE kontrol_motor.ek_satirlarda @soru nvarchar(10), @sirali bit, @cozum nvarchar(max) AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @kendi bit = IIF(@@TRANCOUNT = 0, 1, 0), @sonuc nvarchar(max), @hata nvarchar(max), @komut nvarchar(max), @tuttu bit,
          @s_sutun nvarchar(max), @b_sutun nvarchar(max), @i int = 0;
  DECLARE @ekler TABLE (i int, komut nvarchar(max));
  INSERT INTO @ekler SELECT ROW_NUMBER() OVER (ORDER BY IIF(soru = N'*', 0, 1), sira), komut FROM kontrol_ek WHERE soru IN (N'*', @soru);
  IF @kendi = 1 BEGIN TRANSACTION ELSE SAVE TRANSACTION kontrol_ek;
  BEGIN TRY
    WHILE @i < (SELECT COUNT(*) FROM @ekler)
    BEGIN
      SET @i += 1;
      SET @komut = (SELECT komut FROM @ekler WHERE i = @i);
      EXEC (@komut);
    END;
    EXEC kontrol_motor.oku N'b', @cozum, @b_sutun OUTPUT;
    BEGIN TRY
      EXEC kontrol_motor.oku N's', N'EXEC cevap', @s_sutun OUTPUT;
    END TRY
    BEGIN CATCH
      SET @hata = ERROR_MESSAGE();
    END CATCH;
    IF @hata IS NULL
    BEGIN
      EXEC kontrol_motor.karsilastir N's', N'b', @sirali, @tuttu OUTPUT;
      IF @tuttu = 0 EXEC kontrol_motor.farki_anlat @soru, @sirali, 1, @s_sutun, @b_sutun;
    END;
    SET @sonuc = (SELECT durum, aciklama FROM #sonuc ORDER BY sira FOR JSON PATH);
  END TRY
  BEGIN CATCH
    SET @sonuc = NULL;                      -- tablolar değiştirilmiş olabilir: ikinci deneme yapılmaz
  END CATCH;
  IF @kendi = 1 OR XACT_STATE() = -1 ROLLBACK TRANSACTION ELSE ROLLBACK TRANSACTION kontrol_ek;
  IF @hata IS NOT NULL
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (N'BU VERİDE DOĞRU, AMA', N'Tablolardaki satırlarla sonuç tutuyor. Kontrol birkaç deneme satırı ekleyince sorgun hata verdi. Eklenen satırlar geri alındı.'),
           (N'SQL SERVER HATASI', @hata);
  ELSE IF @sonuc IS NOT NULL
    INSERT INTO #sonuc (durum, aciklama)
    SELECT JSON_VALUE(value, '$.durum'), JSON_VALUE(value, '$.aciklama') FROM OPENJSON(@sonuc) ORDER BY CONVERT(int, [key]);
END;
GO

CREATE OR ALTER PROCEDURE kontrol_motor.sorgu_denetle @soru nvarchar(10) AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @sirali bit, @cozum nvarchar(max), @ek bit, @surum nvarchar(60), @onceki nvarchar(10), @tuttu bit, @gecti bit = 0, @mesaj nvarchar(max),
          @s_sutun nvarchar(max), @b_sutun nvarchar(max), @s_kac int, @b_kac int, @n int;
  SELECT @sirali = sirali, @cozum = cozum, @ek = ek FROM kontrol_soru WHERE soru = @soru;

  -- cevap prosedürü en son ne zaman kuruldu? Her CREATE OR ALTER bu değeri değiştirir.
  SELECT @surum = CONCAT(object_id, N':', CONVERT(nvarchar(30), modify_date, 126)) FROM sys.procedures WHERE object_id = OBJECT_ID(N'cevap');
  IF @surum IS NULL
  BEGIN
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (N'CEVAP YOK', N'Önce sorgunu CREATE OR ALTER PROCEDURE cevap AS satırının altına yazıp çalıştır, sonra kontrol et.');
    RETURN;
  END;
  SELECT TOP (1) @onceki = soru FROM kontrol_gunluk WHERE surum = @surum AND gecti = 1 AND soru <> @soru ORDER BY zaman DESC;

  BEGIN TRY
    EXEC kontrol_motor.oku N's', N'EXEC cevap', @s_sutun OUTPUT, @s_kac OUTPUT;
  END TRY
  BEGIN CATCH
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'SQL SERVER HATASI', ERROR_MESSAGE());
    RETURN;
  END CATCH;
  EXEC kontrol_motor.oku N'b', @cozum, @b_sutun OUTPUT, @b_kac OUTPUT;
  EXEC kontrol_motor.karsilastir N's', N'b', @sirali, @tuttu OUTPUT;

  IF @onceki IS NOT NULL AND (@s_kac <> @b_kac OR @tuttu = 0)
  BEGIN
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (N'ESKİ CEVAP', CONCAT(N'cevap prosedüründe hâlâ ', @onceki, N' sorusunun cevabı duruyor. ', @soru,
                                  N' için yazdığın CREATE OR ALTER PROCEDURE komutunu çalıştır. Çalıştırdıysan ve hata verdiyse önce onu düzelt.'));
    RETURN;
  END;

  IF @s_kac <> @b_kac
  BEGIN
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'HENÜZ DEĞİL', CONCAT(N'Sütun sayısı farklı: sende ', @s_kac, N', beklenen ', @b_kac, N'.'));
    EXEC kontrol_motor.neden @soru, 0, @mesaj OUTPUT;
    IF @mesaj IS NOT NULL INSERT INTO #sonuc (durum, aciklama) VALUES (N'NEDEN', @mesaj);
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'BEKLENEN SÜTUNLAR', @b_sutun);
  END
  ELSE IF @tuttu = 0
    EXEC kontrol_motor.farki_anlat @soru, @sirali, 0, @s_sutun, @b_sutun;
  ELSE
  BEGIN
    SELECT TOP (1) @mesaj = mesaj FROM kontrol_sart
    WHERE  soru = @soru AND gerekli <> CASE WHEN REGEXP_LIKE(kontrol_motor.cevap_metni(N'cevap'), desen, 'i') THEN 1 ELSE 0 END ORDER BY sira;
    SET @n = (SELECT COUNT(*) FROM #satir WHERE kim = N's');
    IF @mesaj IS NOT NULL
      INSERT INTO #sonuc (durum, aciklama) VALUES (N'SONUÇ DOĞRU, AMA', @mesaj);
    ELSE IF @ek = 1
      EXEC kontrol_motor.ek_satirlarda @soru, @sirali, @cozum;
    IF NOT EXISTS (SELECT 1 FROM #sonuc)
    BEGIN
      SET @gecti = 1;
      INSERT INTO #sonuc (durum, aciklama) VALUES (N'DOĞRU', IIF(@n = 1, N'Tek satırlık sonuç tutuyor.', CONCAT(@n, N' satırın hepsi tutuyor.')));
    END;
  END;
  INSERT INTO kontrol_gunluk (soru, gecti, surum) VALUES (@soru, @gecti, @surum);
END;
GO

------------------------------------------------------------ NESNE, VERI
CREATE OR ALTER PROCEDURE kontrol_motor.test_denetle @soru nvarchar(10) AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @nesne nvarchar(128), @testler nvarchar(max), @ayrac nvarchar(5) = NCHAR(10) + N'---' + NCHAR(10), @blok nvarchar(max), @son int, @ad sysname,
          @kendi bit = IIF(@@TRANCOUNT = 0, 1, 0), @tamam int, @kalan int, @gecti bit = 0, @mesaj nvarchar(4000), @i int = 0, @anahtar nvarchar(128);
  SELECT @nesne = nesne, @testler = testler + @ayrac FROM kontrol_soru WHERE soru = @soru;

  IF @nesne IS NOT NULL AND OBJECT_ID(@nesne) IS NULL
  BEGIN
    SELECT TOP (1) @ad = name FROM sys.objects WHERE name COLLATE Latin1_General_CI_AI = @nesne COLLATE Latin1_General_CI_AI;
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (N'BULUNAMADI', IIF(@ad IS NULL, @nesne + N' adında bir nesne yok. Önce onu oluşturan komutu çalıştır, adını da kontrol et.',
                               CONCAT(N'Adını ', @ad, N' diye yazmışsın. Bu veritabanı Türkçe alfabeyle çalışıyor, I ile i ayrı harf. Adı küçük harfle yaz: ', @nesne)));
    RETURN;
  END;

  EXEC sp_set_session_context N'kontrol_tamam', 0;
  EXEC sp_set_session_context N'kontrol_kalan', 0;
  IF @kendi = 1 BEGIN TRANSACTION ELSE SAVE TRANSACTION kontrol_test;      -- testlerin değiştirdiği her şey geri alınır
  WHILE LEN(@testler) > 0
  BEGIN
    SET @son = CHARINDEX(@ayrac, @testler);
    SET @blok = N'DECLARE @a sql_variant, @b sql_variant, @d bit; ' + LEFT(@testler, @son - 1);
    SET @testler = SUBSTRING(@testler, @son + 5, 2147483647);
    SAVE TRANSACTION kontrol_blok;
    BEGIN TRY
      EXEC (@blok);
    END TRY
    BEGIN CATCH
      SET @mesaj = N'Test çalışırken hata çıktı: ' + ERROR_MESSAGE();
      EXEC kontrol_motor.isle 0, @mesaj;
      IF XACT_STATE() = -1
      BEGIN
        ROLLBACK TRANSACTION;
        BEGIN TRANSACTION;
        SAVE TRANSACTION kontrol_blok;
        SET @kendi = 1;
      END;
    END CATCH;
    ROLLBACK TRANSACTION kontrol_blok;       -- her test bloğu tabloyu baştaki haliyle görür
  END;
  IF @kendi = 1 ROLLBACK TRANSACTION ELSE ROLLBACK TRANSACTION kontrol_test;

  SELECT @tamam = CONVERT(int, SESSION_CONTEXT(N'kontrol_tamam')), @kalan = CONVERT(int, SESSION_CONTEXT(N'kontrol_kalan')), @mesaj = NULL;
  IF @kalan = 0 AND @tamam > 0
  BEGIN
    SELECT TOP (1) @mesaj = mesaj FROM kontrol_sart
    WHERE  soru = @soru AND gerekli <> CASE WHEN REGEXP_LIKE(kontrol_motor.cevap_metni(@nesne), desen, 'i') THEN 1 ELSE 0 END ORDER BY sira;
    SET @gecti = IIF(@mesaj IS NULL, 1, 0);
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (IIF(@gecti = 1, N'DOĞRU', N'SONUÇ DOĞRU, AMA'), IIF(@gecti = 1, CONCAT(@tamam, N' testin hepsi geçti.'), @mesaj));
  END
  ELSE
  BEGIN
    INSERT INTO #sonuc (durum, aciklama) VALUES (N'HENÜZ DEĞİL', CONCAT(@kalan + @tamam, N' testten ', @tamam, N' tanesi geçti.'));
    WHILE @i < @kalan AND @i < 5
    BEGIN
      SET @i += 1;
      SET @anahtar = CONCAT(N'kontrol_kalan_', @i);
      INSERT INTO #sonuc (durum, aciklama) VALUES (N'TUTMAYAN TEST', CONVERT(nvarchar(4000), SESSION_CONTEXT(@anahtar)));
    END;
  END;
  INSERT INTO kontrol_gunluk (soru, gecti) VALUES (@soru, @gecti);
END;
GO

------------------------------------------------------------ giriş
CREATE OR ALTER PROCEDURE kontrol @soru nvarchar(20) AS
BEGIN
  SET NOCOUNT ON;
  SET XACT_ABORT OFF;
  DECLARE @acik int = @@TRANCOUNT, @tur nvarchar(10);
  SET IMPLICIT_TRANSACTIONS OFF;
  EXEC sp_set_session_context N'kontrol_acik', @acik;      -- sorulardan biri açık kalmış transaction arar
  CREATE TABLE #sonuc (sira int IDENTITY, durum nvarchar(60) COLLATE DATABASE_DEFAULT, aciklama nvarchar(max) COLLATE DATABASE_DEFAULT);
  CREATE TABLE #satir (kim nchar(1) COLLATE Latin1_General_100_BIN2, n int, satir nvarchar(1300) COLLATE Latin1_General_100_BIN2);
  SET @soru = TRIM(@soru);
  SET @tur = (SELECT tur FROM kontrol_soru WHERE soru = @soru);
  IF @tur IS NULL
    INSERT INTO #sonuc (durum, aciklama)
    VALUES (N'SORU YOK', CONCAT(N'"', @soru, N'" numaralı soru bulunamadı. Numarayı tırnak içinde, bölüm.soru biçiminde yaz, örneğin ''11.2''.'));
  ELSE IF @tur = N'SORGU'
    EXEC kontrol_motor.sorgu_denetle @soru;
  ELSE
    EXEC kontrol_motor.test_denetle @soru;
  SELECT durum, CONVERT(nvarchar(4000), aciklama) AS aciklama FROM #sonuc ORDER BY sira;
END;
GO

CREATE OR ALTER VIEW ilerleme AS
SELECT q.bolum,
       COUNT(*)       AS soru_sayisi,
       SUM(IIF(g.soru IS NULL, 0, 1)) AS cozulen,
       STRING_AGG(IIF(g.soru IS NULL, q.soru, NULL), N', ') WITHIN GROUP (ORDER BY CONVERT(int, PARSENAME(q.soru, 1))) AS kalan
FROM   kontrol_soru q
LEFT   JOIN (SELECT DISTINCT soru FROM kontrol_gunluk WHERE gecti = 1) g ON g.soru = q.soru
GROUP  BY q.bolum;
GO
GO

-- Kontrolün ikinci denemede ekleyip geri aldığı satırlar
INSERT INTO kontrol_ek VALUES
  (N'*', 1, N'-- Deneme satırları: kontrol, tutan bir cevabı bir de bunlar tablolardayken çalıştırır, sonra hepsini geri alır.
-- Amaç rastlantıyla tutan cevabı yakalamak: tam sınırda duran sayılar, gece yarısına denk gelen tarihler,
-- hiç kaydı olmayan şube ve müşteri, sıfır prim, aynı adda iki kişi, geçen yılın aynı ayı gibi.
-- En büyük, en yeni gibi uçlarda eşitlik yoktur; eşitliğin sorulduğu alıştırma kendi satırını "ek:" ile yazar.
INSERT INTO sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id) VALUES
  (91, ''Meram'', ''Konya'', ''İç Anadolu'', ''2021-06-07'', 3),
  (92, ''Bornova'', ''İzmir'', ''Ege'', ''2022-01-01'', 2)'),
  (N'*', 2, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, prim, ise_giris, ayrilis) VALUES
  (901, ''Ceren'', ''Er'', ''Kurye'', 92, 107, 50000, NULL, ''2022-01-01'', NULL),
  (902, ''Murat'', ''Bal'', ''Gişe Görevlisi'', 92, 107, 45000, 0, ''2026-01-01'', NULL),
  (903, ''Nur'', ''Çam'', ''Kurye'', 92, 107, 52000, 5000, ''2019-12-31'', ''2025-12-31''),
  (904, ''Deniz'', ''Kır'', ''Kurye'', 4, 105, 48000, 0, ''2025-12-31'', NULL)'),
  (N'*', 3, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, eposta, kayit_tarihi) VALUES
  (901, ''Burak Keskin'', ''BIREYSEL'', ''Konya'', ''0533 000 09 01'', NULL, ''2026-01-01''),
  (902, ''%50 İndirim Market'', ''KURUMSAL'', ''Konya'', NULL, ''yuzde50@market.example'', ''2025-12-31''),
  (903, ''leylek optik'', ''KURUMSAL'', ''Rize'', ''0464 000 09 03'', NULL, ''2021-01-01'')'),
  (N'*', 4, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, kurye_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, teslim_tarihi, ucret) VALUES
  (9001, ''LK2690001'', 901, ''Umay Çelik'', 4, 92, 901, ''STANDART'', 10, 10, ''TESLIM'', ''2025-12-31 23:50:00'', ''2026-01-03'', ''2026-01-03 00:00:00'', 140),
  (9002, ''LK2690002'', 901, ''Taner Koç'', 92, 4, 904, ''HIZLI'', 5, 5, ''TESLIM'', ''2026-02-01 00:00:00'', ''2026-02-02'', ''2026-02-02 09:00:00'', 200),
  (9003, ''LK2690003'', 902, ''Ege Taş'', 92, 6, 901, ''STANDART'', 30, 30, ''IADE'', ''2026-01-31 23:59:00'', ''2026-02-03'', NULL, 210),
  (9004, ''LK2690004'', 4, ''Gani Soy'', 7, 92, NULL, ''HIZLI'', 6, 6, ''KABUL'', ''2026-03-01 00:00:00'', ''2026-03-26'', NULL, 300),
  (9005, ''LK2690005'', 6, ''Ege Taş'', 92, 92, 904, ''AYNI_GUN'', 15, 15, ''TESLIM'', ''2025-03-15 10:00:00'', ''2025-03-15'', ''2025-03-16 08:00:00'', 320),
  (9006, ''LK2690006'', 902, ''umay çelik'', 4, 9, NULL, ''STANDART'', 0.5, 0, ''YOLDA'', ''2026-03-25 23:30:00'', ''2026-03-28'', NULL, 95)'),
  (N'*', 5, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES
  (9001, 9001, 4, ''KABUL'', ''2025-12-31 23:50:00''),
  (9002, 9001, 92, ''TESLIM'', ''2026-01-03 00:00:00''),
  (9003, 9002, 92, ''KABUL'', ''2026-02-01 00:00:00''),
  (9004, 9002, 4, ''VARIS'', ''2026-02-01 08:00:00''),
  (9005, 9002, 4, ''DAGITIM'', ''2026-02-02 08:00:00''),
  (9006, 9002, 4, ''TESLIM'', ''2026-02-02 09:00:00''),
  (9007, 9003, 92, ''KABUL'', ''2026-01-31 23:59:00''),
  (9008, 9006, 4, ''KABUL'', ''2026-03-25 23:30:00''),
  (9009, 9006, 2, ''AKTARMA'', ''2026-03-26 00:00:00'')'),
  (N'*', 6, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES
  (9001, 9001, ''HAVALE'', 140, ''2026-01-01 00:00:00''),
  (9002, 9002, ''KART'', 100, ''2026-02-01 00:00:00''),
  (9003, 9002, ''HAVALE'', 100, ''2026-02-28 23:59:00''),
  (9004, 9005, ''NAKIT'', 100, ''2025-03-15 10:00:00'')'),
  (N'*', 7, N'INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis, kapanis, puan) VALUES
  (9001, 9001, ''Gecikme'', ''2026-01-03'', ''2026-01-03'', 3),
  (9002, 9001, ''Hasar'', ''2026-01-04'', NULL, NULL),
  (9003, 9003, ''Hasar'', ''2026-02-03'', ''2026-02-10'', 1)');

-- 0. bölüm
INSERT INTO kontrol_soru VALUES
  (N'0.1', 0, N'İlk kontrol', N'SORGU', 0, N'SELECT COUNT(*) AS adet
FROM   gonderi', NULL, NULL, 1);
INSERT INTO kontrol_yanlis VALUES
  (N'0.1', 1, N'SELECT * FROM gonderi', N'Bu, kargoların kendisi. Kaç tane oldukları isteniyor, COUNT(*) yaz.');

-- 1. bölüm
INSERT INTO kontrol_soru VALUES
  (N'1.1', 1, N'Tabloyu tanı', N'SORGU', 0, N'SELECT * FROM musteri', NULL, NULL, 1),
  (N'1.2', 1, N'Bir kargonun ödemesi', N'SORGU', 0, N'SELECT * FROM odeme WHERE gonderi_id = 1006', NULL, NULL, 1);
INSERT INTO kontrol_yanlis VALUES
  (N'1.1', 1, N'SELECT COUNT(*) FROM musteri', N'Bu, satırların sayısı. Satırların kendisi isteniyor, COUNT(*) yerine * yaz.'),
  (N'1.2', 1, N'SELECT * FROM odeme', N'Bütün ödemeler gelmiş. Sadece 1006 numaralı kargonunkiler isteniyor, WHERE ile süz.'),
  (N'1.2', 2, N'SELECT * FROM odeme WHERE odeme_id = 6', N'odeme_id ödemenin kendi numarası. Kargonun numarası gonderi_id sütununda.');

-- 2. bölüm
INSERT INTO kontrol_soru VALUES
  (N'2.1', 2, N'Şube tabelaları', N'SORGU', 0, N'SELECT ad + '' ('' + sehir + '')'' AS tabela
FROM   sube', NULL, NULL, 1),
  (N'2.2', 2, N'Zam hesabı', N'SORGU', 0, N'SELECT ad, soyad, maas, maas * 1.12 AS yeni_maas
FROM   calisan
WHERE  gorev = ''Kurye''', NULL, NULL, 1),
  (N'2.3', 2, N'Hangi yollar kullanılıyor?', N'SORGU', 0, N'SELECT DISTINCT cikis_sube_id, varis_sube_id
FROM   gonderi', NULL, NULL, 1),
  (N'2.4', 2, N'Kilo başına ücret', N'SORGU', 0, N'SELECT gonderi_id, ROUND(ucret / agirlik, 2) AS kilo_basi
FROM   gonderi
WHERE  desi > 30', NULL, NULL, 1),
  (N'2.5', 2, N'Kolinin ne kadarı?', N'SORGU', 0, N'SELECT gonderi_id, desi, ROUND(desi / 35.0, 2) AS koli_orani
FROM   gonderi', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'2.4', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 7, 31, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 340)');
INSERT INTO kontrol_yanlis VALUES
  (N'2.1', 1, N'SELECT ad + ''('' + sehir + '')'' AS tabela FROM sube', N'Adla parantez arasında bir boşluk olmalı.'),
  (N'2.2', 1, N'SELECT ad, soyad, maas, maas * 0.12 AS yeni_maas FROM calisan WHERE gorev = ''Kurye''', N'Bu sadece zam tutarı. Yeni maaş için eskisini de eklemen gerekir.'),
  (N'2.2', 2, N'SELECT ad, soyad, maas, maas * 1.12 AS yeni_maas FROM calisan', N'Bütün çalışanlar gelmiş, soru sadece kuryeleri istiyor.'),
  (N'2.3', 1, N'SELECT cikis_sube_id, varis_sube_id FROM gonderi', N'Aynı yol birden çok kere gelmiş.'),
  (N'2.4', 1, N'SELECT gonderi_id, ucret / agirlik AS kilo_basi FROM gonderi WHERE desi > 30', N'Yuvarlama yok. İki basamak için ROUND(..., 2) yaz.'),
  (N'2.4', 2, N'SELECT gonderi_id, ROUND(ucret / desi, 2) AS kilo_basi FROM gonderi WHERE desi > 30', N'Ücreti desiye bölmüşsün, soru ağırlığı istiyor.'),
  (N'2.4', 3, N'SELECT gonderi_id, ROUND(ucret / agirlik, 2) AS kilo_basi FROM gonderi WHERE desi >= 30', N'Desisi tam 30 olanlar da gelmiş. "30''dan büyük" 30''u içermez, > yaz.'),
  (N'2.5', 1, N'SELECT gonderi_id, desi, ROUND(desi / 35, 2) AS koli_orani FROM gonderi', N'Oranların hepsi tam sayı çıkmış. İki tam sayıyı bölünce SQL Server küsuratı atar, taraflardan birini küsuratlı yaz: 35.0.'),
  (N'2.5', 2, N'SELECT gonderi_id, desi, desi / 35.0 AS koli_orani FROM gonderi', N'Yuvarlama yok. İki basamak için ROUND(..., 2) yaz.');

-- 3. bölüm
INSERT INTO kontrol_soru VALUES
  (N'3.1', 3, N'Hafif ve pahalı', N'SORGU', 0, N'SELECT takip_no, hizmet, desi, ucret
FROM   gonderi
WHERE  desi <= 5
AND    ucret > 200', NULL, NULL, 1),
  (N'3.2', 3, N'Ocak ayının kargoları', N'SORGU', 0, N'SELECT gonderi_id, kabul_tarihi
FROM   gonderi
WHERE  kabul_tarihi >= ''2026-01-01''
AND    kabul_tarihi <  ''2026-02-01''', NULL, NULL, 1),
  (N'3.3', 3, N'Parantez şart', N'SORGU', 0, N'SELECT gonderi_id, cikis_sube_id, varis_sube_id, durum
FROM   gonderi
WHERE  (cikis_sube_id = 9 OR varis_sube_id = 9)
AND    durum <> ''TESLIM''', NULL, NULL, 1),
  (N'3.4', 3, N'İki ayrı grup', N'SORGU', 0, N'SELECT gonderi_id, hizmet, desi, durum
FROM   gonderi
WHERE  (hizmet = ''AYNI_GUN'' AND ucret > 300)
OR     (hizmet = ''STANDART'' AND desi > 30)', NULL, NULL, 1),
  (N'3.5', 3, N'Adında ara', N'SORGU', 0, N'SELECT ad, sehir
FROM   musteri
WHERE  tip = ''BIREYSEL''
AND    ad LIKE ''%an%''', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'3.1', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 5, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 250)'),
  (N'3.1', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 4, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 200.5)'),
  (N'3.2', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-01-01'', ''2026-01-04'', 140)'),
  (N'3.2', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2025-01-15 10:00:00'', ''2025-01-18'', 140)'),
  (N'3.4', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''AYNI_GUN'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 300)'),
  (N'3.4', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''AYNI_GUN'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 301)'),
  (N'3.4', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 4, 6, ''STANDART'', 10, 31, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'3.5', 1, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (951, ''Anıl Tezcan'', ''BIREYSEL'', ''Van'', ''0533 000 95 01'', ''2023-05-08'')'),
  (N'3.5', 2, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (952, ''Anıl Kurt'', ''BIREYSEL'', ''Van'', ''0533 000 95 02'', ''2023-05-08'')');
INSERT INTO kontrol_yanlis VALUES
  (N'3.1', 1, N'SELECT takip_no, hizmet, desi, ucret FROM gonderi WHERE desi <= 5 OR ucret > 200', N'OR kullanmışsın: hafif olanların hepsi ile pahalı olanların hepsi gelmiş. İkisi birden isteniyor, AND yaz.'),
  (N'3.1', 2, N'SELECT takip_no, hizmet, desi, ucret FROM gonderi WHERE desi < 5 AND ucret > 200', N'Desisi tam 5 olanlar eksik. "En çok 5" 5''i de içerir, <= yaz.'),
  (N'3.1', 3, N'SELECT takip_no, hizmet, desi, ucret FROM gonderi WHERE desi <= 5 AND ucret >= 200', N'Ücreti tam 200 olanlar da gelmiş. "200''den fazla" 200''ü içermez, > yaz.'),
  (N'3.2', 1, N'SELECT gonderi_id, kabul_tarihi FROM gonderi WHERE kabul_tarihi BETWEEN ''2026-01-01'' AND ''2026-01-31''', N'31 Ocak gününün kargoları eksik. ''2026-01-31'' o günün gece yarısıdır, gündüz kabul edilenler ondan sonradır.'),
  (N'3.2', 2, N'SELECT gonderi_id, kabul_tarihi FROM gonderi WHERE kabul_tarihi BETWEEN ''2026-01-01'' AND ''2026-02-01''', N'1 Şubat''ın gece yarısında kabul edilen kargo da gelmiş. Üst sınır dışarıda kalmalı, < yaz.'),
  (N'3.2', 3, N'SELECT gonderi_id, kabul_tarihi FROM gonderi WHERE MONTH(kabul_tarihi) = 1', N'2026 dışındaki Ocak ayları da gelir. Yılı da süzmelisin.'),
  (N'3.3', 1, N'SELECT gonderi_id, cikis_sube_id, varis_sube_id, durum FROM gonderi WHERE cikis_sube_id = 9 OR varis_sube_id = 9 AND durum <> ''TESLIM''', N'Teslim edilmiş kargolar da gelmiş. AND, OR''dan önce çalışır; OR''lu kısmı paranteze al.'),
  (N'3.3', 2, N'SELECT gonderi_id, cikis_sube_id, varis_sube_id, durum FROM gonderi WHERE cikis_sube_id = 9 AND durum <> ''TESLIM''', N'Sadece çıkışı 9 olanlara bakmışsın, varışı 9 olanlar eksik.'),
  (N'3.4', 1, N'SELECT gonderi_id, hizmet, desi, durum FROM gonderi WHERE (hizmet = ''AYNI_GUN'' AND ucret > 300) AND (hizmet = ''STANDART'' AND desi > 30)', N'Hiç satır gelmez, çünkü bir kargo aynı anda iki hizmette olamaz. Grupların arasında OR olmalı.'),
  (N'3.4', 2, N'SELECT gonderi_id, hizmet, desi, durum FROM gonderi WHERE (hizmet = ''AYNI_GUN'' AND ucret >= 300) OR (hizmet = ''STANDART'' AND desi >= 30)', N'Ücreti tam 300 ya da desisi tam 30 olanlar da gelmiş. İkisi de sınırı içermiyor, > yaz.'),
  (N'3.5', 1, N'SELECT ad, sehir FROM musteri WHERE ad LIKE ''%an%''', N'Kurumsal müşteriler de gelmiş.'),
  (N'3.5', 2, N'SELECT ad, sehir FROM musteri WHERE tip = ''BIREYSEL'' AND ad LIKE ''an%''', N'Yalnızca An ile başlayanlar gelmiş. Ortada ve sonda da ara, öne de % koy.');

-- 4. bölüm
INSERT INTO kontrol_soru VALUES
  (N'4.1', 4, N'Kuryesi atanmamış kargolar', N'SORGU', 0, N'SELECT gonderi_id, durum, kabul_tarihi
FROM   gonderi
WHERE  kurye_id IS NULL', NULL, NULL, 1),
  (N'4.2', 4, N'Kimin primi eksik?', N'SORGU', 0, N'SELECT ad, maas, prim, maas + COALESCE(prim, 0) AS toplam
FROM   calisan
WHERE  gorev = ''Kurye''', NULL, NULL, 1),
  (N'4.3', 4, N'5 puan almayanlar', N'SORGU', 0, N'SELECT sikayet_id, konu, puan
FROM   sikayet
WHERE  puan <> 5
OR     puan IS NULL', NULL, NULL, 1),
  (N'4.4', 4, N'Kargo nerede?', N'SORGU', 0, N'SELECT gonderi_id,
       CASE WHEN teslim_tarihi IS NULL THEN ''teslim edilmedi'' ELSE ''teslim edildi'' END AS teslim_durumu
FROM   gonderi
WHERE  gonderi_id >= 1045', NULL, NULL, 1),
  (N'4.5', 4, N'Ulaşım satırı', N'SORGU', 0, N'SELECT ad, CONCAT_WS('' / '', telefon, eposta) AS ulasim
FROM   musteri', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'4.5', 1, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi, eposta) VALUES (951, ''Deneme 1'', ''BIREYSEL'', ''Konya'', ''0532 000 00 00'', ''2023-05-08'', NULL)'),
  (N'4.5', 2, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi, eposta) VALUES (952, ''Deneme 2'', ''BIREYSEL'', ''Konya'', NULL, ''2023-05-08'', ''a@ornek.com'')');
INSERT INTO kontrol_yanlis VALUES
  (N'4.1', 1, N'SELECT gonderi_id, durum, kabul_tarihi FROM gonderi WHERE kurye_id IS NOT NULL', N'Bu, kuryesi olanları getirir.'),
  (N'4.2', 1, N'SELECT ad, maas, prim, maas + prim AS toplam FROM calisan WHERE gorev = ''Kurye''', N'Primi boş olanların toplamı da boş kalmış.'),
  (N'4.2', 2, N'SELECT ad, maas, prim, maas + prim AS toplam FROM calisan WHERE gorev = ''Kurye'' AND prim IS NOT NULL', N'Primi boş olan iki kurye listeden düşmüş, soru bütün kuryeleri istiyor.'),
  (N'4.3', 1, N'SELECT sikayet_id, konu, puan FROM sikayet WHERE puan <> 5', N'Puanı boş olan şikâyetler eksik. puan <> 5 onlar için "bilinmiyor" sonucunu verir.'),
  (N'4.4', 1, N'SELECT gonderi_id, CASE WHEN teslim_tarihi IS NULL THEN ''teslim edildi'' ELSE ''teslim edilmedi'' END AS teslim_durumu FROM gonderi WHERE gonderi_id >= 1045', N'Dolu ile boşun yazısı yer değiştirmiş. IS NULL boş olanı yakalar, ELSE dolu olanı.'),
  (N'4.5', 1, N'SELECT ad, telefon + '' / '' + eposta AS ulasim FROM musteri', N'Telefonu ya da e-postası boş olan müşterilerde satırın tamamı boş kalmış. + bir parça boşsa sonucu da boş yapar.'),
  (N'4.5', 2, N'SELECT ad, CONCAT(telefon, '' / '', eposta) AS ulasim FROM musteri', N'Biri boş olunca ayraç tek başına kalmış.');

-- 5. bölüm
INSERT INTO kontrol_soru VALUES
  (N'5.1', 5, N'En yeni müşteriler', N'SORGU', 1, N'SELECT TOP (5) ad, kayit_tarihi
FROM   musteri
ORDER  BY kayit_tarihi DESC', NULL, NULL, 1),
  (N'5.2', 5, N'Prim sıralaması', N'SORGU', 1, N'SELECT ad, prim
FROM   calisan
WHERE  gorev = ''Kurye''
ORDER  BY CASE WHEN prim IS NULL THEN 1 ELSE 0 END, prim, ad', NULL, NULL, 1),
  (N'5.3', 5, N'İkinci sayfa', N'SORGU', 1, N'SELECT sikayet_id, konu, acilis
FROM   sikayet
ORDER  BY acilis DESC, sikayet_id DESC
OFFSET 4 ROWS FETCH NEXT 4 ROWS ONLY', NULL, NULL, 1),
  (N'5.4', 5, N'Eşitleri de al', N'SORGU', 0, N'SELECT TOP (3) WITH TIES gonderi_id, desi
FROM   gonderi
ORDER  BY desi DESC', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'5.2', 1, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris, prim) VALUES (951, ''Ali'', ''Kişi 1'', ''Kurye'', 4, 105, 51000, ''2023-05-08'', 5000)'),
  (N'5.2', 2, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris, prim) VALUES (952, ''Zeki'', ''Kişi 2'', ''Kurye'', 4, 105, 51000, ''2023-05-08'', 5000)'),
  (N'5.3', 1, N'INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis) VALUES (9510, 1002, ''Gecikme'', ''2026-02-08'')'),
  (N'5.3', 2, N'INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis) VALUES (9511, 1002, ''Gecikme'', ''2026-02-08'')'),
  (N'5.4', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 90, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'5.4', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 88, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'5.4', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 4, 6, ''STANDART'', 10, 85, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'5.4', 4, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9504, ''LK26954'', 4, ''Deneme 4'', 4, 6, ''STANDART'', 10, 85, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'5.4', 5, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9505, ''LK26955'', 4, ''Deneme 5'', 4, 6, ''STANDART'', 10, 80, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)');
INSERT INTO kontrol_yanlis VALUES
  (N'5.1', 1, N'SELECT TOP (5) ad, kayit_tarihi FROM musteri ORDER BY kayit_tarihi', N'En eskiler gelmiş. Yeniden eskiye için DESC gerekir.'),
  (N'5.2', 1, N'SELECT ad, prim FROM calisan WHERE gorev = ''Kurye'' ORDER BY prim, ad', N'Primi boş olanlar en başta. SQL Server boşu en küçük sayar, önce boş olup olmadığına göre sırala.'),
  (N'5.2', 2, N'SELECT ad, prim FROM calisan WHERE gorev = ''Kurye'' ORDER BY prim DESC, ad', N'Primi çok olan başa gelmiş, azdan çoğa isteniyordu.'),
  (N'5.3', 1, N'SELECT TOP (4) sikayet_id, konu, acilis FROM sikayet ORDER BY acilis DESC, sikayet_id DESC', N'Bu ilk sayfa. İlk 4 satırı atlaman gerekiyor.'),
  (N'5.3', 2, N'SELECT sikayet_id, konu, acilis FROM sikayet ORDER BY acilis DESC, sikayet_id OFFSET 4 ROWS FETCH NEXT 4 ROWS ONLY', N'Aynı gün açılanlarda küçük numara önce gelmiş. sikayet_id için de DESC yaz.'),
  (N'5.4', 1, N'SELECT TOP (3) gonderi_id, desi FROM gonderi ORDER BY desi DESC, gonderi_id', N'Tam üç satır gelmiş, ama üçüncüyle eşit bir kargo dışarıda kalmış.');

-- 6. bölüm
INSERT INTO kontrol_soru VALUES
  (N'6.1', 6, N'Baş harfler', N'SORGU', 0, N'SELECT SUBSTRING(ad, 1, 1) + ''. '' + soyad AS kisa_ad
FROM   calisan
WHERE  gorev = ''Şube Müdürü''', NULL, NULL, 1),
  (N'6.2', 6, N'E-posta kullanıcı adı', N'SORGU', 0, N'SELECT ad, SUBSTRING(eposta, 1, CHARINDEX(''@'', eposta) - 1) AS kullanici
FROM   musteri
WHERE  eposta IS NOT NULL', NULL, NULL, 1),
  (N'6.3', 6, N'Dört haneli şube kodu', N'SORGU', 0, N'SELECT ad, ''S'' + RIGHT(''000'' + CAST(sube_id AS nvarchar(10)), 3) AS kod
FROM   sube', NULL, NULL, 1),
  (N'6.4', 6, N'Bozuk e-postalar', N'SORGU', 0, N'SELECT ad, eposta
FROM   musteri
WHERE  eposta IS NOT NULL
AND    CHARINDEX(''.'', eposta, CHARINDEX(''@'', eposta)) = 0', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'6.3', 1, N'INSERT INTO sube (sube_id, ad, sehir, bolge, acilis) VALUES (104, ''Deneme 1'', ''Konya'', ''İç Anadolu'', ''2021-06-07'')'),
  (N'6.3', 2, N'INSERT INTO sube (sube_id, ad, sehir, bolge, acilis) VALUES (100, ''Deneme 2'', ''Konya'', ''İç Anadolu'', ''2021-06-07'')'),
  (N'6.4', 1, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi, eposta) VALUES (951, ''Deneme 1'', ''BIREYSEL'', ''Konya'', ''0533 000 95 01'', ''2023-05-08'', ''ad.soyad@posta'')');
INSERT INTO kontrol_yanlis VALUES
  (N'6.1', 1, N'SELECT ad + ''. '' + soyad AS kisa_ad FROM calisan WHERE gorev = ''Şube Müdürü''', N'Adın tamamı gelmiş, sadece ilk harfi gerekiyor.'),
  (N'6.1', 2, N'SELECT SUBSTRING(ad, 1, 1) + ''.'' + soyad AS kisa_ad FROM calisan WHERE gorev = ''Şube Müdürü''', N'Noktadan sonra bir boşluk olmalı.'),
  (N'6.2', 1, N'SELECT ad, SUBSTRING(eposta, 1, CHARINDEX(''@'', eposta)) AS kullanici FROM musteri WHERE eposta IS NOT NULL', N'@ işareti de gelmiş. Uzunluğu bir azalt.'),
  (N'6.2', 2, N'SELECT ad, SUBSTRING(eposta, CHARINDEX(''@'', eposta) + 1, 100) AS kullanici FROM musteri WHERE eposta IS NOT NULL', N'Bu, @''ten sonrası. Öncesi isteniyor.'),
  (N'6.2', 3, N'SELECT ad, SUBSTRING(eposta, 1, CHARINDEX(''@'', eposta) - 1) AS kullanici FROM musteri', N'E-postası olmayanlar da gelmiş.'),
  (N'6.3', 1, N'SELECT ad, CONCAT(''S'', sube_id) AS kod FROM sube', N'Sayılar üç haneye tamamlanmamış.'),
  (N'6.3', 2, N'SELECT ad, CONCAT(''S00'', sube_id) AS kod FROM sube', N'Başa hep iki sıfır koymuşsun. Numarası iki haneli olan şubelerin kodu bir hane uzun oluyor.'),
  (N'6.4', 1, N'SELECT ad, eposta FROM musteri WHERE eposta IS NULL', N'E-postası boş olanlar gelmiş, soru dolu olanları istiyor.'),
  (N'6.4', 2, N'SELECT ad, eposta FROM musteri WHERE eposta IS NOT NULL AND CHARINDEX(''.'', eposta) = 0', N'@''ten önce nokta geçen bozuk adres kaçmış. Yalnızca @''ten sonrasında ara.');

-- 7. bölüm
INSERT INTO kontrol_soru VALUES
  (N'7.1', 7, N'Mart ayının teslimleri', N'SORGU', 0, N'SELECT gonderi_id, teslim_tarihi
FROM   gonderi
WHERE  teslim_tarihi >= ''2026-03-01''
AND    teslim_tarihi <  ''2026-04-01''', NULL, NULL, 1),
  (N'7.2', 7, N'Söz geçti, kargo gelmedi', N'SORGU', 0, N'SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(day, soz_tarihi, ''2026-03-26'') AS gecen_gun
FROM   gonderi
WHERE  soz_tarihi < ''2026-03-26''
AND    teslim_tarihi IS NULL
AND    durum <> ''IADE''', NULL, NULL, 1),
  (N'7.3', 7, N'Kıdem', N'SORGU', 0, N'SELECT ad, ise_giris,
       DATEDIFF(year, ise_giris, ''2026-03-26'')
         - CASE WHEN DATEADD(year, DATEDIFF(year, ise_giris, ''2026-03-26''), ise_giris) > ''2026-03-26''
                THEN 1 ELSE 0 END AS kidem
FROM   calisan
WHERE  gorev = ''Kurye''', NULL, NULL, 1),
  (N'7.4', 7, N'Akşam kabulleri', N'SORGU', 0, N'SELECT gonderi_id, FORMAT(kabul_tarihi, ''HH:mm'') AS saat
FROM   gonderi
WHERE  DATEPART(hour, kabul_tarihi) >= 17', NULL, NULL, 1),
  (N'7.5', 7, N'Berlin''deki ortağa', N'SORGU', 0, N'SELECT gonderi_id,
       FORMAT(kabul_tarihi AT TIME ZONE ''Turkey Standard Time''
                            AT TIME ZONE ''W. Europe Standard Time'', ''dd.MM.yyyy HH:mm'') AS berlin
FROM   gonderi
WHERE  gonderi_id BETWEEN 1001 AND 1010', NULL, NULL, 1);
INSERT INTO kontrol_sart VALUES
  (N'7.5', 1, 1, N'W. Europe Standard Time', N'Sonuç tutuyor ama farkı elle yazmışsın. Almanya yazın saatini değiştirince sonuç bir saat kayar. Bölge adını kullan: W. Europe Standard Time.');
INSERT INTO kontrol_ek VALUES
  (N'7.1', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, ''2026-03-01 00:00:00'')'),
  (N'7.1', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, ''2026-02-28 23:59:59'')'),
  (N'7.1', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, ''2026-03-31 18:20:00'')'),
  (N'7.1', 4, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9504, ''LK26954'', 4, ''Deneme 4'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, ''2026-04-01 00:00:00'')'),
  (N'7.1', 5, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9505, ''LK26955'', 4, ''Deneme 5'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, ''2026-04-02 09:00:00'')'),
  (N'7.1', 6, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9506, ''LK26956'', 4, ''Deneme 6'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, ''2025-03-12 09:00:00'')'),
  (N'7.2', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-25'', 140)'),
  (N'7.2', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-26'', 140)'),
  (N'7.2', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 4, 6, ''STANDART'', 10, 10, ''KABUL'', ''2026-03-20 10:00:00'', ''2026-03-24'', 140)'),
  (N'7.3', 1, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (951, ''Tam'', ''Kişi 1'', ''Kurye'', 4, 105, 51000, ''2023-03-26'')'),
  (N'7.3', 2, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (952, ''Birgün'', ''Kişi 2'', ''Kurye'', 4, 105, 51000, ''2023-03-27'')'),
  (N'7.3', 3, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (953, ''Dün'', ''Kişi 3'', ''Kurye'', 4, 105, 51000, ''2023-03-25'')'),
  (N'7.3', 4, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (954, ''Yılbaşı'', ''Kişi 4'', ''Kurye'', 4, 105, 51000, ''2020-12-31'')'),
  (N'7.4', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 17:00:00'', ''2026-03-27'', 140)'),
  (N'7.4', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 16:59:59'', ''2026-03-27'', 140)'),
  (N'7.4', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 05:30:00'', ''2026-03-27'', 140)'),
  (N'7.5', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (1000, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'7.5', 2, N'UPDATE gonderi SET kabul_tarihi = ''2026-07-01 00:30:00'' WHERE gonderi_id = 1010');
INSERT INTO kontrol_yanlis VALUES
  (N'7.1', 1, N'SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE kabul_tarihi >= ''2026-03-01'' AND kabul_tarihi < ''2026-04-01''', N'Bu, Mart''ta kabul edilen kargolar. Teslim tarihi isteniyor.'),
  (N'7.1', 2, N'SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE teslim_tarihi >= ''2026-03-01''', N'Üst sınır yok: Nisan''da teslim edilen kargolar da listeye girer. Bugünkü tabloda Nisan olmadığı için fark etmedin.'),
  (N'7.1', 3, N'SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE teslim_tarihi BETWEEN ''2026-03-01'' AND ''2026-03-31''', N'BETWEEN ile 31 Mart''ın yalnızca gece yarısı alınıyor, o gün saat 18.20''de teslim edilen kargo dışarıda kalıyor. Üst sınırı < ''2026-04-01'' yaz.'),
  (N'7.1', 4, N'SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE MONTH(teslim_tarihi) = 3', N'Yalnızca aya bakmışsın, geçen yılın Mart''ı da gelir.'),
  (N'7.2', 1, N'SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(day, soz_tarihi, ''2026-03-26'') AS gecen_gun FROM gonderi WHERE soz_tarihi < ''2026-03-26'' AND teslim_tarihi IS NULL', N'İade edilmiş kargolar da listede.'),
  (N'7.2', 2, N'SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(day, ''2026-03-26'', soz_tarihi) AS gecen_gun FROM gonderi WHERE soz_tarihi < ''2026-03-26'' AND teslim_tarihi IS NULL AND durum <> ''IADE''', N'Tarihlerin sırası ters, sayılar eksi çıkmış. DATEDIFF''e önce önceki tarihi ver.'),
  (N'7.2', 3, N'SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(day, soz_tarihi, ''2026-03-26'') AS gecen_gun FROM gonderi WHERE soz_tarihi <= ''2026-03-26'' AND teslim_tarihi IS NULL AND durum <> ''IADE''', N'Sözü bugün olan kargo henüz gecikmedi, sınır bugünden önce olmalı: <, <= değil.'),
  (N'7.3', 1, N'SELECT ad, ise_giris, DATEDIFF(year, ise_giris, ''2026-03-26'') AS kidem FROM calisan WHERE gorev = ''Kurye''', N'İki yılın farkı kıdem değildir. Yıl dönümü henüz gelmemiş olanlar bir fazla çıkıyor.'),
  (N'7.3', 2, N'SELECT ad, ise_giris, DATEDIFF(day, ise_giris, ''2026-03-26'') / 365 AS kidem FROM calisan WHERE gorev = ''Kurye''', N'Yılda hep 365 gün yok, dört yılda bir fazladan gün var. Yıl dönümü bugüne yakın olan kuryelerde bir yıl fazla çıkar.'),
  (N'7.4', 1, N'SELECT gonderi_id, FORMAT(kabul_tarihi, ''HH:MM'') AS saat FROM gonderi WHERE DATEPART(hour, kabul_tarihi) >= 17', N'Dakika yerine ay yazmışsın. Büyük MM ay, küçük mm dakika.'),
  (N'7.4', 2, N'SELECT gonderi_id, FORMAT(kabul_tarihi, ''hh:mm'') AS saat FROM gonderi WHERE DATEPART(hour, kabul_tarihi) >= 17', N'Saatler 12''lik düzende çıkmış. hh yerine HH yaz.'),
  (N'7.4', 3, N'SELECT gonderi_id, FORMAT(kabul_tarihi, ''HH:mm'') AS saat FROM gonderi WHERE DATEPART(hour, kabul_tarihi) > 17', N'Saat 17.00 ile 17.59 arası eksik kalmış. > 17 değil >= 17.'),
  (N'7.5', 1, N'SELECT gonderi_id, FORMAT(kabul_tarihi, ''dd.MM.yyyy HH:mm'') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010', N'Saatler hâlâ Türkiye saati. AT TIME ZONE ile çevirmemişsin.'),
  (N'7.5', 2, N'SELECT gonderi_id, FORMAT(kabul_tarihi AT TIME ZONE ''W. Europe Standard Time'' AT TIME ZONE ''Turkey Standard Time'', ''dd.MM.yyyy HH:mm'') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010', N'Ters yönde çevirmişsin. Tablodaki saat Berlin''in değil Türkiye''nin saati, ilk AT TIME ZONE onu söylemeli. Tek AT TIME ZONE ''W. Europe Standard Time'' yazarsan da aynı şey olur.'),
  (N'7.5', 3, N'SELECT gonderi_id, FORMAT(DATEADD(hour, -2, kabul_tarihi), ''dd.MM.yyyy HH:mm'') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010', N'Sonuç tutuyor ama farkı elle yazmışsın. Almanya yazın saatini değiştirince sonuç bir saat kayar. Bölge adını kullan: W. Europe Standard Time.');

-- 8. bölüm
INSERT INTO kontrol_soru VALUES
  (N'8.1', 8, N'Maaş bandı', N'SORGU', 0, N'SELECT ad, soyad, maas,
       CASE
         WHEN maas < 50000  THEN ''Başlangıç''
         WHEN maas <= 52000 THEN ''Orta''
         ELSE ''Kıdemli''
       END AS band
FROM   calisan
WHERE  gorev = ''Kurye''', NULL, NULL, 1),
  (N'8.2', 8, N'Prim durumu', N'SORGU', 0, N'SELECT ad,
       CASE
         WHEN prim IS NULL THEN ''Yok''
         WHEN prim >= 5000 THEN ''Yüksek''
         ELSE ''Normal''
       END AS prim_durumu
FROM   calisan
WHERE  gorev = ''Kurye''', NULL, NULL, 1),
  (N'8.3', 8, N'Şube karnesi', N'SORGU', 0, N'SELECT cikis_sube_id,
       COUNT(*) AS toplam,
       COUNT(CASE WHEN durum = ''TESLIM'' THEN 1 END) AS teslim,
       COUNT(CASE WHEN hizmet = ''HIZLI'' OR hizmet = ''AYNI_GUN'' THEN 1 END) AS yurt_ici_hizli
FROM   gonderi
GROUP  BY cikis_sube_id', NULL, NULL, 1),
  (N'8.4', 8, N'Gecikme cezası', N'SORGU', 0, N'SELECT takip_no,
       CASE WHEN CAST(teslim_tarihi AS date) > soz_tarihi THEN ucret * 0.10 ELSE 0 END AS ceza
FROM   gonderi
WHERE  durum = ''TESLIM''', NULL, NULL, 1),
  (N'8.5', 8, N'Aranacaklar listesi', N'SORGU', 1, N'SELECT gonderi_id, durum
FROM   gonderi
WHERE  durum NOT IN (''TESLIM'', ''IADE'')
ORDER  BY CASE durum
            WHEN ''DAGITIMDA'' THEN 1
            WHEN ''YOLDA''     THEN 2
            ELSE 3
          END,
          gonderi_id', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'8.1', 1, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (951, ''Alt'', ''Kişi 1'', ''Kurye'', 4, 105, 49999.5, ''2023-05-08'')'),
  (N'8.1', 2, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (952, ''Üst'', ''Kişi 2'', ''Kurye'', 4, 105, 52000.5, ''2023-05-08'')'),
  (N'8.1', 3, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (953, ''Aynı'', ''Kişi'', ''Kurye'', 4, 105, 51000, ''2023-05-08'')'),
  (N'8.1', 4, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (954, ''Aynı'', ''Kişi'', ''Kurye'', 4, 105, 51000, ''2023-05-08'')'),
  (N'8.2', 1, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris, prim) VALUES (951, ''Tam'', ''Kişi 1'', ''Kurye'', 4, 105, 51000, ''2023-05-08'', 5000)'),
  (N'8.2', 2, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris, prim) VALUES (952, ''Alt'', ''Kişi 2'', ''Kurye'', 4, 105, 51000, ''2023-05-08'', 4999.5)'),
  (N'8.2', 3, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris, prim) VALUES (953, ''Sıfır'', ''Kişi 3'', ''Kurye'', 4, 105, 51000, ''2023-05-08'', 0)'),
  (N'8.4', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-10'', 200, ''2026-03-10 23:59:59'')'),
  (N'8.4', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-10'', 200, ''2026-03-11 00:00:00'')');
INSERT INTO kontrol_yanlis VALUES
  (N'8.1', 1, N'SELECT ad, soyad, maas, CASE WHEN maas < 50000 THEN ''Başlangıç'' WHEN maas < 52000 THEN ''Orta'' ELSE ''Kıdemli'' END FROM calisan WHERE gorev = ''Kurye''', N'52000 alan kuryeler yanlış banda düştü. "İki uç dahil" dediği için ikinci koşul <= olmalı.'),
  (N'8.1', 2, N'SELECT ad, soyad, maas, CASE WHEN maas <= 52000 THEN ''Orta'' WHEN maas < 50000 THEN ''Başlangıç'' ELSE ''Kıdemli'' END FROM calisan WHERE gorev = ''Kurye''', N'Koşulların sırasına bak: 52000''e kadar olan koşul en üstteyse 50000''in altındakiler de ona takılır.'),
  (N'8.1', 3, N'SELECT ad, soyad, maas, CASE WHEN maas < 50000 THEN ''Başlangıç'' WHEN maas <= 52000 THEN ''Orta'' ELSE ''Kıdemli'' END FROM calisan', N'Bütün çalışanları almışsın, sadece kuryeler istendi.'),
  (N'8.2', 1, N'SELECT ad, CASE prim WHEN NULL THEN ''Yok'' ELSE CASE WHEN prim >= 5000 THEN ''Yüksek'' ELSE ''Normal'' END END FROM calisan WHERE gorev = ''Kurye''', N'Primi boş olanlar Normal çıkmış. NULL ile yapılan karşılaştırma tutmaz, satır ELSE''e düşer. IS NULL ile yakala.'),
  (N'8.2', 2, N'SELECT ad, CASE WHEN prim IS NULL THEN ''Yok'' WHEN prim > 5000 THEN ''Yüksek'' ELSE ''Normal'' END AS prim_durumu FROM calisan WHERE gorev = ''Kurye''', N'5000 alan kurye Normal çıkıyor. "5000 ve üzeri" dediği için >= 5000 olmalı.'),
  (N'8.2', 3, N'SELECT ad, CASE WHEN COALESCE(prim, 0) = 0 THEN ''Yok'' WHEN prim >= 5000 THEN ''Yüksek'' ELSE ''Normal'' END AS prim_durumu FROM calisan WHERE gorev = ''Kurye''', N'Primi 0 olan da Yok sayılmış. 0 bir değerdir, boş değildir.'),
  (N'8.3', 1, N'SELECT cikis_sube_id, COUNT(*), COUNT(CASE WHEN durum = ''TESLIM'' THEN 1 ELSE 0 END), COUNT(CASE WHEN hizmet IN (''HIZLI'', ''AYNI_GUN'') THEN 1 ELSE 0 END) FROM gonderi GROUP BY cikis_sube_id', N'Bütün sayılar toplamla aynı çıkmış. COUNT içinde ELSE 0 yazınca 0''lar da sayılır; ELSE''i sil.'),
  (N'8.3', 2, N'SELECT cikis_sube_id, COUNT(*), COUNT(CASE WHEN durum = ''TESLIM'' THEN 1 END), COUNT(CASE WHEN hizmet = ''HIZLI'' THEN 1 END) FROM gonderi GROUP BY cikis_sube_id', N'Sadece HIZLI sayılmış, AYNI_GUN eksik.'),
  (N'8.4', 1, N'SELECT takip_no, CASE WHEN teslim_tarihi > soz_tarihi THEN ucret * 0.10 ELSE 0 END FROM gonderi WHERE durum = ''TESLIM''', N'Söz verilen gün teslim edilenlere de ceza çıkmış. teslim_tarihi içinde saat var: 13 Ocak 12:03, 13 Ocak 00:00''dan büyüktür. CAST(... AS date) ile saati at.'),
  (N'8.4', 2, N'SELECT takip_no, CASE WHEN CAST(teslim_tarihi AS date) > soz_tarihi THEN ucret * 0.10 END FROM gonderi WHERE durum = ''TESLIM''', N'Zamanında teslim edilenlerde ceza boş kalmış. ELSE 0 ekle.'),
  (N'8.5', 1, N'SELECT gonderi_id, durum FROM gonderi WHERE durum NOT IN (''TESLIM'', ''IADE'') ORDER BY durum, gonderi_id', N'Durumlar alfabetik sıralanmış, KABUL ortada kalmış. İstenen sıra alfabede yok, CASE ile kendin ver.'),
  (N'8.5', 2, N'SELECT gonderi_id, durum FROM gonderi WHERE durum NOT IN (''TESLIM'', ''IADE'') ORDER BY CASE durum WHEN ''DAGITIMDA'' THEN 1 WHEN ''YOLDA'' THEN 2 ELSE 3 END, gonderi_id DESC', N'Aynı durumdaki kargolar numaraya göre dizilmemiş. ORDER BY sonuna gonderi_id ekle.'),
  (N'8.5', 3, N'SELECT gonderi_id, durum FROM gonderi WHERE durum <> ''TESLIM'' OR durum <> ''IADE'' ORDER BY CASE durum WHEN ''DAGITIMDA'' THEN 1 WHEN ''YOLDA'' THEN 2 ELSE 3 END, gonderi_id', N'<> koşullarını OR ile bağlayınca her satır birini tutturur, teslim edilenler de gelir. AND ya da NOT IN yaz.');

-- 9. bölüm
INSERT INTO kontrol_soru VALUES
  (N'9.1', 9, N'Şehir başına müşteri', N'SORGU', 0, N'SELECT sehir, COUNT(*) AS adet
FROM   musteri
GROUP  BY sehir', NULL, NULL, 1),
  (N'9.2', 9, N'Çok kargo taşıyan kuryeler', N'SORGU', 0, N'SELECT kurye_id, COUNT(*) AS teslim
FROM   gonderi
WHERE  durum = ''TESLIM''
GROUP  BY kurye_id
HAVING COUNT(*) >= 6', NULL, NULL, 1),
  (N'9.3', 9, N'Ödeme yöntemleri', N'SORGU', 0, N'SELECT yontem,
       COUNT(*)           AS adet,
       SUM(tutar)         AS toplam,
       MAX(odeme_tarihi)  AS son_odeme
FROM   odeme
GROUP  BY yontem', NULL, NULL, 1),
  (N'9.4', 9, N'Birden çok kere ödenmiş', N'SORGU', 0, N'SELECT gonderi_id, COUNT(*) AS adet, SUM(tutar) AS odenen
FROM   odeme
GROUP  BY gonderi_id
HAVING COUNT(*) >= 2', NULL, NULL, 1),
  (N'9.5', 9, N'Ay ve hizmet', N'SORGU', 0, N'SELECT DATEFROMPARTS(YEAR(kabul_tarihi), MONTH(kabul_tarihi), 1) AS ay, hizmet, COUNT(*) AS adet
FROM   gonderi
WHERE  kabul_tarihi >= ''2026-01-01''
AND    kabul_tarihi <  ''2027-01-01''
GROUP  BY DATEFROMPARTS(YEAR(kabul_tarihi), MONTH(kabul_tarihi), 1), hizmet', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'9.4', 1, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9501, 1001, ''KART'', 1, ''2026-03-20 10:00:00'')'),
  (N'9.4', 2, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9502, 1001, ''KART'', 1, ''2026-03-20 10:00:00'')'),
  (N'9.4', 3, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9503, 1001, ''KART'', 1, ''2026-03-20 10:00:00'')'),
  (N'9.5', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2027-01-01 00:00:00'', ''2026-03-27'', 140)'),
  (N'9.5', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-12-31 23:59:59'', ''2026-03-27'', 140)'),
  (N'9.5', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-01-01 00:00:00'', ''2026-03-27'', 140)');
INSERT INTO kontrol_yanlis VALUES
  (N'9.1', 1, N'SELECT sehir, COUNT(telefon) AS adet FROM musteri GROUP BY sehir', N'Bu telefonu dolu olanları sayar. COUNT(*) satırların hepsini sayar.'),
  (N'9.1', 2, N'SELECT sehir, COUNT(*) AS adet FROM musteri GROUP BY sehir, tip', N'Şehirler tekrar etmiş, çünkü tipe göre de gruplamışsın. Kova yalnızca şehir olmalı.'),
  (N'9.2', 1, N'SELECT kurye_id, COUNT(*) AS teslim FROM gonderi WHERE kurye_id IS NOT NULL GROUP BY kurye_id HAVING COUNT(*) >= 6', N'Teslim edilmemiş kargolar da sayılmış. WHERE durum = ''TESLIM'' eksik.'),
  (N'9.2', 2, N'SELECT kurye_id, COUNT(*) AS teslim FROM gonderi WHERE durum = ''TESLIM'' GROUP BY kurye_id HAVING COUNT(*) > 6', N'6''dan fazla aramışsın, tam 6 olanlar da olmalı.'),
  (N'9.3', 1, N'SELECT yontem, COUNT(*) AS adet, SUM(tutar) AS toplam, MIN(odeme_tarihi) AS son_odeme FROM odeme GROUP BY yontem', N'En eski tarih gelmiş, MIN yerine MAX gerekiyor.'),
  (N'9.3', 2, N'SELECT yontem, COUNT(DISTINCT tutar) AS adet, SUM(tutar) AS toplam, MAX(odeme_tarihi) AS son_odeme FROM odeme GROUP BY yontem', N'Farklı tutarları saymışsın, aynı tutarlı ödemeler tek sayılıyor. Bütün satırları say.'),
  (N'9.4', 1, N'SELECT gonderi_id, COUNT(*) AS adet, SUM(tutar) AS odenen FROM odeme GROUP BY gonderi_id', N'Tek ödemesi olanlar da gelmiş. Kovaları elemek için HAVING COUNT(*) >= 2 ekle.'),
  (N'9.4', 2, N'SELECT gonderi_id, COUNT(*) AS adet, SUM(tutar) AS odenen FROM odeme GROUP BY gonderi_id, yontem HAVING COUNT(*) >= 2', N'Ödeme yöntemine göre de gruplamışsın. Biri kartla, biri havaleyle ödenen kargo iki ayrı kovaya düşüyor ve elenip gidiyor.'),
  (N'9.4', 3, N'SELECT gonderi_id, COUNT(*) AS adet, SUM(tutar) AS odenen FROM odeme GROUP BY gonderi_id HAVING COUNT(*) = 2', N'Tam iki ödemesi olanları almışsın, üç kere ödenen de sayılmalı.'),
  (N'9.5', 1, N'SELECT DATEFROMPARTS(YEAR(kabul_tarihi), MONTH(kabul_tarihi), 1) AS ay, hizmet, COUNT(*) AS adet FROM gonderi GROUP BY kabul_tarihi, hizmet', N'Gün gün gruplanmış, çünkü kabul_tarihi her satırda farklı. Aya indirmek için yıl ve aydan ayın ilk gününü kur, ona göre grupla.'),
  (N'9.5', 2, N'SELECT DATEFROMPARTS(YEAR(kabul_tarihi), MONTH(kabul_tarihi), 1) AS ay, hizmet, COUNT(*) AS adet FROM gonderi GROUP BY DATEFROMPARTS(YEAR(kabul_tarihi), MONTH(kabul_tarihi), 1), hizmet', N'Yıl koşulu yok. Tabloda şimdi yalnızca 2026 var ama geçen yılın kargoları gelince rapora onlar da girer.');

-- 10. bölüm
INSERT INTO kontrol_soru VALUES
  (N'10.1', 10, N'Kim, hangi şubede?', N'SORGU', 0, N'SELECT c.ad, c.soyad, s.ad AS sube
FROM   calisan c
JOIN   sube s ON s.sube_id = c.sube_id
WHERE  c.gorev = ''Kurye''', NULL, NULL, 1),
  (N'10.2', 10, N'Şikâyet eden müşteriler', N'SORGU', 0, N'SELECT s.konu, m.ad AS musteri
FROM   sikayet s
JOIN   gonderi g ON g.gonderi_id = s.gonderi_id
JOIN   musteri m ON m.musteri_id = g.gonderen_id', NULL, NULL, 1),
  (N'10.3', 10, N'Bölge ciroları', N'SORGU', 0, N'SELECT s.bolge, COUNT(*) AS kargo, SUM(g.ucret) AS ciro
FROM   gonderi g
JOIN   sube s ON s.sube_id = g.cikis_sube_id
GROUP  BY s.bolge', NULL, NULL, 1),
  (N'10.4', 10, N'Yanlış ücret var mı?', N'SORGU', 0, N'SELECT COUNT(*) AS farkli
FROM   gonderi g
JOIN   musteri m ON m.musteri_id = g.gonderen_id
JOIN   tarife t  ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust
WHERE  m.tip = ''BIREYSEL''
AND    g.ucret <> t.fiyat', NULL, NULL, 1),
  (N'10.5', 10, N'Aynı şehre kargo', N'SORGU', 0, N'SELECT g.gonderi_id, c.ad AS nereden, v.ad AS nereye, c.sehir
FROM   gonderi g
JOIN   sube c ON c.sube_id = g.cikis_sube_id
JOIN   sube v ON v.sube_id = g.varis_sube_id
WHERE  c.sehir = v.sehir', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'10.1', 1, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (951, ''Aynı'', ''Kişi'', ''Kurye'', 4, 105, 51000, ''2023-05-08'')'),
  (N'10.1', 2, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (952, ''Aynı'', ''Kişi'', ''Kurye'', 4, 105, 51000, ''2023-05-08'')'),
  (N'10.2', 1, N'INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis) VALUES (9501, 1001, ''Gecikme'', ''2026-03-20'')'),
  (N'10.2', 2, N'INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis) VALUES (9502, 1001, ''Gecikme'', ''2026-03-20'')'),
  (N'10.4', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 8, ''Deneme 1'', 4, 6, ''STANDART'', 10, 0, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 1)'),
  (N'10.4', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 8, ''Deneme 2'', 4, 6, ''STANDART'', 10, 5, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 1)'),
  (N'10.4', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9503, ''LK26953'', 8, ''Deneme 3'', 4, 6, ''STANDART'', 10, 6, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 1)'),
  (N'10.4', 4, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9504, ''LK26954'', 8, ''Deneme 4'', 4, 6, ''STANDART'', 10, 6, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 9999)'),
  (N'10.4', 5, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9505, ''LK26955'', 8, ''Deneme 5'', 4, 6, ''STANDART'', 10, 6, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 9998)'),
  (N'10.4', 6, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9506, ''LK26956'', 8, ''Deneme 6'', 4, 6, ''AYNI_GUN'', 10, 15, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 9999)'),
  (N'10.5', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 2, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'10.5', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 2, 4, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'10.5', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 4, 5, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)');
INSERT INTO kontrol_yanlis VALUES
  (N'10.1', 1, N'SELECT c.ad, c.soyad, s.ad AS sube FROM calisan c JOIN sube s ON s.sube_id = c.sube_id', N'Bütün çalışanlar gelmiş, sadece kuryeler isteniyordu.'),
  (N'10.1', 2, N'SELECT c.ad, c.soyad, s.ad AS sube FROM calisan c JOIN sube s ON s.sube_id = c.yonetici_id - 101 WHERE c.gorev = ''Kurye''', N'Yanlış sütunları eşlemişsin: kuryenin yöneticisi bir şube değildir. Ortak sütun sube_id.'),
  (N'10.2', 1, N'SELECT s.konu, m.ad AS musteri FROM sikayet s JOIN musteri m ON m.musteri_id = s.sikayet_id', N'Şikâyet numarasını müşteri numarası sanmışsın, ikisi de sayı olduğu için hata çıkmadı. Araya gonderi tablosunu koy.'),
  (N'10.2', 2, N'SELECT DISTINCT s.konu, m.ad AS musteri FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id JOIN musteri m ON m.musteri_id = g.gonderen_id', N'Aynı müşterinin aynı konudaki iki şikâyeti tek satıra inmiş. "Her şikâyet için" dediği için DISTINCT olmamalı.'),
  (N'10.3', 1, N'SELECT s.bolge, COUNT(*) AS kargo, SUM(g.ucret) AS ciro FROM gonderi g JOIN sube s ON s.sube_id = g.varis_sube_id GROUP BY s.bolge', N'Varış şubesiyle birleştirmişsin, soru çıkış şubesini istiyor.'),
  (N'10.4', 1, N'SELECT COUNT(*) AS farkli FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust WHERE g.ucret <> t.fiyat', N'Kurumsal müşterileri de saymışsın. Onlara indirim yapıldığı için ücretleri zaten farklı.'),
  (N'10.4', 2, N'SELECT COUNT(*) AS farkli FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON g.desi BETWEEN t.desi_alt AND t.desi_ust WHERE m.tip = ''BIREYSEL'' AND g.ucret <> t.fiyat', N'Hizmet eşliği eksik. Her kargo üç hizmetin de aynı aralığıyla eşleşip çoğalmış.'),
  (N'10.4', 3, N'SELECT COUNT(*) AS farkli FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust WHERE m.tip = ''BIREYSEL'' AND g.ucret > t.fiyat', N'Yalnızca tarifeden yüksek ücretleri saymışsın. "Farklı" dediği için <> gerekiyor.'),
  (N'10.4', 4, N'SELECT COUNT(*) AS farkli FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON t.hizmet = g.hizmet AND g.desi > t.desi_alt AND g.desi <= t.desi_ust WHERE m.tip = ''BIREYSEL'' AND g.ucret <> t.fiyat', N'Aralığın alt ucundaki kargolar tarifede karşılık bulamıyor. İki uç da dahil: BETWEEN ya da >= ve <=.'),
  (N'10.5', 1, N'SELECT g.gonderi_id, c.ad AS nereden, v.ad AS nereye, c.sehir FROM gonderi g JOIN sube c ON c.sube_id = g.cikis_sube_id JOIN sube v ON v.sube_id = g.varis_sube_id WHERE g.cikis_sube_id = g.varis_sube_id', N'Şubeleri karşılaştırmışsın. Aynı şehirde iki ayrı şube de olabilir: şehirlere bak.'),
  (N'10.5', 2, N'SELECT g.gonderi_id, v.ad AS nereden, c.ad AS nereye, c.sehir FROM gonderi g JOIN sube c ON c.sube_id = g.cikis_sube_id JOIN sube v ON v.sube_id = g.varis_sube_id WHERE c.sehir = v.sehir', N'Çıkış ve varış yer değiştirmiş.'),
  (N'10.5', 3, N'SELECT g.gonderi_id, c.ad AS nereden, v.ad AS nereye, c.sehir FROM gonderi g JOIN sube c ON c.sube_id = g.cikis_sube_id JOIN sube v ON v.sube_id = g.varis_sube_id WHERE c.bolge = v.bolge', N'Bölge şehirden büyüktür: İstanbul ile Bursa aynı bölgede ama aynı şehir değil.');

-- 11. bölüm
INSERT INTO kontrol_soru VALUES
  (N'11.1', 11, N'Bütün kuryeler ve kargo sayıları', N'SORGU', 0, N'SELECT c.ad, c.soyad, COUNT(g.gonderi_id) AS adet
FROM   calisan c
LEFT   JOIN gonderi g ON g.kurye_id = c.calisan_id
WHERE  c.gorev = ''Kurye''
GROUP  BY c.ad, c.soyad', NULL, NULL, 1),
  (N'11.2', 11, N'Ödemesi gelmemiş kargolar', N'SORGU', 0, N'SELECT g.gonderi_id, g.durum, g.ucret
FROM   gonderi g
LEFT   JOIN odeme o ON o.gonderi_id = g.gonderi_id
WHERE  o.odeme_id IS NULL', NULL, NULL, 1),
  (N'11.3', 11, N'Açık şikâyetler', N'SORGU', 0, N'SELECT g.gonderi_id, s.konu
FROM   gonderi g
LEFT   JOIN sikayet s ON s.gonderi_id = g.gonderi_id
                     AND s.kapanis IS NULL
WHERE  g.cikis_sube_id = 5', NULL, NULL, 1),
  (N'11.4', 11, N'Müşteri özeti', N'SORGU', 0, N'SELECT m.musteri_id, m.ad,
       COUNT(g.gonderi_id) AS toplam,
       COUNT(CASE WHEN g.durum = ''TESLIM'' THEN 1 END) AS teslim
FROM   musteri m
LEFT   JOIN gonderi g ON g.gonderen_id = m.musteri_id
GROUP  BY m.musteri_id, m.ad', NULL, NULL, 1),
  (N'11.5', 11, N'Tahsilat durumu', N'SORGU', 0, N'SELECT g.gonderi_id, g.ucret, COALESCE(SUM(o.tutar), 0) AS odenen
FROM   gonderi g
LEFT   JOIN odeme o ON o.gonderi_id = g.gonderi_id
WHERE  g.gonderen_id = 5
GROUP  BY g.gonderi_id, g.ucret', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'11.5', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 5, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 300)'),
  (N'11.5', 2, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9501, 9501, ''KART'', 100, ''2026-03-20 10:00:00'')'),
  (N'11.5', 3, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9502, 9501, ''KART'', 50, ''2026-03-20 10:00:00'')'),
  (N'11.5', 4, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9503, 9501, ''KART'', 50, ''2026-03-20 10:00:00'')'),
  (N'11.5', 5, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 5, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 300)');
INSERT INTO kontrol_yanlis VALUES
  (N'11.1', 1, N'SELECT c.ad, c.soyad, COUNT(*) AS adet FROM calisan c LEFT JOIN gonderi g ON g.kurye_id = c.calisan_id WHERE c.gorev = ''Kurye'' GROUP BY c.ad, c.soyad', N'Hiç kargo taşımayanlarda 1 yazıyor. COUNT(*) satırı sayar; sağ tablonun anahtarını say.'),
  (N'11.1', 2, N'SELECT c.ad, c.soyad, COUNT(g.gonderi_id) AS adet FROM calisan c JOIN gonderi g ON g.kurye_id = c.calisan_id WHERE c.gorev = ''Kurye'' GROUP BY c.ad, c.soyad', N'Kargo taşımayan iki kurye eksik. JOIN yerine LEFT JOIN gerekiyor.'),
  (N'11.2', 1, N'SELECT g.gonderi_id, g.durum, g.ucret FROM gonderi g LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE o.odeme_id IS NOT NULL', N'Ödemesi olanlar gelmiş. Eşi olmayanı bulmak için IS NOT NULL değil IS NULL yaz.'),
  (N'11.3', 1, N'SELECT g.gonderi_id, s.konu FROM gonderi g LEFT JOIN sikayet s ON s.gonderi_id = g.gonderi_id WHERE g.cikis_sube_id = 5 AND s.kapanis IS NULL', N'Şikâyeti kapanmış kargo listeden düşmüş. kapanis IS NULL koşulunu WHERE''den ON''a taşı.'),
  (N'11.3', 2, N'SELECT g.gonderi_id, s.konu FROM gonderi g LEFT JOIN sikayet s ON s.gonderi_id = g.gonderi_id WHERE g.cikis_sube_id = 5', N'Kapanmış şikâyetin konusu da görünüyor. ON içine s.kapanis IS NULL ekle.'),
  (N'11.4', 1, N'SELECT m.musteri_id, m.ad, COUNT(*) AS toplam, COUNT(CASE WHEN g.durum = ''TESLIM'' THEN 1 END) AS teslim FROM musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id GROUP BY m.musteri_id, m.ad', N'Kargosu olmayanlarda toplam 1 görünüyor. COUNT(*) yerine COUNT(g.gonderi_id) yaz.'),
  (N'11.4', 2, N'SELECT m.musteri_id, m.ad, COUNT(g.gonderi_id) AS toplam, COUNT(g.gonderi_id) AS teslim FROM musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id WHERE g.durum = ''TESLIM'' GROUP BY m.musteri_id, m.ad', N'Durum koşulunu WHERE''e yazınca kargosu olmayan müşteriler düşmüş, toplam da sadece teslim edilenleri saymış.'),
  (N'11.5', 1, N'SELECT g.gonderi_id, g.ucret, SUM(o.tutar) AS odenen FROM gonderi g LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE g.gonderen_id = 5 GROUP BY g.gonderi_id, g.ucret', N'Ödemesi olmayanlarda boş geliyor. SUM hiç satır bulamazsa NULL verir, COALESCE ile 0 yap.'),
  (N'11.5', 2, N'SELECT g.gonderi_id, g.ucret, COALESCE(SUM(DISTINCT o.tutar), 0) AS odenen FROM gonderi g LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE g.gonderen_id = 5 GROUP BY g.gonderi_id, g.ucret', N'Aynı tutarlı iki ödeme tek sayılmış. SUM(DISTINCT ...) farklı değerleri toplar, ödemeleri değil.');

-- 12. bölüm
INSERT INTO kontrol_soru VALUES
  (N'12.1', 12, N'En yeni şube', N'SORGU', 0, N'SELECT ad, sehir, acilis
FROM   sube
WHERE  acilis = (SELECT MAX(acilis) FROM sube)', NULL, NULL, 1),
  (N'12.2', 12, N'Ortalamadan pahalı kargolar', N'SORGU', 0, N'SELECT takip_no, hizmet, ucret
FROM   gonderi
WHERE  hizmet = ''HIZLI''
AND    ucret > (SELECT AVG(ucret) FROM gonderi)', NULL, NULL, 1),
  (N'12.3', 12, N'İç Anadolu''ya gidenler', N'SORGU', 0, N'SELECT takip_no, alici_ad
FROM   gonderi
WHERE  varis_sube_id IN (SELECT sube_id
                         FROM   sube
                         WHERE  bolge = ''İç Anadolu'')', NULL, NULL, 1),
  (N'12.4', 12, N'Havaleyle ödeyen müşteriler', N'SORGU', 0, N'SELECT ad
FROM   musteri
WHERE  musteri_id IN (SELECT gonderen_id
                      FROM   gonderi
                      WHERE  gonderi_id IN (SELECT gonderi_id
                                            FROM   odeme
                                            WHERE  yontem = ''HAVALE''))', NULL, NULL, 1),
  (N'12.5', 12, N'En yoğun şube', N'SORGU', 0, N'SELECT s.ad, t.adet
FROM   sube s
JOIN   (SELECT cikis_sube_id, COUNT(*) AS adet
        FROM   gonderi
        GROUP  BY cikis_sube_id) t ON t.cikis_sube_id = s.sube_id
WHERE  t.adet = (SELECT MAX(x.adet)
                 FROM   (SELECT COUNT(*) AS adet
                         FROM   gonderi
                         GROUP  BY cikis_sube_id) x)', NULL, NULL, 1);
INSERT INTO kontrol_sart VALUES
  (N'12.1', 1, 0, N'''[^'']*[0-9][^'']*''', N'Tarihi elle yazmışsın. Yeni bir şube açıldığında sorgu eski şubeyi göstermeye devam eder. Tarihi iç sorguya buldur.'),
  (N'12.3', 1, 1, N'\(\s*SELECT\s', N'Sonuç doğru ama bu soruda JOIN kullanmadan, iç içe SELECT ile çözmen isteniyor.'),
  (N'12.3', 2, 0, N'(^|\W)JOIN(\W|$)', N'Sonuç doğru ama bu soruda JOIN kullanmadan, iç içe SELECT ile çözmen isteniyor.'),
  (N'12.5', 1, 0, N'FETCH\s+(FIRST|NEXT)|(^|\W)TOP(\W|$)', N'Sonuç doğru ama bu soruda TOP ve FETCH kullanmadan çözmen isteniyor.');
INSERT INTO kontrol_ek VALUES
  (N'12.1', 1, N'INSERT INTO sube (sube_id, ad, sehir, bolge, acilis) VALUES (951, ''Yepyeni'', ''Konya'', ''İç Anadolu'', ''2026-03-26'')'),
  (N'12.2', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''HIZLI'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 5000)'),
  (N'12.2', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''HIZLI'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 150)'),
  (N'12.3', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 91, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'12.3', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'12.4', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 9, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'12.4', 2, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9501, 9501, ''HAVALE'', 50, ''2026-03-20 10:00:00'')'),
  (N'12.4', 3, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9502, 9501, ''HAVALE'', 50, ''2026-03-20 10:00:00'')');
INSERT INTO kontrol_yanlis VALUES
  (N'12.1', 1, N'SELECT ad, sehir, acilis FROM sube WHERE acilis = (SELECT MIN(acilis) FROM sube)', N'En eski şube gelmiş. MIN değil MAX.'),
  (N'12.1', 2, N'SELECT ad, sehir, acilis FROM sube WHERE acilis = ''2026-03-23''', N'Tarihi elle yazmışsın. Yeni bir şube açıldığında sorgu eski şubeyi göstermeye devam eder. Tarihi iç sorguya buldur.'),
  (N'12.2', 1, N'SELECT takip_no, hizmet, ucret FROM gonderi WHERE hizmet = ''HIZLI'' AND ucret > (SELECT AVG(ucret) FROM gonderi WHERE hizmet = ''HIZLI'')', N'İç sorguda ortalamayı sadece HIZLI kargolardan almışsın. Soru bütün kargoların ortalamasını istiyor.'),
  (N'12.2', 2, N'SELECT takip_no, hizmet, ucret FROM gonderi WHERE ucret > (SELECT AVG(ucret) FROM gonderi)', N'Hizmete göre süzmemişsin, diğer hizmetler de gelmiş.'),
  (N'12.2', 3, N'SELECT takip_no, hizmet, ucret FROM gonderi WHERE hizmet = ''HIZLI'' AND ucret > 180', N'Ortalamayı elle yazmışsın. Yeni kargo gelince ortalama değişir, sorgu eski sayıyla karşılaştırır.'),
  (N'12.3', 1, N'SELECT takip_no, alici_ad FROM gonderi WHERE cikis_sube_id IN (SELECT sube_id FROM sube WHERE bolge = ''İç Anadolu'')', N'Varış yerine çıkış şubesine bakmışsın.'),
  (N'12.3', 2, N'SELECT g.takip_no, g.alici_ad FROM gonderi g JOIN sube s ON s.sube_id = g.varis_sube_id WHERE s.bolge = ''İç Anadolu''', N'Sonuç doğru ama bu soruda JOIN kullanmadan, iç içe SELECT ile çözmen isteniyor.'),
  (N'12.3', 3, N'SELECT takip_no, alici_ad FROM gonderi WHERE varis_sube_id IN (SELECT sube_id FROM sube WHERE sube_id IN (3, 6, 10))', N'Şube numaralarını elle yazmışsın. İç Anadolu''da yeni bir şube açılınca onun kargoları listeye girmez.'),
  (N'12.4', 1, N'SELECT m.ad FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE o.yontem = ''HAVALE''', N'Bazı müşteriler birden çok kez gelmiş. JOIN satırları çoğaltır; IN kullanırsan her müşteri bir kere sorulur.'),
  (N'12.4', 2, N'SELECT DISTINCT m.ad FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE o.yontem = ''HAVALE''', N'DISTINCT ad aynı adı taşıyan iki ayrı müşteriyi tek satıra indirir. Tekrarı en sonda silmek yerine hiç doğurma: IN ile her müşteriyi bir kere sor.'),
  (N'12.5', 1, N'SELECT s.ad, t.adet FROM sube s JOIN (SELECT cikis_sube_id, COUNT(*) AS adet FROM gonderi GROUP BY cikis_sube_id) t ON t.cikis_sube_id = s.sube_id', N'Bütün şubeler gelmiş. Dıştaki sorguda en büyük sayıya eşit olanı seçen koşul eksik.'),
  (N'12.5', 2, N'SELECT TOP (1) WITH TIES s.ad, COUNT(*) AS adet FROM sube s JOIN gonderi g ON g.cikis_sube_id = s.sube_id GROUP BY s.sube_id, s.ad ORDER BY adet DESC', N'Sonuç doğru ama bu soruda TOP ve FETCH kullanmadan çözmen isteniyor.');

-- 13. bölüm
INSERT INTO kontrol_soru VALUES
  (N'13.1', 13, N'Kendi türünün ortalamasını geçenler', N'SORGU', 0, N'SELECT g.gonderi_id, g.hizmet, g.ucret
FROM   gonderi g
WHERE  g.ucret > (SELECT AVG(x.ucret)
                  FROM   gonderi x
                  WHERE  x.hizmet = g.hizmet)', NULL, NULL, 1),
  (N'13.2', 13, N'Aynı gün hizmeti almış müşteriler', N'SORGU', 0, N'SELECT m.ad, m.tip
FROM   musteri m
WHERE  EXISTS (SELECT 1
               FROM   gonderi g
               WHERE  g.gonderen_id = m.musteri_id
               AND    g.hizmet = ''AYNI_GUN'')', NULL, NULL, 1),
  (N'13.3', 13, N'Sorunsuz şubeler', N'SORGU', 0, N'SELECT s.ad
FROM   sube s
WHERE  NOT EXISTS (SELECT 1
                   FROM   gonderi g
                   JOIN   sikayet k ON k.gonderi_id = g.gonderi_id
                   WHERE  g.cikis_sube_id = s.sube_id)', NULL, NULL, 1),
  (N'13.4', 13, N'Eksik ödemeler', N'SORGU', 0, N'SELECT g.gonderi_id, g.ucret,
       COALESCE((SELECT SUM(o.tutar)
            FROM   odeme o
            WHERE  o.gonderi_id = g.gonderi_id), 0) AS odenen
FROM   gonderi g
WHERE  g.ucret > COALESCE((SELECT SUM(o.tutar)
                      FROM   odeme o
                      WHERE  o.gonderi_id = g.gonderi_id), 0)', NULL, NULL, 1),
  (N'13.5', 13, N'Kurye başına son teslimat', N'SORGU', 0, N'SELECT g.kurye_id, g.gonderi_id, g.teslim_tarihi
FROM   gonderi g
WHERE  g.teslim_tarihi = (SELECT MAX(x.teslim_tarihi)
                          FROM   gonderi x
                          WHERE  x.kurye_id = g.kurye_id)', NULL, NULL, 1),
  (N'13.6', 13, N'Herkes mi gelmiş?', N'SORGU', 0, N'SELECT g.gonderi_id, g.alici_ad
FROM   gonderi g
WHERE  g.kurye_id IN (SELECT c.calisan_id
                      FROM   calisan c
                      WHERE  c.sube_id = 5)', NULL, NULL, 1),
  (N'13.7', 13, N'Müşteri başına en pahalı iki kargo', N'SORGU', 0, N'SELECT m.ad, p.gonderi_id, p.ucret
FROM   musteri m
OUTER  APPLY (SELECT TOP (2) g.gonderi_id, g.ucret
              FROM   gonderi g
              WHERE  g.gonderen_id = m.musteri_id
              ORDER  BY g.ucret DESC, g.gonderi_id) p', NULL, NULL, 1);
INSERT INTO kontrol_sart VALUES
  (N'13.2', 1, 1, N'EXISTS', N'Bu soruyu EXISTS ile çözmen isteniyor.');
INSERT INTO kontrol_ek VALUES
  (N'13.1', 1, N'UPDATE gonderi SET ucret = 100 WHERE hizmet = ''AYNI_GUN'''),
  (N'13.4', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 300)'),
  (N'13.4', 2, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9501, 9501, ''KART'', 100, ''2026-03-20 10:00:00'')'),
  (N'13.4', 3, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9502, 9501, ''KART'', 100, ''2026-03-20 10:00:00'')'),
  (N'13.4', 4, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 300)'),
  (N'13.4', 5, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9503, 9502, ''KART'', 300, ''2026-03-20 10:00:00'')'),
  (N'13.6', 1, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (951, ''Deneme'', ''Kişi 1'', ''Kurye'', 5, 105, 51000, ''2023-05-08'')'),
  (N'13.6', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, kurye_id) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, 951)'),
  (N'13.6', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, kurye_id) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, 115)');
INSERT INTO kontrol_yanlis VALUES
  (N'13.1', 1, N'SELECT g.gonderi_id, g.hizmet, g.ucret FROM gonderi g WHERE g.ucret > (SELECT AVG(x.ucret) FROM gonderi x)', N'Bütün kargoların ortalamasıyla karşılaştırmışsın. İç sorguyu dıştaki satıra bağla: x.hizmet = g.hizmet. Takma ad koymadan hizmet = hizmet yazarsan iki taraf da içteki tabloyu gösterir ve koşul hep doğru olur.'),
  (N'13.1', 2, N'SELECT g.gonderi_id, g.hizmet, g.ucret FROM gonderi g WHERE g.ucret >= (SELECT AVG(x.ucret) FROM gonderi x WHERE x.hizmet = g.hizmet)', N'Ortalamaya eşit olanlar da gelmiş. Bütün kargoları aynı ücretli olan bir hizmette hiçbiri ortalamayı geçmez: > yaz.'),
  (N'13.2', 1, N'SELECT m.ad, m.tip FROM musteri m WHERE EXISTS (SELECT 1 FROM gonderi g WHERE g.hizmet = ''AYNI_GUN'')', N'Bütün müşteriler gelmiş. İçteki sorguyu dıştaki müşteriye bağlamayı unutmuşsun: g.gonderen_id = m.musteri_id.'),
  (N'13.3', 1, N'SELECT s.ad FROM sube s WHERE EXISTS (SELECT 1 FROM gonderi g WHERE g.cikis_sube_id = s.sube_id AND g.gonderi_id NOT IN (SELECT gonderi_id FROM sikayet))', N'Şikâyeti olan şubeler de gelmiş. "En az bir şikâyetsiz kargosu var" ile "hiç şikâyeti yok" aynı şey değil.'),
  (N'13.3', 2, N'SELECT s.ad FROM sube s JOIN gonderi g ON g.cikis_sube_id = s.sube_id LEFT JOIN sikayet k ON k.gonderi_id = g.gonderi_id GROUP BY s.ad HAVING COUNT(k.sikayet_id) = 0', N'Hiç kargo çıkarmamış şubeler eksik kalmış. Onlar da şikâyetsiz sayılıyor. JOIN yerine NOT EXISTS ile sor.'),
  (N'13.4', 1, N'SELECT g.gonderi_id, g.ucret, COALESCE((SELECT SUM(o.tutar) FROM odeme o WHERE o.gonderi_id = g.gonderi_id), 0) AS odenen FROM gonderi g WHERE g.ucret > (SELECT SUM(o.tutar) FROM odeme o WHERE o.gonderi_id = g.gonderi_id)', N'Hiç ödemesi olmayanlar eksik. SUM boş dönünce karşılaştırma tutmaz, WHERE içindekini de COALESCE ile sar.'),
  (N'13.4', 2, N'SELECT g.gonderi_id, g.ucret, COALESCE(o.tutar, 0) AS odenen FROM gonderi g LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE g.ucret > COALESCE(o.tutar, 0)', N'Her ödemeyi tek başına karşılaştırmışsın. İki parçada tamamı ödenmiş kargo da eksik görünüyor. Önce topla.'),
  (N'13.5', 1, N'SELECT g.kurye_id, g.gonderi_id, g.teslim_tarihi FROM gonderi g WHERE g.teslim_tarihi = (SELECT MAX(x.teslim_tarihi) FROM gonderi x)', N'Tek satır geldi. İçteki sorguyu kuryeye bağlamadığın için bütün tablonun son teslimatını bulmuş.'),
  (N'13.6', 1, N'SELECT gonderi_id, alici_ad FROM gonderi WHERE kurye_id IN (SELECT kurye_id FROM calisan WHERE sube_id = 5)', N'Hâlâ kuryesi olan bütün kargolar geliyor. calisan tablosunda kurye_id yok, SQL Server onu dıştaki gonderi satırından alıyor. İçeride calisan_id seç.'),
  (N'13.6', 2, N'SELECT gonderi_id, alici_ad FROM gonderi WHERE cikis_sube_id = 5', N'Nilüfer''den çıkan kargoları almışsın. Soru, orada çalışanların taşıdıklarını istiyor.'),
  (N'13.7', 1, N'SELECT m.ad, p.gonderi_id, p.ucret FROM musteri m CROSS APPLY (SELECT TOP (2) g.gonderi_id, g.ucret FROM gonderi g WHERE g.gonderen_id = m.musteri_id ORDER BY g.ucret DESC, g.gonderi_id) p', N'Kargo göndermemiş müşteriler kaybolmuş. CROSS APPLY onları atar, OUTER APPLY yaz.'),
  (N'13.7', 2, N'SELECT m.ad, p.gonderi_id, p.ucret FROM musteri m OUTER APPLY (SELECT TOP (2) g.gonderi_id, g.ucret FROM gonderi g WHERE g.gonderen_id = m.musteri_id ORDER BY g.ucret, g.gonderi_id) p', N'En ucuz iki kargo gelmiş. Sıralamaya DESC ekle.');

-- 14. bölüm
INSERT INTO kontrol_soru VALUES
  (N'14.1', 14, N'İç içeyi WITH''e çevir', N'SORGU', 0, N'WITH x AS (
  SELECT cikis_sube_id, COUNT(*) AS adet
  FROM   gonderi
  GROUP  BY cikis_sube_id
)
SELECT s.ad, x.adet
FROM   x
JOIN   sube s ON s.sube_id = x.cikis_sube_id
WHERE  x.adet >= 8', NULL, NULL, 1),
  (N'14.2', 14, N'Müşteri özeti', N'SORGU', 0, N'WITH kargo AS (
  SELECT gonderen_id, COUNT(*) AS kargo_sayisi, SUM(ucret) AS toplam
  FROM   gonderi
  GROUP  BY gonderen_id
), dert AS (
  SELECT g.gonderen_id, COUNT(*) AS sikayet_sayisi
  FROM   sikayet s
  JOIN   gonderi g ON g.gonderi_id = s.gonderi_id
  GROUP  BY g.gonderen_id
)
SELECT m.ad, k.kargo_sayisi, k.toplam, d.sikayet_sayisi
FROM   musteri m
JOIN   kargo k ON k.gonderen_id = m.musteri_id
JOIN   dert  d ON d.gonderen_id = m.musteri_id', NULL, NULL, 1),
  (N'14.3', 14, N'Boş günler de görünsün', N'SORGU', 0, N'WITH gunler (gun) AS (
  SELECT CAST(''2026-03-01'' AS date)
  UNION ALL
  SELECT DATEADD(day, 1, gun) FROM gunler
  WHERE  gun < ''2026-03-07''
)
SELECT d.gun, COUNT(g.gonderi_id) AS teslim
FROM   gunler d
LEFT   JOIN gonderi g ON g.teslim_tarihi >= d.gun AND g.teslim_tarihi < DATEADD(day, 1, d.gun)
GROUP  BY d.gun', NULL, NULL, 1);
INSERT INTO kontrol_sart VALUES
  (N'14.1', 1, 1, N'^\s*WITH\s', N'Sonuç tutuyor ama soru WITH ile yazmanı istiyor.');
INSERT INTO kontrol_ek VALUES
  (N'14.1', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 92, 4, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'14.1', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 92, 4, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'14.1', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 92, 4, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'14.1', 4, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9504, ''LK26954'', 4, ''Deneme 4'', 92, 4, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'14.1', 5, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9505, ''LK26955'', 4, ''Deneme 5'', 10, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'14.3', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, ''2026-03-01 00:00:00'')'),
  (N'14.3', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, ''2026-03-04 00:00:00'')'),
  (N'14.3', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, ''2026-03-07 23:59:59'')'),
  (N'14.3', 4, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9504, ''LK26954'', 4, ''Deneme 4'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, ''2026-03-08 00:00:00'')'),
  (N'14.3', 5, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9505, ''LK26955'', 4, ''Deneme 5'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, ''2026-02-28 23:59:59'')');
INSERT INTO kontrol_yanlis VALUES
  (N'14.1', 1, N'SELECT s.ad, x.adet FROM (SELECT cikis_sube_id, COUNT(*) AS adet FROM gonderi GROUP BY cikis_sube_id) x JOIN sube s ON s.sube_id = x.cikis_sube_id WHERE x.adet >= 8', N'Sonuç tutuyor ama soru WITH ile yazmanı istiyor.'),
  (N'14.1', 2, N'WITH x AS (SELECT cikis_sube_id, COUNT(*) AS adet FROM gonderi GROUP BY cikis_sube_id) SELECT s.ad, x.adet FROM x JOIN sube s ON s.sube_id = x.cikis_sube_id WHERE x.adet > 8', N'Tam 8 kargosu olan şubeler kaybolmuş. "En az 8" dediği için >=.'),
  (N'14.2', 1, N'SELECT m.ad, COUNT(DISTINCT g.gonderi_id) AS kargo_sayisi, SUM(g.ucret) AS toplam, COUNT(*) AS sikayet_sayisi FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id JOIN musteri m ON m.musteri_id = g.gonderen_id GROUP BY m.ad', N'Kargo sayısı yalnızca şikâyetli kargoları saymış. Kargoları ayrı bir parçada, şikâyetle birleştirmeden topla.'),
  (N'14.3', 1, N'WITH gunler (gun) AS (SELECT CAST(''2026-03-01'' AS date) UNION ALL SELECT DATEADD(day, 1, gun) FROM gunler WHERE gun < ''2026-03-07'') SELECT d.gun, COUNT(*) AS teslim FROM gunler d LEFT JOIN gonderi g ON g.teslim_tarihi >= d.gun AND g.teslim_tarihi < DATEADD(day, 1, d.gun) GROUP BY d.gun', N'Boş günlerde de 1 yazıyor. COUNT(*) satırı sayar, eşi olmayan gün de bir satırdır. Kargo numarasını say.'),
  (N'14.3', 2, N'SELECT CAST(teslim_tarihi AS date) AS gun, COUNT(*) AS teslim FROM gonderi WHERE teslim_tarihi >= ''2026-03-01'' AND teslim_tarihi < ''2026-03-08'' GROUP BY CAST(teslim_tarihi AS date)', N'Teslim olmayan günler listeden düşmüş. JOIN yerine LEFT JOIN gerekiyor.');

-- 15. bölüm
INSERT INTO kontrol_soru VALUES
  (N'15.1', 15, N'Hiç kargo vermemiş müşteriler', N'SORGU', 0, N'SELECT musteri_id FROM musteri
EXCEPT
SELECT gonderen_id FROM gonderi', NULL, NULL, 1),
  (N'15.2', 15, N'Telefon rehberi', N'SORGU', 0, N'SELECT ad + '' '' + soyad AS ad, ''Çalışan'' AS kim
FROM   calisan
UNION ALL
SELECT ad, ''Müşteri''
FROM   musteri', NULL, NULL, 1),
  (N'15.3', 15, N'Hem çıkış hem varış', N'SORGU', 0, N'SELECT cikis_sube_id AS sube_id FROM gonderi WHERE hizmet = ''HIZLI''
INTERSECT
SELECT varis_sube_id FROM gonderi WHERE hizmet = ''HIZLI''', NULL, NULL, 1),
  (N'15.4', 15, N'Tabloya toplam satırı eklemek', N'SORGU', 1, N'SELECT yontem, tutar
FROM  (SELECT 1 AS sira, yontem, SUM(tutar) AS tutar FROM odeme GROUP BY yontem
       UNION ALL
       SELECT 2, ''TOPLAM'', SUM(tutar) FROM odeme) t
ORDER  BY sira, yontem', NULL, NULL, 1);
INSERT INTO kontrol_sart VALUES
  (N'15.1', 1, 1, N'\sEXCEPT\s', N'Sonuç doğru ama bu soruda EXCEPT kullanman isteniyor.');
INSERT INTO kontrol_ek VALUES
  (N'15.3', 1, N'INSERT INTO sube (sube_id, ad, sehir, bolge, acilis) VALUES (951, ''Deneme 1'', ''Konya'', ''İç Anadolu'', ''2021-06-07'')'),
  (N'15.3', 2, N'INSERT INTO sube (sube_id, ad, sehir, bolge, acilis) VALUES (952, ''Deneme 2'', ''Konya'', ''İç Anadolu'', ''2021-06-07'')'),
  (N'15.3', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 951, 4, ''HIZLI'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'15.3', 4, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 951, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'15.3', 5, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 4, 952, ''HIZLI'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'15.3', 6, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9504, ''LK26954'', 4, ''Deneme 4'', 952, 4, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'15.4', 1, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9501, 1002, ''VERESIYE'', 75, ''2026-03-20 10:00:00'')');
INSERT INTO kontrol_yanlis VALUES
  (N'15.1', 1, N'SELECT gonderen_id AS musteri_id FROM gonderi EXCEPT SELECT musteri_id FROM musteri', N'Hiç satır gelmez, çünkü yönü ters: her gönderen zaten müşteri.'),
  (N'15.2', 1, N'SELECT ad, ''Çalışan'' AS kim FROM calisan UNION ALL SELECT ad, ''Müşteri'' FROM musteri', N'Çalışanların soyadı eksik.'),
  (N'15.2', 2, N'SELECT ad + '' '' + soyad AS ad, ''Çalışan'' AS kim FROM calisan UNION SELECT ad, ''Müşteri'' FROM musteri', N'UNION aynı satırları teke indirir. Aynı adda iki müşteri varsa rehberde yalnızca biri kalır. UNION ALL yaz.'),
  (N'15.3', 1, N'SELECT cikis_sube_id AS sube_id FROM gonderi WHERE hizmet = ''HIZLI'' UNION SELECT varis_sube_id FROM gonderi WHERE hizmet = ''HIZLI''', N'Bu, ikisinden en az birinde olanlar. Ortak olanlar için INTERSECT gerekir.'),
  (N'15.3', 2, N'SELECT cikis_sube_id AS sube_id FROM gonderi WHERE hizmet = ''HIZLI'' INTERSECT SELECT varis_sube_id FROM gonderi', N'Hizmet koşulu yalnızca ilk listede var. İki SELECT birbirinden habersiz çalışır, koşulu ikincisine de yaz.'),
  (N'15.4', 1, N'SELECT yontem, SUM(tutar) AS tutar FROM odeme GROUP BY yontem UNION ALL SELECT ''TOPLAM'', SUM(tutar) FROM odeme ORDER BY yontem', N'TOPLAM şimdilik altta, çünkü alfabede H, K ve N''den sonra geliyor. Yarın VERESIYE diye bir yöntem eklenince araya girer. Sırayı kendin ver.'),
  (N'15.4', 2, N'SELECT yontem, SUM(tutar) AS tutar FROM odeme GROUP BY yontem ORDER BY yontem', N'TOPLAM satırı yok. Aynı tablodan gruplamadan bir toplam daha alıp UNION ALL ile ekle.');

-- 16. bölüm
INSERT INTO kontrol_soru VALUES
  (N'16.1', 16, N'OR''u düzelt', N'SORGU', 0, N'SELECT m.ad, m.sehir
FROM   musteri m
WHERE  (m.sehir = ''İstanbul'' OR m.sehir = ''Ankara'')
AND    m.tip = ''KURUMSAL''
AND    EXISTS (SELECT 1 FROM gonderi g WHERE g.gonderen_id = m.musteri_id)', NULL, NULL, 1),
  (N'16.2', 16, N'Şişen toplamı düzelt', N'SORGU', 0, N'SELECT m.ad, SUM(g.ucret) AS ucret, COALESCE(SUM(o.tutar), 0) AS odenen
FROM   musteri m
JOIN   gonderi g ON g.gonderen_id = m.musteri_id
LEFT   JOIN (SELECT gonderi_id, SUM(tutar) AS tutar
             FROM   odeme
             GROUP  BY gonderi_id) o ON o.gonderi_id = g.gonderi_id
GROUP  BY m.musteri_id, m.ad', NULL, NULL, 1),
  (N'16.3', 16, N'Raporu sen yaz', N'SORGU', 0, N'SELECT c.ad,
       COALESCE(t.toplam, 0) AS toplam,
       COALESCE(t.gec, 0)    AS gec,
       CASE
         WHEN t.toplam IS NULL      THEN ''Yeni''
         WHEN t.gec = 0             THEN ''Hep zamanında''
         WHEN t.gec * 2 > t.toplam THEN ''Görüş''
         ELSE ''Normal''
       END AS yorum
FROM   calisan c
LEFT   JOIN (SELECT kurye_id,
                    COUNT(*) AS toplam,
                    COUNT(CASE WHEN CAST(teslim_tarihi AS date) > soz_tarihi THEN 1 END) AS gec
             FROM   gonderi
             GROUP  BY kurye_id) t ON t.kurye_id = c.calisan_id
WHERE  c.gorev = ''Kurye''', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'16.1', 1, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (951, ''Deneme 1'', ''BIREYSEL'', ''İstanbul'', ''0533 000 95 01'', ''2023-05-08'')'),
  (N'16.1', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 951, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'16.1', 3, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (952, ''Deneme 2'', ''KURUMSAL'', ''Ankara'', ''0533 000 95 02'', ''2023-05-08'')'),
  (N'16.1', 4, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (953, ''Deneme 3'', ''KURUMSAL'', ''İstanbul'', ''0533 000 95 03'', ''2023-05-08'')'),
  (N'16.3', 1, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (951, ''Yarı'', ''Kişi 1'', ''Kurye'', 4, 105, 51000, ''2023-05-08'')'),
  (N'16.3', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, kurye_id, teslim_tarihi) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-10'', 140, 951, ''2026-03-10 18:00:00'')'),
  (N'16.3', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, kurye_id, teslim_tarihi) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-10'', 140, 951, ''2026-03-11 09:00:00'')'),
  (N'16.3', 4, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (952, ''Çoğu'', ''Kişi 2'', ''Kurye'', 4, 105, 51000, ''2023-05-08'')'),
  (N'16.3', 5, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, kurye_id, teslim_tarihi) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-10'', 140, 952, ''2026-03-10 18:00:00'')'),
  (N'16.3', 6, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, kurye_id, teslim_tarihi) VALUES (9504, ''LK26954'', 4, ''Deneme 4'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-10'', 140, 952, ''2026-03-11 09:00:00'')'),
  (N'16.3', 7, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, kurye_id, teslim_tarihi) VALUES (9505, ''LK26955'', 4, ''Deneme 5'', 4, 6, ''STANDART'', 10, 10, ''TESLIM'', ''2026-03-20 10:00:00'', ''2026-03-10'', 140, 952, ''2026-03-12 09:00:00'')');
INSERT INTO kontrol_yanlis VALUES
  (N'16.1', 1, N'SELECT m.ad, m.sehir FROM musteri m WHERE m.sehir = ''İstanbul'' OR m.sehir = ''Ankara'' AND m.tip = ''KURUMSAL'' AND EXISTS (SELECT 1 FROM gonderi g WHERE g.gonderen_id = m.musteri_id)', N'İstanbul''daki müşterilerin hepsi geliyor, tip ve kargo koşulu onlara uygulanmıyor. OR''lu iki koşulu paranteze al.'),
  (N'16.2', 1, N'SELECT m.ad, SUM(g.ucret) AS ucret, COALESCE(SUM(o.tutar), 0) AS odenen FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id GROUP BY m.musteri_id, m.ad', N'İki parçada ödenen 1006 ve 1034 numaralı kargoların ücreti iki kere toplanıyor. Ödemeleri birleştirmeden önce kargo başına topla.'),
  (N'16.2', 2, N'SELECT m.ad, SUM(DISTINCT g.ucret) AS ucret, COALESCE(SUM(o.tutar), 0) AS odenen FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id GROUP BY m.musteri_id, m.ad', N'SUM(DISTINCT ...) farklı değerleri toplar. Müşterinin aynı ücretli iki kargosu varsa biri kaybolur. Çoğalmayı en baştan önle.'),
  (N'16.3', 1, N'SELECT c.ad, t.toplam, t.gec, CASE WHEN t.toplam IS NULL THEN ''Yeni'' WHEN t.gec = 0 THEN ''Hep zamanında'' WHEN t.gec * 2 > t.toplam THEN ''Görüş'' ELSE ''Normal'' END AS yorum FROM calisan c LEFT JOIN (SELECT kurye_id, COUNT(*) AS toplam, COUNT(CASE WHEN CAST(teslim_tarihi AS date) > soz_tarihi THEN 1 END) AS gec FROM gonderi GROUP BY kurye_id) t ON t.kurye_id = c.calisan_id WHERE c.gorev = ''Kurye''', N'Kargosu olmayan kuryelerde sayılar boş. COALESCE ile 0 yap.'),
  (N'16.3', 2, N'SELECT c.ad, COALESCE(t.toplam, 0) AS toplam, COALESCE(t.gec, 0) AS gec, CASE WHEN t.toplam IS NULL THEN ''Yeni'' WHEN t.gec = 0 THEN ''Hep zamanında'' WHEN t.gec * 2 >= t.toplam THEN ''Görüş'' ELSE ''Normal'' END AS yorum FROM calisan c LEFT JOIN (SELECT kurye_id, COUNT(*) AS toplam, COUNT(CASE WHEN CAST(teslim_tarihi AS date) > soz_tarihi THEN 1 END) AS gec FROM gonderi GROUP BY kurye_id) t ON t.kurye_id = c.calisan_id WHERE c.gorev = ''Kurye''', N'Kargolarının tam yarısı geç olan kurye Görüş çıkıyor. "Yarısından fazlası" dediği için > olmalı.'),
  (N'16.3', 3, N'SELECT c.ad, COALESCE(t.toplam, 0) AS toplam, COALESCE(t.gec, 0) AS gec, CASE WHEN t.toplam IS NULL THEN ''Yeni'' WHEN t.gec = 0 THEN ''Hep zamanında'' WHEN t.gec * 2 > t.toplam THEN ''Görüş'' ELSE ''Normal'' END AS yorum FROM calisan c LEFT JOIN (SELECT kurye_id, COUNT(*) AS toplam, COUNT(CASE WHEN teslim_tarihi > soz_tarihi THEN 1 END) AS gec FROM gonderi GROUP BY kurye_id) t ON t.kurye_id = c.calisan_id WHERE c.gorev = ''Kurye''', N'Söz verilen gün teslim edilenler de geç sayılmış. teslim_tarihi içinde saat var, CAST(... AS date) ile güne indir.');

-- 17. bölüm
INSERT INTO kontrol_soru VALUES
  (N'17.1', 17, N'Son hareket', N'SORGU', 0, N'SELECT gonderi_id, islem, zaman
FROM  (SELECT gonderi_id, islem, zaman,
              ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman DESC) AS sira
       FROM   hareket
       WHERE  gonderi_id >= 1050) t
WHERE  sira = 1', NULL, NULL, 1),
  (N'17.2', 17, N'Görevinde en çok kazananlar', N'SORGU', 0, N'SELECT gorev, ad, maas
FROM  (SELECT gorev, ad, maas,
              RANK() OVER (PARTITION BY gorev ORDER BY maas DESC) AS sira
       FROM   calisan) t
WHERE  sira = 1', NULL, NULL, 1),
  (N'17.3', 17, N'Müşterinin payı', N'SORGU', 0, N'SELECT gonderen_id,
       SUM(ucret)                                             AS toplam,
       CAST(100 * SUM(ucret) / SUM(SUM(ucret)) OVER () AS decimal(10,1))   AS yuzde
FROM   gonderi
GROUP  BY gonderen_id', NULL, NULL, 1),
  (N'17.4', 17, N'İlk kargosu neydi?', N'SORGU', 0, N'SELECT gonderen_id, gonderi_id, kabul_tarihi, toplam
FROM  (SELECT gonderen_id, gonderi_id, kabul_tarihi,
              ROW_NUMBER() OVER (PARTITION BY gonderen_id ORDER BY kabul_tarihi) AS sira,
              COUNT(*)     OVER (PARTITION BY gonderen_id)                       AS toplam
       FROM   gonderi) t
WHERE  sira = 1', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'17.2', 1, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (951, ''Eşit'', ''Kişi 1'', ''Kurye'', 4, 105, 54000, ''2023-05-08'')'),
  (N'17.2', 2, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (952, ''Eşit'', ''Kişi 2'', ''Kurye'', 4, 105, 54000, ''2023-05-08'')'),
  (N'17.2', 3, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (953, ''Ortak'', ''Kişi 3'', ''Şube Müdürü'', 4, 105, 92000, ''2023-05-08'')');
INSERT INTO kontrol_yanlis VALUES
  (N'17.1', 1, N'SELECT gonderi_id, islem, zaman FROM (SELECT gonderi_id, islem, zaman, ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman) AS sira FROM hareket WHERE gonderi_id >= 1050) t WHERE sira = 1', N'Bunlar kargoların ilk hareketi. Sıralamayı DESC yap.'),
  (N'17.1', 2, N'SELECT gonderi_id, islem, zaman FROM (SELECT gonderi_id, islem, zaman, ROW_NUMBER() OVER (ORDER BY zaman DESC) AS sira FROM hareket WHERE gonderi_id >= 1050) t WHERE sira = 1', N'Tek satır gelmiş: PARTITION BY olmadığı için bütün kargolar tek kova sayılmış.'),
  (N'17.2', 1, N'SELECT gorev, ad, maas FROM (SELECT gorev, ad, maas, RANK() OVER (PARTITION BY gorev ORDER BY maas) AS sira FROM calisan) t WHERE sira = 1', N'En düşük maaşlılar gelmiş, sıralama ters.'),
  (N'17.2', 2, N'SELECT gorev, ad, maas FROM (SELECT gorev, ad, maas, ROW_NUMBER() OVER (PARTITION BY gorev ORDER BY maas DESC) AS sira FROM calisan) t WHERE sira = 1', N'Aynı en yüksek maaşı alan iki kişiden yalnızca biri geliyor. ROW_NUMBER eşitlere de ayrı numara verir, RANK aynı numarayı verir.'),
  (N'17.3', 1, N'SELECT gonderen_id, SUM(ucret) AS toplam, CAST(SUM(ucret) / SUM(SUM(ucret)) OVER () AS decimal(10,1)) AS yuzde FROM gonderi GROUP BY gonderen_id', N'100 ile çarpılmamış, yüzde değil oran çıkmış.'),
  (N'17.4', 1, N'SELECT gonderen_id, gonderi_id, kabul_tarihi, toplam FROM (SELECT gonderen_id, gonderi_id, kabul_tarihi, ROW_NUMBER() OVER (PARTITION BY gonderen_id ORDER BY kabul_tarihi) AS sira, COUNT(*) OVER (PARTITION BY gonderen_id ORDER BY kabul_tarihi) AS toplam FROM gonderi) t WHERE sira = 1', N'COUNT(*) OVER içine ORDER BY yazınca sayı o satıra kadar olanları verir, bu yüzden hepsi 1 çıktı. Bir sonraki bölümün konusu.');

-- 18. bölüm
INSERT INTO kontrol_soru VALUES
  (N'18.1', 18, N'Kargolar arası gün', N'SORGU', 0, N'SELECT gonderi_id, kabul_tarihi,
       DATEDIFF(day, LAG(kabul_tarihi) OVER (ORDER BY kabul_tarihi), kabul_tarihi) AS ara
FROM   gonderi
WHERE  gonderen_id = 4', NULL, NULL, 1),
  (N'18.2', 18, N'Birikmiş ödeme', N'SORGU', 0, N'SELECT odeme_id, odeme_tarihi, tutar,
       SUM(tutar) OVER (ORDER BY odeme_tarihi, odeme_id) AS birikmis
FROM   odeme
WHERE  odeme_tarihi >= ''2026-03-01''
AND    odeme_tarihi <  ''2026-04-01''', NULL, NULL, 1),
  (N'18.3', 18, N'Geçen aya göre', N'SORGU', 0, N'SELECT cikis_sube_id, ay, ciro,
       LAG(ciro) OVER (PARTITION BY cikis_sube_id ORDER BY ay)        AS onceki,
       ciro - LAG(ciro) OVER (PARTITION BY cikis_sube_id ORDER BY ay) AS fark
FROM  (SELECT cikis_sube_id, CAST(DATETRUNC(month, kabul_tarihi) AS date) AS ay, SUM(ucret) AS ciro
       FROM   gonderi
       GROUP  BY cikis_sube_id, CAST(DATETRUNC(month, kabul_tarihi) AS date)) t', NULL, NULL, 1),
  (N'18.4', 18, N'En uzun bekleyiş', N'SORGU', 1, N'SELECT TOP (5) gonderi_id, islem, saat
FROM  (SELECT gonderi_id, islem,
              CAST(DATEDIFF(second, LAG(zaman) OVER (PARTITION BY gonderi_id ORDER BY zaman), zaman) / 3600.0 AS decimal(10,1)) AS saat
       FROM   hareket) t
WHERE  saat IS NOT NULL
ORDER  BY saat DESC, gonderi_id', NULL, NULL, 1),
  (N'18.5', 18, N'Aralıksız teslim günleri', N'SORGU', 1, N'SELECT MIN(gun) AS baslangic, MAX(gun) AS bitis, COUNT(*) AS kac_gun
FROM  (SELECT gun, DATEADD(day, -ROW_NUMBER() OVER (ORDER BY gun), gun) AS ada
       FROM  (SELECT DISTINCT CAST(teslim_tarihi AS date) AS gun
              FROM   gonderi
              WHERE  teslim_tarihi IS NOT NULL) t) t
GROUP  BY ada
HAVING COUNT(*) >= 3
ORDER  BY baslangic', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'18.1', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-28 23:30:00'', ''2026-03-27'', 140)'),
  (N'18.1', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-29 00:30:00'', ''2026-03-27'', 140)'),
  (N'18.1', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9503, ''LK26953'', 4, ''Deneme 3'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-29 23:00:00'', ''2026-03-27'', 140)'),
  (N'18.2', 1, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9501, 1002, ''KART'', 50, ''2026-03-01 00:00:00'')'),
  (N'18.2', 2, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9502, 1002, ''KART'', 50, ''2026-04-01 00:00:00'')'),
  (N'18.2', 3, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9503, 1002, ''KART'', 50, ''2026-04-05 10:00:00'')'),
  (N'18.2', 4, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9504, 1002, ''KART'', 50, ''2026-03-31 14:00:00'')'),
  (N'18.2', 5, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9505, 1002, ''KART'', 50, ''2026-03-31 14:00:00'')'),
  (N'18.4', 1, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9501, 9006, 4, ''VARIS'', ''2026-04-20 00:00:00'')'),
  (N'18.4', 2, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9502, 9002, 4, ''IADE'', ''2026-02-27 09:00:00'')');
INSERT INTO kontrol_yanlis VALUES
  (N'18.1', 1, N'SELECT gonderi_id, kabul_tarihi, DATEDIFF(day, kabul_tarihi, LEAD(kabul_tarihi) OVER (ORDER BY kabul_tarihi)) AS ara FROM gonderi WHERE gonderen_id = 4', N'Bir sonraki kargoya bakmışsın. LEAD değil LAG.'),
  (N'18.1', 2, N'SELECT gonderi_id, kabul_tarihi, ara FROM (SELECT gonderen_id, gonderi_id, kabul_tarihi, DATEDIFF(day, LAG(kabul_tarihi) OVER (ORDER BY kabul_tarihi), kabul_tarihi) AS ara FROM gonderi) t WHERE gonderen_id = 4', N'Bütün müşterilerin kargoları üzerinden hesaplanmış: önceki kargo başka müşterinin olabilir.'),
  (N'18.1', 3, N'SELECT gonderi_id, kabul_tarihi, DATEDIFF(hour, LAG(kabul_tarihi) OVER (ORDER BY kabul_tarihi), kabul_tarihi) / 24 AS ara FROM gonderi WHERE gonderen_id = 4', N'Geçen saati 24''e bölmüşsün, saatler işe karışmış. Akşam 23.30 ile ertesi gün 00.30 arası 0 çıkıyor. Takvim gününü DATEDIFF(day, ...) sayar.'),
  (N'18.2', 1, N'SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER () AS birikmis FROM odeme WHERE odeme_tarihi >= ''2026-03-01'' AND odeme_tarihi < ''2026-04-01''', N'Her satırda ayın genel toplamı var. Birikmesi için pencereye ORDER BY gerekir.'),
  (N'18.2', 2, N'SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER (ORDER BY odeme_tarihi, odeme_id) AS birikmis FROM odeme WHERE odeme_tarihi >= ''2026-03-01''', N'Üst sınır yok: Nisan''ın ödemeleri de listeye girer. Bugünkü tabloda Nisan olmadığı için fark etmedin.'),
  (N'18.2', 3, N'SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER (ORDER BY odeme_tarihi) AS birikmis FROM odeme WHERE odeme_tarihi >= ''2026-03-01'' AND odeme_tarihi < ''2026-04-01''', N'Aynı anda yapılmış iki ödemede ikisine de aynı toplam yazılıyor. Sıranın sonuna odeme_id ekle.'),
  (N'18.2', 4, N'SELECT * FROM (SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER (ORDER BY odeme_tarihi, odeme_id) AS birikmis FROM odeme) t WHERE odeme_tarihi >= ''2026-03-01'' AND odeme_tarihi < ''2026-04-01''', N'Biriken tutar Ocak''tan başlıyor. Önce Mart''ı süz, pencere yalnızca kalan satırları görsün.'),
  (N'18.3', 1, N'SELECT cikis_sube_id, ay, ciro, LAG(ciro) OVER (ORDER BY cikis_sube_id, ay) AS onceki, ciro - LAG(ciro) OVER (ORDER BY cikis_sube_id, ay) AS fark FROM (SELECT cikis_sube_id, CAST(DATETRUNC(month, kabul_tarihi) AS date) AS ay, SUM(ucret) AS ciro FROM gonderi GROUP BY cikis_sube_id, CAST(DATETRUNC(month, kabul_tarihi) AS date)) t', N'Şubeler birbirine karışmış: bir şubenin ilk ayı, başka şubenin son ayıyla karşılaştırılıyor. PARTITION BY ekle.'),
  (N'18.4', 1, N'SELECT TOP (5) gonderi_id, islem, saat FROM (SELECT gonderi_id, islem, CAST(DATEDIFF(second, LAG(zaman) OVER (PARTITION BY gonderi_id ORDER BY zaman), zaman) / 86400.0 AS decimal(10,1)) AS saat FROM hareket) t WHERE saat IS NOT NULL ORDER BY saat DESC, gonderi_id', N'Fark gün olarak çıkmış. Saniyeyi 86400''e değil 3600''e böl.'),
  (N'18.5', 1, N'SELECT MIN(gun) AS baslangic, MAX(gun) AS bitis, COUNT(*) AS kac_gun FROM (SELECT gun, DATEADD(day, -ROW_NUMBER() OVER (ORDER BY gun), gun) AS ada FROM (SELECT CAST(teslim_tarihi AS date) AS gun FROM gonderi WHERE teslim_tarihi IS NOT NULL) t) t GROUP BY ada HAVING COUNT(*) >= 3 ORDER BY baslangic', N'Aynı gün iki teslimat varsa o gün iki kez sayılıyor ve seri bölünüyor. Önce DISTINCT ile günleri tekille.'),
  (N'18.5', 2, N'SELECT MIN(gun) AS baslangic, MAX(gun) AS bitis, COUNT(*) AS kac_gun FROM (SELECT gun, DATEADD(day, -ROW_NUMBER() OVER (ORDER BY gun), gun) AS ada FROM (SELECT DISTINCT CAST(teslim_tarihi AS date) AS gun FROM gonderi WHERE teslim_tarihi IS NOT NULL) t) t GROUP BY ada ORDER BY baslangic', N'Üç günden kısa seriler de gelmiş. HAVING COUNT(*) >= 3 ekle.');

-- 19. bölüm
INSERT INTO kontrol_soru VALUES
  (N'19.1', 19, N'Yönteme göre ödeme raporu', N'SORGU', 0, N'SELECT FORMAT(odeme_tarihi, ''yyyy-MM'') AS ay, yontem, SUM(tutar) AS toplam
FROM   odeme
GROUP  BY ROLLUP (FORMAT(odeme_tarihi, ''yyyy-MM''), yontem)', NULL, NULL, 1),
  (N'19.2', 19, N'Durumlar yan yana', N'SORGU', 0, N'SELECT hizmet,
       COUNT(CASE WHEN durum = ''TESLIM'' THEN 1 END) AS teslim,
       COUNT(CASE WHEN durum = ''IADE'' THEN 1 END)   AS iade,
       COUNT(CASE WHEN durum = ''YOLDA'' THEN 1 END)  AS yolda
FROM   gonderi
GROUP  BY hizmet', NULL, NULL, 1),
  (N'19.3', 19, N'Kargonun izi', N'SORGU', 0, N'SELECT gonderi_id,
       STRING_AGG(islem, '' > '') WITHIN GROUP (ORDER BY zaman) AS iz
FROM   hareket
WHERE  gonderi_id <= 1010
GROUP  BY gonderi_id', NULL, NULL, 1),
  (N'19.4', 19, N'Bölge karnesi', N'SORGU', 0, N'WITH sayi AS (
  SELECT s.bolge, COUNT(*) AS kargo,
         COUNT(CASE WHEN g.durum = ''IADE'' THEN 1 END) AS iade
  FROM   gonderi g
  JOIN   sube s ON s.sube_id = g.cikis_sube_id
  GROUP  BY s.bolge
), tekil AS (
  SELECT DISTINCT s.bolge, m.sehir
  FROM   gonderi g
  JOIN   sube s    ON s.sube_id    = g.cikis_sube_id
  JOIN   musteri m ON m.musteri_id = g.gonderen_id
), liste AS (
  SELECT bolge, STRING_AGG(sehir, '', '') WITHIN GROUP (ORDER BY sehir) AS sehirler
  FROM   tekil
  GROUP  BY bolge
)
SELECT y.bolge, y.kargo, y.iade, l.sehirler
FROM   sayi y
JOIN   liste l ON l.bolge = y.bolge', NULL, NULL, 1),
  (N'19.5', 19, N'Son hareketi', N'SORGU', 0, N'SELECT gonderi_id,
       COUNT(*)   AS adet,
       MAX(zaman) AS son_zaman,
       MAX(CASE WHEN sira = 1 THEN islem END) AS son_islem
FROM  (SELECT gonderi_id, islem, zaman,
              ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman DESC) AS sira
       FROM   hareket
       WHERE  gonderi_id >= 1040) t
GROUP  BY gonderi_id', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'19.3', 1, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9501, 1005, 4, ''ARAMA'', ''2026-03-25 10:00:00'')'),
  (N'19.3', 2, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9502, 1005, 4, ''NOT'', ''2026-03-24 10:00:00'')');
INSERT INTO kontrol_yanlis VALUES
  (N'19.1', 1, N'SELECT FORMAT(odeme_tarihi, ''yyyy-MM'') AS ay, yontem, SUM(tutar) AS toplam FROM odeme GROUP BY FORMAT(odeme_tarihi, ''yyyy-MM''), yontem', N'Ara toplamlar yok. ROLLUP eklemeyi unutmuşsun.'),
  (N'19.1', 2, N'SELECT FORMAT(odeme_tarihi, ''yyyy-MM'') AS ay, yontem, SUM(tutar) AS toplam FROM odeme GROUP BY ROLLUP (yontem, FORMAT(odeme_tarihi, ''yyyy-MM''))', N'Ay toplamları yerine yöntem toplamları gelmiş. ROLLUP sağdan düşürür, sütunların yerini değiştir.'),
  (N'19.1', 3, N'SELECT FORMAT(odeme_tarihi, ''yyyy-MM'') AS ay, yontem, SUM(tutar) AS toplam FROM odeme GROUP BY CUBE (FORMAT(odeme_tarihi, ''yyyy-MM''), yontem)', N'Fazladan yöntem toplamları var. CUBE değil ROLLUP.'),
  (N'19.2', 1, N'SELECT hizmet, SUM(CASE durum WHEN ''TESLIM'' THEN 1 END) AS teslim, SUM(CASE durum WHEN ''IADE'' THEN 1 END) AS iade, SUM(CASE durum WHEN ''YOLDA'' THEN 1 END) AS yolda FROM gonderi GROUP BY hizmet', N'Olmayanlarda 0 yerine NULL var. SUM(CASE ... END) yerine COUNT(CASE ... END) yaz ya da ELSE 0 ekle.'),
  (N'19.3', 1, N'SELECT gonderi_id, STRING_AGG(islem, '' > '') WITHIN GROUP (ORDER BY islem) AS iz FROM hareket WHERE gonderi_id <= 1010 GROUP BY gonderi_id', N'Adımlar zamana göre değil alfabeye göre dizilmiş. Parantezin içinde ORDER BY zaman olmalı.'),
  (N'19.4', 1, N'SELECT s.bolge, COUNT(*) AS kargo, COUNT(CASE WHEN g.durum = ''IADE'' THEN 1 END) AS iade, STRING_AGG(m.sehir, '', '') WITHIN GROUP (ORDER BY m.sehir) AS sehirler FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id JOIN musteri m ON m.musteri_id = g.gonderen_id GROUP BY s.bolge', N'Şehirler tekrar ediyor. Önce iç sorguda DISTINCT ile tekille.'),
  (N'19.4', 2, N'SELECT s.bolge, COUNT(*) AS kargo, COUNT(CASE WHEN g.durum = ''IADE'' THEN 1 ELSE 0 END) AS iade, (SELECT STRING_AGG(x.sehir, '', '') WITHIN GROUP (ORDER BY x.sehir) FROM (SELECT DISTINCT m.sehir FROM gonderi g2 JOIN sube s2 ON s2.sube_id = g2.cikis_sube_id JOIN musteri m ON m.musteri_id = g2.gonderen_id WHERE s2.bolge = s.bolge) x) AS sehirler FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id GROUP BY s.bolge', N'İade sayısı kargo sayısıyla aynı. COUNT(CASE ... ELSE 0 END) sıfırları da sayar, ELSE kısmını sil.'),
  (N'19.5', 1, N'SELECT gonderi_id, COUNT(*) AS adet, MAX(zaman) AS son_zaman, MAX(islem) AS son_islem FROM hareket WHERE gonderi_id >= 1040 GROUP BY gonderi_id', N'son_islem alfabede sonda olan işlem. Hareketleri zamana göre numaralayıp 1 numaranın işlemini alman gerekiyor.'),
  (N'19.5', 2, N'SELECT gonderi_id, COUNT(*) AS adet, MAX(zaman) AS son_zaman, MAX(CASE WHEN sira = 1 THEN islem END) AS son_islem FROM (SELECT gonderi_id, islem, zaman, ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman) AS sira FROM hareket WHERE gonderi_id >= 1040) t GROUP BY gonderi_id', N'Bu, ilk hareketin işlemi. Numarayı DESC ile yeniden eskiye ver.');

-- 20. bölüm
INSERT INTO kontrol_soru VALUES
  (N'20.1', 20, N'Şube ağacı', N'SORGU', 0, N'WITH agac AS (
  SELECT sube_id, ad, 1 AS kat
  FROM   sube
  WHERE  ust_sube_id IS NULL
  UNION ALL
  SELECT s.sube_id, s.ad, a.kat + 1
  FROM   sube s
  JOIN   agac a ON s.ust_sube_id = a.sube_id
)
SELECT ad, kat
FROM   agac', NULL, NULL, 1),
  (N'20.2', 20, N'Oya''nın patronları', N'SORGU', 0, N'WITH zincir AS (
  SELECT ad, soyad, gorev, yonetici_id, 1 AS kat
  FROM   calisan
  WHERE  calisan_id = 112
  UNION ALL
  SELECT c.ad, c.soyad, c.gorev, c.yonetici_id, z.kat + 1
  FROM   calisan c
  JOIN   zincir z ON c.calisan_id = z.yonetici_id
)
SELECT ad, soyad, gorev
FROM   zincir
WHERE  kat > 1', NULL, NULL, 1),
  (N'20.3', 20, N'Kimin altında kaç kişi?', N'SORGU', 0, N'WITH agac AS (
  SELECT calisan_id, ad AS kok, 1 AS kat
  FROM   calisan
  WHERE  gorev = ''Bölge Müdürü''
  UNION ALL
  SELECT c.calisan_id, a.kok, a.kat + 1
  FROM   calisan c
  JOIN   agac a ON c.yonetici_id = a.calisan_id
)
SELECT kok AS ad, COUNT(*) AS ekip
FROM   agac
WHERE  kat > 1
GROUP  BY kok', NULL, NULL, 1),
  (N'20.4', 20, N'Boş günler', N'SORGU', 0, N'SELECT gun
FROM  (SELECT DATEADD(day, value, CAST(''2026-03-01'' AS date)) AS gun
       FROM   GENERATE_SERIES(0, 25)) t
WHERE  NOT EXISTS (SELECT 1 FROM gonderi g WHERE CAST(g.kabul_tarihi AS date) = t.gun)', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'20.1', 1, N'INSERT INTO sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id) VALUES (951, ''Alt şube'', ''Konya'', ''İç Anadolu'', ''2021-06-07'', 10)'),
  (N'20.1', 2, N'INSERT INTO sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id) VALUES (952, ''Altın altı'', ''Konya'', ''İç Anadolu'', ''2021-06-07'', 951)'),
  (N'20.2', 1, N'UPDATE calisan SET yonetici_id = 106 WHERE calisan_id IN (111, 113)'),
  (N'20.2', 2, N'UPDATE calisan SET yonetici_id = 104 WHERE calisan_id = 105');
INSERT INTO kontrol_yanlis VALUES
  (N'20.1', 1, N'WITH agac AS (SELECT sube_id, ad, 1 AS kat FROM sube UNION ALL SELECT s.sube_id, s.ad, a.kat + 1 FROM sube s JOIN agac a ON s.ust_sube_id = a.sube_id) SELECT ad, kat FROM agac', N'Üst parçada koşul olmayınca her şube kök sayılır ve satırlar katlanır.'),
  (N'20.1', 2, N'WITH agac AS (SELECT sube_id, ust_sube_id, ad, 1 AS kat FROM sube WHERE ust_sube_id IS NULL UNION ALL SELECT s.sube_id, s.ust_sube_id, s.ad, a.kat + 1 FROM sube s JOIN agac a ON s.sube_id = a.ust_sube_id) SELECT ad, kat FROM agac', N'Yalnızca merkez geldi. ON ters: yukarı çıkmaya çalışıyorsun ama en tepedesin.'),
  (N'20.1', 3, N'WITH agac AS (SELECT sube_id, ad, 1 AS kat FROM sube WHERE ust_sube_id IS NULL UNION ALL SELECT s.sube_id, s.ad, 1 FROM sube s JOIN agac a ON s.ust_sube_id = a.sube_id) SELECT ad, kat FROM agac', N'Kat hep 1 kalmış. Alt parçada üsttekinin katına bir ekle: a.kat + 1.'),
  (N'20.2', 1, N'WITH z AS (SELECT ad, soyad, gorev, yonetici_id FROM calisan WHERE calisan_id = 112 UNION ALL SELECT c.ad, c.soyad, c.gorev, c.yonetici_id FROM calisan c JOIN z ON c.calisan_id = z.yonetici_id) SELECT ad, soyad, gorev FROM z', N'Oya''nın kendisi de listede. En altta WHERE kat > 1 ekle.'),
  (N'20.2', 2, N'SELECT ad, soyad, gorev FROM calisan WHERE calisan_id = (SELECT yonetici_id FROM calisan WHERE calisan_id = 112)', N'Yalnızca bir üstü gelmiş, sonuna kadar çıkman gerekiyor.'),
  (N'20.3', 1, N'WITH a AS (SELECT calisan_id, ad AS kok FROM calisan WHERE gorev = ''Bölge Müdürü'' UNION ALL SELECT c.calisan_id, a.kok FROM calisan c JOIN a ON c.yonetici_id = a.calisan_id) SELECT kok AS ad, COUNT(*) AS ekip FROM a GROUP BY kok', N'Müdürlerin kendisi de sayılmış, sayılar birer fazla.'),
  (N'20.3', 2, N'SELECT y.ad, COUNT(*) AS ekip FROM calisan y JOIN calisan c ON c.yonetici_id = y.calisan_id WHERE y.gorev = ''Bölge Müdürü'' GROUP BY y.ad', N'Yalnızca doğrudan bağlı olanlar sayılmış. Alt katlar için WITH gerekir.'),
  (N'20.4', 1, N'SELECT gun FROM (SELECT DATEADD(day, value, CAST(''2026-03-01'' AS date)) AS gun FROM GENERATE_SERIES(0, 25)) t WHERE NOT EXISTS (SELECT 1 FROM gonderi g WHERE g.kabul_tarihi = t.gun)', N'Saatler yüzünden hiçbir gün eşleşmemiş, bütün günler boş görünüyor. CAST(g.kabul_tarihi AS date) kullan.'),
  (N'20.4', 2, N'SELECT gun FROM (SELECT DATEADD(day, value, CAST(''2026-03-01'' AS date)) AS gun FROM GENERATE_SERIES(0, 25)) t WHERE EXISTS (SELECT 1 FROM gonderi g WHERE CAST(g.kabul_tarihi AS date) = t.gun)', N'Tam tersi: kargo olan günler.'),
  (N'20.4', 3, N'SELECT gun FROM (SELECT DATEADD(day, value, CAST(''2026-03-01'' AS date)) AS gun FROM GENERATE_SERIES(0, 26)) t WHERE NOT EXISTS (SELECT 1 FROM gonderi g WHERE CAST(g.kabul_tarihi AS date) = t.gun)', N'26 Mart eksik ya da bir gün fazla. GENERATE_SERIES(0, 25) tam 26 satır verir.');

-- 21. bölüm
INSERT INTO kontrol_soru VALUES
  (N'21.1', 21, N'Cep telefonu olanlar', N'SORGU', 0, N'SELECT ad, telefon
FROM   musteri
WHERE  REGEXP_REPLACE(REGEXP_REPLACE(telefon, ''[^0-9]'', ''''), ''^(90|0)'', '''') LIKE ''5%''', NULL, NULL, 1),
  (N'21.2', 21, N'Bozuk e-postalar', N'SORGU', 0, N'SELECT ad, eposta
FROM   musteri
WHERE  NOT REGEXP_LIKE(eposta, ''^[^@ ]+@[^@ ]+\.[^@ ]+$'')', NULL, NULL, 1),
  (N'21.3', 21, N'Alan adları', N'SORGU', 0, N'SELECT REGEXP_SUBSTR(eposta, ''[^@]+$'') AS alan, COUNT(*) AS kac
FROM   musteri
WHERE  eposta IS NOT NULL
GROUP  BY REGEXP_SUBSTR(eposta, ''[^@]+$'')', NULL, NULL, 1),
  (N'21.4', 21, N'Mesajdaki kargolar', N'SORGU', 0, N'SELECT g.takip_no, g.durum
FROM   REGEXP_MATCHES(''LK2600418, LK2600455 ve LK2600492 nerede kaldı?'', ''LK\d{7}'') m
JOIN   gonderi g ON g.takip_no = m.match_value', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'21.1', 1, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (951, ''Parantezli'', ''BIREYSEL'', ''Konya'', ''+90 (555) 000 00 00'', ''2023-05-08'')'),
  (N'21.1', 2, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (952, ''Sabit hat'', ''BIREYSEL'', ''Konya'', ''0312 555 00 00'', ''2023-05-08'')'),
  (N'21.1', 3, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (953, ''Bitişik'', ''BIREYSEL'', ''Konya'', ''905420000000'', ''2023-05-08'')'),
  (N'21.2', 1, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi, eposta) VALUES (951, ''İki kuyruklu'', ''BIREYSEL'', ''Konya'', ''0533 000 95 01'', ''2023-05-08'', ''iki@@posta.example'')'),
  (N'21.2', 2, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi, eposta) VALUES (952, ''Boşluklu'', ''BIREYSEL'', ''Konya'', ''0533 000 95 02'', ''2023-05-08'', ''bos luk@posta.example'')'),
  (N'21.2', 3, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi, eposta) VALUES (953, ''Adsız'', ''BIREYSEL'', ''Konya'', ''0533 000 95 03'', ''2023-05-08'', ''@posta.example'')'),
  (N'21.2', 4, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi, eposta) VALUES (954, ''Düzgün'', ''BIREYSEL'', ''Konya'', ''0533 000 95 04'', ''2023-05-08'', ''duz.gun@alt.posta.example'')');
INSERT INTO kontrol_yanlis VALUES
  (N'21.1', 1, N'SELECT ad, telefon FROM musteri WHERE telefon LIKE ''5%''', N'Başında 0 ya da +90 olanları kaçırmışsın. Önce temizle.'),
  (N'21.1', 2, N'SELECT ad, telefon FROM musteri WHERE REGEXP_LIKE(telefon, ''5'')', N'İçinde 5 geçen bütün numaralar gelmiş, sabit hatlar da var. Desenin başa bağlı olmalı.'),
  (N'21.1', 3, N'SELECT ad, telefon FROM musteri WHERE REGEXP_REPLACE(REGEXP_REPLACE(telefon, ''[^0-9]'', '''', 1, 1), ''^(90|0)'', '''') LIKE ''5%''', N'+90 ile ya da parantezli yazılanlar eksik. Karşılaştırmadan önce bütün işaretleri sil: REGEXP_REPLACE''in sonunda 1, 1 varsa yalnızca ilki silinir.'),
  (N'21.2', 1, N'SELECT ad, eposta FROM musteri WHERE REGEXP_LIKE(eposta, ''^[^@ ]+@[^@ ]+\.[^@ ]+$'')', N'Bunlar düzgün olanlar. Başa NOT koy.'),
  (N'21.2', 2, N'SELECT ad, eposta FROM musteri WHERE eposta IS NULL OR NOT REGEXP_LIKE(eposta, ''^[^@ ]+@[^@ ]+\.[^@ ]+$'')', N'E-postası hiç olmayanlar da gelmiş. İstenen yalnızca yazılmış ama bozuk olanlar.'),
  (N'21.2', 3, N'SELECT ad, eposta FROM musteri WHERE NOT REGEXP_LIKE(eposta, ''[^@ ]+@[^@ ]+\.[^@ ]+'')', N'Desenin başını ^, sonunu $ ile bağlamamışsın. İçinde doğru bir parça bulunan bozuk adresler de düzgün sayılıyor.'),
  (N'21.2', 4, N'SELECT ad, eposta FROM musteri WHERE eposta NOT LIKE ''%@%.%''', N'Yalnızca @ ve noktaya bakmak yetmez: iki@@posta.example ya da boşluklu bir adres de geçer. Parçaların içinde @ ve boşluk olmasın: [^@ ]+.'),
  (N'21.3', 1, N'SELECT REGEXP_SUBSTR(eposta, ''@.+$'') AS alan, COUNT(*) AS kac FROM musteri WHERE eposta IS NOT NULL GROUP BY REGEXP_SUBSTR(eposta, ''@.+$'')', N'@ işareti de gelmiş. Desene onu koyma.'),
  (N'21.3', 2, N'SELECT REGEXP_SUBSTR(eposta, ''[^@]+$'') AS alan, COUNT(*) AS kac FROM musteri GROUP BY REGEXP_SUBSTR(eposta, ''[^@]+$'')', N'E-postası olmayanlar da bir satır olmuş.'),
  (N'21.4', 1, N'SELECT takip_no, durum FROM gonderi WHERE takip_no = REGEXP_SUBSTR(''LK2600418, LK2600455 ve LK2600492 nerede kaldı?'', ''LK\d{7}'')', N'Yalnızca ilk numara bulunmuş. Hepsi için REGEXP_SUBSTR değil REGEXP_MATCHES kullan.');

-- 22. bölüm
INSERT INTO kontrol_soru VALUES
  (N'22.1', 22, N'Notu olan siparişler', N'SORGU', 0, N'SELECT siparis_id, JSON_VALUE(belge, ''$.musteri'') AS musteri
FROM   web_siparis
WHERE  JSON_PATH_EXISTS(belge, ''$.not'') = 1', NULL, NULL, 1),
  (N'22.2', 22, N'Paketleri say', N'SORGU', 0, N'SELECT s.siparis_id, COUNT(*) AS paket, SUM(p.desi) AS toplam_desi
FROM   web_siparis s
CROSS  APPLY OPENJSON(s.belge, ''$.paketler'') WITH (desi int ''$.desi'') p
GROUP  BY s.siparis_id', NULL, NULL, 1),
  (N'22.3', 22, N'Şube belgesi', N'SORGU', 0, N'SELECT JSON_OBJECT(''ad'': ad, ''sehir'': sehir) AS belge
FROM   sube
WHERE  bolge = ''Marmara''', NULL, NULL, 1);
INSERT INTO kontrol_ek VALUES
  (N'22.1', 1, N'INSERT INTO web_siparis VALUES (4, N''{"musteri": "Mavi Fincan", "sehir": "İzmir", "paketler": [{"desi": 1, "hizmet": "HIZLI", "not": "kırılır"}]}'')'),
  (N'22.1', 2, N'INSERT INTO web_siparis VALUES (5, N''{"musteri": "Burak Keskin", "sehir": "Ankara", "not": "Zile basmayın", "paketler": []}'')');
INSERT INTO kontrol_yanlis VALUES
  (N'22.1', 1, N'SELECT siparis_id, JSON_VALUE(belge, ''$.musteri'') AS musteri FROM web_siparis WHERE JSON_PATH_EXISTS(belge, ''$.not'') = 0', N'Bunlar notu olmayan siparişler.'),
  (N'22.1', 2, N'SELECT siparis_id, JSON_VALUE(belge, ''$.musteri'') AS musteri FROM web_siparis WHERE CAST(belge AS nvarchar(max)) LIKE ''%"not"%''', N'LIKE belgenin her yerinde arar, paketin üstündeki not da sayılır. Siparişin kendi alanı için $.not yoluna bak.'),
  (N'22.2', 1, N'SELECT s.siparis_id, COUNT(*) AS paket, SUM(p.desi) AS toplam_desi FROM web_siparis s CROSS APPLY OPENJSON(s.belge, ''$.paketler[0]'') WITH (desi int ''$.desi'') p GROUP BY s.siparis_id', N'Yalnızca ilk paketler sayılmış. Yol listenin kendisini göstersin: $.paketler, $.paketler[0] değil.'),
  (N'22.3', 1, N'SELECT JSON_ARRAY(ad, sehir) AS belge FROM sube WHERE bolge = ''Marmara''', N'Bu bir liste ([...]), nesne değil. JSON_ARRAY yerine JSON_OBJECT.'),
  (N'22.3', 2, N'SELECT JSON_OBJECT(''AD'': ad, ''SEHIR'': sehir) AS belge FROM sube WHERE bolge = ''Marmara''', N'Alan adları büyük harfle çıkmış. JSON''da "AD" ile "ad" farklıdır.');

-- 24. bölüm
INSERT INTO kontrol_soru VALUES
  (N'24.1', 24, N'Yeni şube', N'VERI', 0, NULL, NULL, N'SET @a = (SELECT COUNT(*) FROM deneme_sube); SET @b = 11; EXEC kontrol_motor.esit N''Tablodaki satır sayısı'', @a, @b;
SET @a = (SELECT COUNT(*) FROM deneme_sube WHERE sube_id = 20); SET @b = 1; EXEC kontrol_motor.esit N''20 numaralı şube'', @a, @b;
SET @d = CASE WHEN EXISTS (SELECT 1 FROM deneme_sube WHERE sube_id = 20 AND ad = N''Kaleiçi'' AND sehir = ''Antalya'' AND bolge = ''Akdeniz'' AND acilis = ''2026-06-01'' AND ust_sube_id = 3) THEN 1 ELSE 0 END; EXEC kontrol_motor.dogru N''Şubenin bilgileri tam tutmuyor: ad, şehir, bölge, açılış ya da bağlı olduğu şube farklı'', @d;', 1),
  (N'24.2', 24, N'Az kazanana zam', N'VERI', 0, NULL, NULL, N'SET @a = (SELECT COUNT(*) FROM deneme_calisan d JOIN calisan c ON c.calisan_id = d.calisan_id WHERE d.maas <> c.maas); SET @b = (SELECT COUNT(*) FROM calisan WHERE ayrilis IS NULL AND maas < 50000); EXEC kontrol_motor.esit N''Zam alan kişi sayısı'', @a, @b;
SET @a = (SELECT maas FROM deneme_calisan WHERE calisan_id = 122); SET @b = (SELECT maas FROM calisan WHERE calisan_id = 122); EXEC kontrol_motor.esit N''Ayrılmış çalışanın maaşı değişmemeli'', @a, @b;
SET @a = (SELECT maas FROM deneme_calisan WHERE calisan_id = 113); SET @b = 52920; EXEC kontrol_motor.esit N''Kaan''''ın yeni maaşı'', @a, @b;', 1),
  (N'24.3', 24, N'Hiç göndermeyenleri sil', N'VERI', 0, NULL, NULL, N'SET @a = (SELECT COUNT(*) FROM deneme_musteri); SET @b = 14; EXEC kontrol_motor.esit N''Kalan müşteri sayısı'', @a, @b;
SET @a = (SELECT COUNT(DISTINCT g.gonderen_id) FROM gonderi g WHERE NOT EXISTS (SELECT 1 FROM deneme_musteri m WHERE m.musteri_id = g.gonderen_id)); SET @b = 0; EXEC kontrol_motor.esit N''Kargosu olup silinen müşteri'', @a, @b;', 1),
  (N'24.4', 24, N'Ücreti tarifeden al', N'VERI', 0, NULL, NULL, N'SET @a = (SELECT COUNT(*) FROM deneme_gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id WHERE m.tip = ''KURUMSAL'' AND COALESCE(g.ucret, 0) <> 1); SET @b = 0; EXEC kontrol_motor.esit N''Kurumsal kargoların ücreti değişmemeli (hepsi 1 kalmalı)'', @a, @b;
SET @a = (SELECT COUNT(*) FROM deneme_gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust WHERE m.tip = ''BIREYSEL'' AND COALESCE(g.ucret, 0) <> t.fiyat); SET @b = 0; EXEC kontrol_motor.esit N''Tarifeye uymayan bireysel kargo sayısı'', @a, @b;', 1),
  (N'24.5', 24, N'Gelen listeyi yükle', N'VERI', 0, NULL, NULL, N'SET @a = (SELECT COUNT(*) FROM yeni_ucret); SET @b = 4; EXEC kontrol_motor.esit N''Yüklenen satır sayısı'', @a, @b;
SET @a = (SELECT ucret FROM yeni_ucret WHERE musteri_id = 3); SET @b = 95; EXEC kontrol_motor.esit N''3 numaralı müşterinin ücreti'', @a, @b;
SET @a = (SELECT COUNT(*) FROM bozuk_ucret); SET @b = 2; EXEC kontrol_motor.esit N''Kenara yazılan bozuk satır sayısı'', @a, @b;', 1);

-- 25. bölüm
INSERT INTO kontrol_soru VALUES
  (N'25.1', 25, N'Müşteri listesini işle', N'VERI', 0, NULL, NULL, N'SET @a = (SELECT COUNT(*) FROM deneme_musteri); SET @b = 19; EXEC kontrol_motor.esit N''Satır sayısı'', @a, @b;
SET @a = (SELECT COUNT(*) FROM deneme_musteri d JOIN gelen_musteri g ON g.musteri_id = d.musteri_id AND g.telefon = d.telefon); SET @b = 3; EXEC kontrol_motor.esit N''Telefonu güncellenen müşteri'', @a, @b;
SET @a = (SELECT COUNT(*) FROM deneme_musteri d JOIN musteri m ON m.musteri_id = d.musteri_id WHERE d.musteri_id NOT IN (3, 6) AND COALESCE(d.telefon, ''-'') <> COALESCE(m.telefon, ''-'')); SET @b = 0; EXEC kontrol_motor.esit N''Listede olmayan müşterilerin değişen telefonu'', @a, @b;', 1),
  (N'25.2', 25, N'Özet tablo', N'VERI', 0, NULL, NULL, N'SET @a = (SELECT COUNT(*) FROM musteri_ozet); SET @b = 14; EXEC kontrol_motor.esit N''Satır sayısı'', @a, @b;
SET @a = (SELECT SUM(kargo) FROM musteri_ozet); SET @b = 60; EXEC kontrol_motor.esit N''Kargo sayılarının toplamı'', @a, @b;
SET @a = (SELECT COUNT(*) FROM musteri_ozet o JOIN (SELECT gonderen_id, SUM(ucret) AS t FROM gonderi GROUP BY gonderen_id) g ON g.gonderen_id = o.musteri_id WHERE o.toplam <> g.t); SET @b = 0; EXEC kontrol_motor.esit N''Toplamı tutmayan müşteri'', @a, @b;', 1);

-- 26. bölüm
INSERT INTO kontrol_soru VALUES
  (N'26.1', 26, N'Yalnızca silmeyi geri al', N'VERI', 0, NULL, NULL, N'SET @a = (SELECT COUNT(*) FROM deneme_tarife WHERE hizmet = ''AYNI_GUN''); SET @b = 2; EXEC kontrol_motor.esit N''AYNI_GUN satırları duruyor mu'', @a, @b;
SET @a = (SELECT COUNT(*) FROM deneme_tarife d JOIN tarife t ON t.hizmet = d.hizmet AND t.desi_alt = d.desi_alt WHERE d.fiyat = t.fiyat + 20); SET @b = 4; EXEC kontrol_motor.esit N''Fiyatı 20 artmış HIZLI satır'', @a, @b;
SET @d = CASE WHEN CAST(SESSION_CONTEXT(N''kontrol_acik'') AS int) = 0 THEN 1 ELSE 0 END; EXEC kontrol_motor.dogru N''Değişiklik COMMIT edilmemiş'', @d;', 1),
  (N'26.2', 26, N'Ya ikisi ya hiçbiri', N'VERI', 0, NULL, NULL, N'SET @a = (SELECT COUNT(*) FROM deneme_sube2 WHERE sube_id = 21 AND ad = ''Lara''); SET @b = 1; EXEC kontrol_motor.esit N''21 numaralı Lara eklenmiş mi'', @a, @b;
SET @a = (SELECT COUNT(*) FROM deneme_sube2 WHERE sube_id = 22); SET @b = 0; EXEC kontrol_motor.esit N''22 numaralı Side girmemeli'', @a, @b;
SET @a = (SELECT COUNT(*) FROM deneme_sube2 d JOIN sube s ON s.sube_id = d.sube_id AND s.ad = d.ad WHERE d.sube_id = 4); SET @b = 1; EXEC kontrol_motor.esit N''4 numaranın adı değişmemeli'', @a, @b;
SET @d = CASE WHEN CAST(SESSION_CONTEXT(N''kontrol_acik'') AS int) = 0 THEN 1 ELSE 0 END; EXEC kontrol_motor.dogru N''Değişiklik COMMIT edilmemiş'', @d;', 1);

-- 27. bölüm
INSERT INTO kontrol_soru VALUES
  (N'27.1', 27, N'İndirim kuponu tablosu', N'NESNE', 0, NULL, N'kupon', N'INSERT INTO kupon (kupon_id, kod, musteri_id, yuzde, bitis) VALUES (1, ''BAHAR10'', 1, 10, ''2026-04-30'');
SET @a = (SELECT COUNT(*) FROM kupon); SET @b = 1; EXEC kontrol_motor.esit N''Doğru bir satır eklenebilmeli'', @a, @b;
---
INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (2, ''GENEL5'', 5, ''2026-04-30'');
SET @a = (SELECT COUNT(*) FROM kupon WHERE kupon_id = 2); SET @b = 1; EXEC kontrol_motor.esit N''musteri_id boş olabilmeli'', @a, @b;
---
INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (1, ''BAHAR10'', 10, ''2026-04-30'');
EXEC kontrol_motor.hata_bekle N''Aynı kupon_id ikinci kez girememeli'', N''INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (1, ''''BASKA'''', 5, ''''2026-04-30'''')'', 2627;
EXEC kontrol_motor.hata_bekle N''Aynı kod ikinci kez girememeli'', N''INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (3, ''''BAHAR10'''', 5, ''''2026-04-30'''')'', 2627;
---
EXEC kontrol_motor.hata_bekle N''Olmayan müşteri girememeli'', N''INSERT INTO kupon (kupon_id, kod, musteri_id, yuzde, bitis) VALUES (4, ''''A'''', 999, 5, ''''2026-04-30'''')'', 547;
---
EXEC kontrol_motor.hata_bekle N''Yüzde 50''''den büyük olamaz'', N''INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (5, ''''B'''', 60, ''''2026-04-30'''')'', 547;
---
EXEC kontrol_motor.hata_bekle N''Yüzde 1''''den küçük olamaz'', N''INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (6, ''''C'''', 0, ''''2026-04-30'''')'', 547;
---
INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (11, N''ŞÜKRÜGÜNÜÇİĞÖŞÜÇĞIÖ1'', 1, ''2026-04-30'');
INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (12, ''SINIR'', 50, ''2026-04-30'');
SET @a = (SELECT COUNT(*) FROM kupon WHERE kupon_id IN (11, 12)); SET @b = 2; EXEC kontrol_motor.esit N''20 Türkçe harflik kod, yüzde 1 ve yüzde 50 girebilmeli'', @a, @b;
---
EXEC kontrol_motor.hata_bekle N''21 harflik kod girememeli'', N''INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (13, ''''ABCDEFGHIJKLMNOPQRSTU'''', 5, ''''2026-04-30'''')'', 2628;
---
EXEC kontrol_motor.hata_bekle N''Yüzde 51 olamaz'', N''INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (14, ''''E'''', 51, ''''2026-04-30'''')'', 547;
---
EXEC kontrol_motor.hata_bekle N''Kod boş olamaz'', N''INSERT INTO kupon (kupon_id, yuzde, bitis) VALUES (8, 5, ''''2026-04-30'''')'', 515;
---
EXEC kontrol_motor.hata_bekle N''Bitiş boş olamaz'', N''INSERT INTO kupon (kupon_id, kod, yuzde) VALUES (9, ''''F'''', 5)'', 515;
---
EXEC kontrol_motor.hata_bekle N''Yüzde boş olamaz'', N''INSERT INTO kupon (kupon_id, kod, bitis) VALUES (7, ''''D'''', ''''2026-04-30'''')'', 515;', 1),
  (N'27.2', 27, N'Bozuk tabloyu onar', N'NESNE', 0, NULL, N'servis_kaydi', N'INSERT INTO servis_kaydi (plaka, tutar) VALUES (''34 LYK 01'', 1250.75);
SET @a = (SELECT COUNT(servis_id) FROM servis_kaydi); SET @b = 1; EXEC kontrol_motor.esit N''Numara kendiliğinden verilmeli'', @a, @b;
SET @a = (SELECT COUNT(*) FROM servis_kaydi WHERE tarih >= CAST(GETDATE() AS date)); SET @b = 1; EXEC kontrol_motor.esit N''Tarih kendiliğinden bugün olmalı'', @a, @b;
SET @a = (SELECT tutar FROM servis_kaydi); SET @b = 1250.75; EXEC kontrol_motor.esit N''Kuruşlar korunmalı'', @a, @b;
---
SET @a = (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ''servis_kaydi'' AND COLUMN_NAME = ''tarih'' AND DATA_TYPE IN (''date'', ''datetime'', ''datetime2'', ''smalldatetime'')); SET @b = 1; EXEC kontrol_motor.esit N''tarih sütunu date (ya da datetime2) olmalı'', @a, @b;
---
EXEC kontrol_motor.hata_bekle N''Eksi tutar girememeli'', N''INSERT INTO servis_kaydi (plaka, tutar) VALUES (''''34 LYK 01'''', -5)'', 547;
---
EXEC kontrol_motor.hata_bekle N''Plaka boş olamaz'', N''INSERT INTO servis_kaydi (tutar) VALUES (5)'', 515;
---
INSERT INTO servis_kaydi (plaka, tutar) VALUES (''34 LYK 01'', 0);
SET @a = (SELECT COUNT(*) FROM servis_kaydi WHERE tutar = 0); SET @b = 1; EXEC kontrol_motor.esit N''0 liralık kayıt girebilmeli'', @a, @b;
---
INSERT INTO servis_kaydi (plaka, tutar) VALUES (''34 LYK 01'', 10.129);
SET @a = (SELECT MAX(tutar) FROM servis_kaydi WHERE tutar BETWEEN 1 AND 20); SET @b = 10.13; EXEC kontrol_motor.esit N''Tutar iki ondalık tutmalı: 10,129 yazınca'', @a, @b;
---
SET @a = (SELECT COUNT(*) FROM sys.key_constraints WHERE parent_object_id = OBJECT_ID(''servis_kaydi'') AND type = ''PK''); SET @b = 1; EXEC kontrol_motor.esit N''Birincil anahtar olmalı'', @a, @b;', 1),
  (N'27.3', 27, N'Hangisi sığmaz?', N'SORGU', 0, N'SELECT m.ad, LEN(m.ad) AS harf, u.bayt
FROM   musteri m
CROSS  APPLY (SELECT DATALENGTH(CAST(m.ad COLLATE Latin1_General_100_CI_AS_SC_UTF8
                                     AS varchar(200))) AS bayt) u
WHERE  LEN(m.ad) <= 14
AND    u.bayt > LEN(m.ad)', NULL, NULL, 1),
  (N'27.4', 27, N'Durakların yerini değiştir', N'VERI', 0, NULL, NULL, N'SET @a = (SELECT sira FROM rota WHERE durak_id = 1); SET @b = 2; EXEC kontrol_motor.esit N''1 numaralı durağın sırası'', @a, @b;
SET @a = (SELECT sira FROM rota WHERE durak_id = 2); SET @b = 1; EXEC kontrol_motor.esit N''2 numaralı durağın sırası'', @a, @b;
SET @a = (SELECT sira FROM rota WHERE durak_id = 3); SET @b = 3; EXEC kontrol_motor.esit N''3 numaralı durağın sırası'', @a, @b;
SET @a = (SELECT COUNT(*) FROM sys.key_constraints WHERE name = ''rota_sira_uk'' AND parent_object_id = OBJECT_ID(''rota'')); SET @b = 1; EXEC kontrol_motor.esit N''rota_sira_uk kısıtı yerinde olmalı'', @a, @b;', 1);
INSERT INTO kontrol_ek VALUES
  (N'27.3', 1, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (951, ''Gülşen Şentürk'', ''BIREYSEL'', ''Konya'', ''0533 000 95 01'', ''2023-05-08'')'),
  (N'27.3', 2, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (952, ''Gülizar Şentürk'', ''BIREYSEL'', ''Konya'', ''0533 000 95 02'', ''2023-05-08'')'),
  (N'27.3', 3, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (953, ''Kemal Soylular'', ''BIREYSEL'', ''Konya'', ''0533 000 95 03'', ''2023-05-08'')'),
  (N'27.3', 4, N'INSERT INTO musteri (musteri_id, ad, tip, sehir, telefon, kayit_tarihi) VALUES (954, ''Gökçe Şentürk'', ''BIREYSEL'', ''Konya'', ''0533 000 95 04'', ''2023-05-08'')');
INSERT INTO kontrol_yanlis VALUES
  (N'27.3', 1, N'SELECT ad, LEN(ad) AS harf, DATALENGTH(CAST(ad COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS varchar(200))) AS bayt FROM musteri WHERE LEN(ad) <= 14', N'Yalnızca harf sayısına bakılmış, içinde Türkçe harf olmayanlar da gelmiş.'),
  (N'27.3', 2, N'SELECT ad, LEN(ad) AS harf, DATALENGTH(CAST(ad COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS varchar(200))) AS bayt FROM musteri WHERE LEN(ad) < 14 AND DATALENGTH(CAST(ad COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS varchar(200))) > LEN(ad)', N'Tam 14 harfli adlar kaybolmuş. "14 ve altı" için <=.'),
  (N'27.3', 3, N'SELECT ad, LEN(ad) AS harf, DATALENGTH(ad) AS bayt FROM musteri WHERE LEN(ad) <= 14 AND DATALENGTH(ad) > LEN(ad)', N'Bu, nvarchar''ın kendi baytı: her harf 2 bayt, o yüzden bütün adlar geldi. UTF-8 baytı için metni önce çevir.');

-- 28. bölüm
INSERT INTO kontrol_soru VALUES
  (N'28.1', 28, N'Tabloyu büyüt', N'NESNE', 0, NULL, N'deneme_arac', N'SET @a = (SELECT COUNT(*) FROM deneme_arac WHERE aktif = ''E''); SET @b = 1; EXEC kontrol_motor.esit N''Eski satırın aktif değeri'', @a, @b;
---
INSERT INTO deneme_arac (arac_id, plaka) VALUES (2, ''34 LYK 000 1234'');
SET @a = (SELECT COUNT(*) FROM deneme_arac); SET @b = 2; EXEC kontrol_motor.esit N''15 harflik plaka eklenebilmeli'', @a, @b;
SET @a = (SELECT COUNT(*) FROM deneme_arac WHERE aktif = ''E''); SET @b = 2; EXEC kontrol_motor.esit N''Yazılmayan aktif E olmalı'', @a, @b;
---
SET @a = (SELECT CHARACTER_MAXIMUM_LENGTH FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ''deneme_arac'' AND COLUMN_NAME = ''aktif''); SET @b = 1; EXEC kontrol_motor.esit N''aktif sütunu kaç harflik'', @a, @b;
---
EXEC kontrol_motor.hata_bekle N''aktif yalnızca E ya da H olabilir'', N''INSERT INTO deneme_arac (arac_id, plaka, aktif) VALUES (2, ''''A'''', ''''X'''')'', 547;
---
EXEC kontrol_motor.hata_bekle N''aktif boş olamaz'', N''INSERT INTO deneme_arac (arac_id, plaka, aktif) VALUES (2, ''''A'''', NULL)'', 515;
---
EXEC kontrol_motor.hata_bekle N''plaka boş olamaz'', N''INSERT INTO deneme_arac (arac_id, plaka, aktif) VALUES (2, NULL, ''''E'''')'', 515;', 1),
  (N'28.2', 28, N'Tam ad kendiliğinden', N'NESNE', 0, NULL, N'deneme_kisi', N'SET @a = (SELECT COUNT(*) FROM deneme_kisi WHERE calisan_id = 111 AND tam_ad = ''Murat Tez''); SET @b = 1; EXEC kontrol_motor.esit N''Murat''''ın tam adı'', @a, @b;
---
UPDATE deneme_kisi SET soyad = ''Teztepe'' WHERE calisan_id = 111;
SET @a = (SELECT COUNT(*) FROM deneme_kisi WHERE calisan_id = 111 AND tam_ad = ''Murat Teztepe''); SET @b = 1; EXEC kontrol_motor.esit N''Soyad değişince tam_ad da değişmeli'', @a, @b;', 1),
  (N'28.3', 28, N'Kendi sıran', N'NESNE', 0, NULL, N'iade_no', N'SET @a = (SELECT CAST(increment AS bigint) FROM sys.sequences WHERE name = ''iade_no''); SET @b = 10; EXEC kontrol_motor.esit N''Artış miktarı'', @a, @b;
SET @a = (SELECT CAST(start_value AS bigint) FROM sys.sequences WHERE name = ''iade_no''); SET @b = 1000; EXEC kontrol_motor.esit N''Başlangıç numarası'', @a, @b;', 1);

-- 29. bölüm
INSERT INTO kontrol_soru VALUES
  (N'29.1', 29, N'Borçlu müşteriler', N'NESNE', 0, NULL, N'v_borclu', N'SET @a = (SELECT SUM(borc) FROM v_borclu); SET @b = (SELECT (SELECT SUM(ucret) FROM gonderi) - (SELECT SUM(tutar) FROM odeme)); EXEC kontrol_motor.esit N''Toplam borç'', @a, @b;
---
SET @a = (SELECT COUNT(*) FROM v_borclu WHERE borc <= 0); SET @b = 0; EXEC kontrol_motor.esit N''Borcu 0 olan müşteri gelmemeli'', @a, @b;
---
INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret)
  SELECT 9400 + n.n, CONCAT(''LK269400'', n.n), m.musteri_id, ''Deneme'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20'', ''2026-03-27'', 140
  FROM   (SELECT TOP (1) musteri_id FROM musteri WHERE musteri_id NOT IN (SELECT gonderen_id FROM gonderi) ORDER BY musteri_id) m CROSS JOIN (VALUES (1), (2)) n (n);
INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9400, 9401, ''KART'', 279.5, ''2026-03-20'');
SET @a = (SELECT borc FROM v_borclu v WHERE v.musteri_id = (SELECT gonderen_id FROM gonderi WHERE gonderi_id = 9401)); SET @b = 0.5; EXEC kontrol_motor.esit N''Borcu 50 kuruş kalan müşteri de gelmeli'', @a, @b;
UPDATE odeme SET tutar = 280 WHERE odeme_id = 9400;
SET @a = (SELECT COUNT(*) FROM v_borclu v WHERE v.musteri_id = (SELECT gonderen_id FROM gonderi WHERE gonderi_id = 9401)); SET @b = 0; EXEC kontrol_motor.esit N''Borcu tam kapanan müşteri gelmemeli'', @a, @b;
---
SET @a = (SELECT COUNT(*) - COUNT(DISTINCT musteri_id) FROM v_borclu); SET @b = 0; EXEC kontrol_motor.esit N''Bir müşteri bir kere gelmeli'', @a, @b;', 1),
  (N'29.2', 29, N'Maaşı gizle', N'NESNE', 0, NULL, N'v_rehber', N'SET @a = (SELECT COUNT(*) FROM v_rehber); SET @b = 25; EXEC kontrol_motor.esit N''Kişi sayısı'', @a, @b;
---
SET @a = (SELECT COUNT(*) FROM v_rehber WHERE ad_soyad = ''Murat Tez'' AND gorev = ''Kurye'' AND sube = ''Kadıköy''); SET @b = 1; EXEC kontrol_motor.esit N''Murat Tez satırı'', @a, @b;
---
SET @a = (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ''v_rehber''); SET @b = 3; EXEC kontrol_motor.esit N''Sütun sayısı'', @a, @b;', 1);

-- 30. bölüm
INSERT INTO kontrol_soru VALUES
  (N'30.1', 30, N'Tarih sütunları', N'SORGU', 0, N'SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE
FROM   INFORMATION_SCHEMA.COLUMNS
WHERE  TABLE_NAME IN (''sube'', ''calisan'', ''musteri'', ''gonderi'', ''hareket'', ''odeme'', ''sikayet'')
AND    DATA_TYPE IN (''date'', ''datetime2'')', NULL, NULL, 1),
  (N'30.2', 30, N'Birincil anahtarlar', N'SORGU', 0, N'SELECT k.TABLE_NAME AS tablo, s.COLUMN_NAME AS sutun, s.ORDINAL_POSITION AS sira
FROM   INFORMATION_SCHEMA.TABLE_CONSTRAINTS k
JOIN   INFORMATION_SCHEMA.KEY_COLUMN_USAGE s ON s.CONSTRAINT_NAME = k.CONSTRAINT_NAME
WHERE  k.CONSTRAINT_TYPE = ''PRIMARY KEY''
AND    k.TABLE_NAME IN (''sube'', ''calisan'', ''musteri'', ''gonderi'', ''hareket'', ''odeme'', ''sikayet'', ''tarife'')', NULL, NULL, 1),
  (N'30.3', 30, N'Boş olabilen sütunlar', N'SORGU', 1, N'SELECT COLUMN_NAME
FROM   INFORMATION_SCHEMA.COLUMNS
WHERE  TABLE_NAME = ''gonderi''
AND    IS_NULLABLE = ''YES''
ORDER  BY ORDINAL_POSITION', NULL, NULL, 1);
INSERT INTO kontrol_yanlis VALUES
  (N'30.1', 1, N'SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME IN (''sube'', ''calisan'', ''musteri'', ''gonderi'', ''hareket'', ''odeme'', ''sikayet'') AND DATA_TYPE = ''date''', N'Yalnızca date aranmış. Saatli sütunlar datetime2 tipinde, onlar kaybolmuş.'),
  (N'30.1', 2, N'SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME IN (''sube'', ''calisan'', ''musteri'', ''gonderi'', ''hareket'', ''odeme'', ''sikayet'') AND DATA_TYPE = ''datetime2(0)''', N'Hiç satır gelmedi. Sözlükte tipin adı yalnızca datetime2, ayraçlı kısmı DATETIME_PRECISION sütununda durur.'),
  (N'30.2', 1, N'SELECT k.TABLE_NAME AS tablo, s.COLUMN_NAME AS sutun, s.ORDINAL_POSITION AS sira FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS k JOIN INFORMATION_SCHEMA.KEY_COLUMN_USAGE s ON s.CONSTRAINT_NAME = k.CONSTRAINT_NAME WHERE k.TABLE_NAME IN (''sube'', ''calisan'', ''musteri'', ''gonderi'', ''hareket'', ''odeme'', ''sikayet'', ''tarife'')', N'Yabancı anahtarlar ve öteki kurallar da gelmiş.'),
  (N'30.3', 1, N'SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ''gonderi'' AND IS_NULLABLE = ''NO'' ORDER BY ORDINAL_POSITION', N'Tam tersi, boş olamayan sütunlar gelmiş.');

-- 70. bölüm
INSERT INTO kontrol_soru VALUES
  (N'70.1', 70, N'CASE''in iki kolu', N'SORGU', 0, N'SELECT k.sikayet_id,
       CASE
         WHEN k.kapanis IS NOT NULL THEN ''Kapandı''
         ELSE (SELECT c.ad
               FROM   gonderi g
               JOIN   calisan c ON c.calisan_id = g.kurye_id
               WHERE  g.gonderi_id = k.gonderi_id)
       END AS bilgi
FROM   sikayet k', NULL, NULL, 1),
  (N'70.2', 70, N'Ödeme alınırken kargo neredeydi?', N'SORGU', 0, N'SELECT o.odeme_id, o.gonderi_id,
       (SELECT h.sube_id
        FROM   hareket h
        WHERE  h.hareket_id =
               (SELECT MAX(y.hareket_id)
                FROM   hareket y
                WHERE  y.gonderi_id = o.gonderi_id
                AND    y.zaman =
                       (SELECT MAX(x.zaman)
                        FROM   hareket x
                        WHERE  x.gonderi_id = o.gonderi_id
                        AND    x.zaman <= o.odeme_tarihi))) AS sube_id
FROM   odeme o', NULL, NULL, 1),
  (N'70.3', 70, N'15 Şubat akşamı', N'SORGU', 0, N'SELECT g.gonderi_id,
       COALESCE((SELECT h.islem
            FROM   hareket h
            WHERE  h.gonderi_id = g.gonderi_id
            AND    h.zaman = (SELECT MAX(x.zaman)
                              FROM   hareket x
                              WHERE  x.gonderi_id = g.gonderi_id
                              AND    x.zaman < ''2026-02-16'')),
           ''Henüz yok'') AS son_islem
FROM   gonderi g', NULL, NULL, 1),
  (N'70.4', 70, N'İki tablo, tek öykü', N'SORGU', 0, N'SELECT zaman AS tarih, islem AS olay, sube_id
FROM   hareket
WHERE  gonderi_id = 1031
UNION  ALL
SELECT o.odeme_tarihi, ''ODEME'',
       (SELECT TOP (1) h.sube_id
        FROM   hareket h
        WHERE  h.gonderi_id = o.gonderi_id
        AND    h.zaman <= o.odeme_tarihi
        ORDER  BY h.zaman DESC, h.hareket_id DESC)
FROM   odeme o
WHERE  o.gonderi_id = 1031', NULL, NULL, 1),
  (N'70.5', 70, N'Derindeki hatayı bul', N'SORGU', 0, N'SELECT k.sikayet_id,
       (SELECT s.ad
        FROM   sube s
        WHERE  s.sube_id =
               (SELECT h.sube_id
                FROM   hareket h
                WHERE  h.gonderi_id = k.gonderi_id
                AND    h.zaman = (SELECT MAX(x.zaman)
                                  FROM   hareket x
                                  WHERE  x.gonderi_id = k.gonderi_id
                                  AND    x.zaman <= k.acilis))) AS sube
FROM   sikayet k', NULL, NULL, 1),
  (N'70.6', 70, N'Katları azalt', N'SORGU', 0, N'WITH yer AS (
  SELECT o.odeme_id,
         (SELECT TOP (1) h.sube_id
          FROM   hareket h
          WHERE  h.gonderi_id = o.gonderi_id
          AND    h.zaman <= o.odeme_tarihi
          ORDER  BY h.zaman DESC, h.hareket_id DESC) AS sube_id
  FROM   odeme o
)
SELECT y.odeme_id,
       CASE
         WHEN y.sube_id IS NULL THEN ''Hareket yok''
         ELSE COALESCE((SELECT c.ad
                   FROM   calisan c
                   WHERE  c.sube_id = y.sube_id
                   AND    c.gorev = ''Şube Müdürü''),
                  ''Müdür yok'')
       END AS mudur
FROM   yer y', NULL, NULL, 1),
  (N'70.7', 70, N'Son tarih', N'SORGU', 0, N'SELECT x.gonderi_id,
       GREATEST(x.kabul_tarihi, x.teslim_tarihi, x.odeme) AS son_tarih
FROM  (SELECT g.gonderi_id, g.kabul_tarihi, g.teslim_tarihi,
              (SELECT MAX(o.odeme_tarihi)
               FROM   odeme o
               WHERE  o.gonderi_id = g.gonderi_id) AS odeme
       FROM   gonderi g) x', NULL, NULL, 1),
  (N'70.8', 70, N'Başkasının sorgusunda saklı hata', N'SORGU', 0, N'SELECT t.calisan_id, t.ad, t.teslim, t.sikayetli,
       CASE
         WHEN t.sikayetli >= 2 THEN ''Görüşülecek''
         WHEN t.sikayetli = 1  THEN ''İzlenecek''
         WHEN t.teslim = 0     THEN ''Teslimatı yok''
         ELSE ''İyi''
       END AS durum
FROM  (SELECT c.calisan_id, c.ad,
              (SELECT COUNT(*)
               FROM   gonderi g
               WHERE  g.kurye_id = c.calisan_id
               AND    g.durum = ''TESLIM'') AS teslim,
              (SELECT COUNT(*)
               FROM   gonderi g
               WHERE  g.kurye_id = c.calisan_id
               AND    g.gonderi_id IN
                      (SELECT k.gonderi_id
                       FROM   sikayet k)) AS sikayetli
       FROM   calisan c
       WHERE  c.gorev = ''Kurye'') t', NULL, NULL, 1);
INSERT INTO kontrol_sart VALUES
  (N'70.6', 1, 1, N'with\s+\w+\s*(\([^)]*\)\s*)?as\s*\(', N'Sorgunun bir adımını WITH ile ayır.');
INSERT INTO kontrol_ek VALUES
  (N'70.1', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, kurye_id) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, NULL)'),
  (N'70.1', 2, N'INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis, kapanis) VALUES (9501, 9501, ''Gecikme'', ''2026-03-20'', NULL)'),
  (N'70.2', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'70.2', 2, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9591, 9501, 8, ''KABUL'', ''2026-02-10 10:00:00'')'),
  (N'70.2', 3, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9592, 9501, 2, ''AKTARMA'', ''2026-02-10 10:00:00'')'),
  (N'70.2', 4, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9593, 9501, 6, ''VARIS'', ''2026-02-12 10:00:00'')'),
  (N'70.2', 5, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9501, 9501, ''KART'', 50, ''2026-02-11 09:00:00'')'),
  (N'70.2', 6, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 5, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'70.2', 7, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9599, 9502, 5, ''KABUL'', ''2026-02-10 10:00:00'')'),
  (N'70.3', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'70.3', 2, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9501, 9501, 4, ''KABUL'', ''2026-02-15 18:00:00'')'),
  (N'70.3', 3, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9502, 9501, 4, ''AKTARMA'', ''2026-02-16 00:00:00'')'),
  (N'70.3', 4, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'70.3', 5, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9503, 9502, 4, ''VARIS'', ''2026-02-15 18:00:00'')'),
  (N'70.4', 1, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9501, 1031, ''KART'', 50, ''2026-02-20 17:32:00'')'),
  (N'70.4', 2, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9502, 1031, ''KART'', 50, ''2026-02-20 11:00:00'')'),
  (N'70.4', 3, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9503, 1031, ''KART'', 50, ''2026-02-20 11:00:00'')'),
  (N'70.5', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'70.5', 2, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9501, 9501, 4, ''AKTARMA'', ''2026-02-10 10:00:00'')'),
  (N'70.5', 3, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9502, 9501, 6, ''AKTARMA'', ''2026-02-20 10:00:00'')'),
  (N'70.5', 4, N'INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis) VALUES (9501, 9501, ''Gecikme'', ''2026-02-15'')'),
  (N'70.5', 5, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'70.5', 6, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9503, 9502, 5, ''AKTARMA'', ''2026-02-10 10:00:00'')'),
  (N'70.6', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140)'),
  (N'70.6', 2, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9501, 9501, 4, ''KABUL'', ''2026-02-10 10:00:00'')'),
  (N'70.6', 3, N'INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) VALUES (9502, 9501, 2, ''AKTARMA'', ''2026-02-11 10:00:00'')'),
  (N'70.6', 4, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9501, 9501, ''KART'', 50, ''2026-02-12 09:00:00'')'),
  (N'70.7', 1, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-02-10 10:00:00'', ''2026-03-27'', 140, NULL)'),
  (N'70.7', 2, N'INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9501, 9501, ''KART'', 50, ''2026-02-20 10:00:00'')'),
  (N'70.7', 3, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, teslim_tarihi) VALUES (9502, ''LK26952'', 4, ''Deneme 2'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-02-10 10:00:00'', ''2026-03-27'', 140, ''2026-02-14 10:00:00'')'),
  (N'70.8', 1, N'INSERT INTO calisan (calisan_id, ad, soyad, gorev, sube_id, yonetici_id, maas, ise_giris) VALUES (951, ''Deneme'', ''Kişi 1'', ''Kurye'', 4, 105, 51000, ''2023-05-08'')'),
  (N'70.8', 2, N'INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret, kurye_id) VALUES (9501, ''LK26951'', 4, ''Deneme 1'', 4, 6, ''STANDART'', 10, 10, ''YOLDA'', ''2026-03-20 10:00:00'', ''2026-03-27'', 140, 951)'),
  (N'70.8', 3, N'INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis) VALUES (9501, 9501, ''Gecikme'', ''2026-03-20'')'),
  (N'70.8', 4, N'INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis) VALUES (9502, 9501, ''Gecikme'', ''2026-03-20'')');
INSERT INTO kontrol_yanlis VALUES
  (N'70.1', 1, N'SELECT k.sikayet_id, CASE WHEN k.kapanis IS NULL THEN ''Kapandı'' ELSE (SELECT c.ad FROM gonderi g JOIN calisan c ON c.calisan_id = g.kurye_id WHERE g.gonderi_id = k.gonderi_id) END AS bilgi FROM sikayet k', N'Kollar ters. kapanis boşsa şikâyet hâlâ açıktır, Kapandı dolu olanlara yazılmalı.'),
  (N'70.1', 2, N'SELECT k.sikayet_id, CASE WHEN k.kapanis IS NOT NULL THEN ''Kapandı'' ELSE c.ad END AS bilgi FROM sikayet k JOIN gonderi g ON g.gonderi_id = k.gonderi_id JOIN calisan c ON c.calisan_id = g.kurye_id', N'Kuryesi olmayan kargonun şikâyeti kayboldu. JOIN satırı atıyor. Kuryeyi ELSE içindeki kutuda ara ya da LEFT JOIN yaz.'),
  (N'70.2', 1, N'SELECT o.odeme_id, o.gonderi_id, (SELECT TOP (1) h.sube_id FROM hareket h WHERE h.gonderi_id = o.gonderi_id AND h.zaman < o.odeme_tarihi ORDER BY h.zaman DESC, h.hareket_id DESC) AS sube_id FROM odeme o', N'Kabul anında yapılan ödemelerin şubesi boş kalmış. O an da dahil: < yerine <= yaz.'),
  (N'70.2', 2, N'SELECT o.odeme_id, o.gonderi_id, (SELECT TOP (1) h.sube_id FROM hareket h WHERE h.gonderi_id = o.gonderi_id ORDER BY h.zaman DESC, h.hareket_id DESC) AS sube_id FROM odeme o', N'Bu, kargonun bugünkü yeri. Ödeme tarihinden sonraki hareketleri ele: zaman <= o.odeme_tarihi.'),
  (N'70.2', 3, N'SELECT o.odeme_id, o.gonderi_id, (SELECT MAX(h.sube_id) FROM hareket h WHERE h.gonderi_id = o.gonderi_id AND h.zaman = (SELECT MAX(x.zaman) FROM hareket x WHERE x.gonderi_id = o.gonderi_id AND x.zaman <= o.odeme_tarihi)) AS sube_id FROM odeme o', N'Aynı anda iki hareket olunca şube numarası büyük olanı almışsın. Soruda hareket_id''si büyük olan isteniyor.'),
  (N'70.3', 1, N'SELECT g.gonderi_id, COALESCE((SELECT TOP (1) h.islem FROM hareket h WHERE h.gonderi_id = g.gonderi_id AND h.zaman <= ''2026-02-15'' ORDER BY h.zaman DESC), ''Henüz yok'') AS son_islem FROM gonderi g', N'''2026-02-15'' günün başıdır, o gün olanlar sayılmamış. zaman < ''2026-02-16'' yaz.'),
  (N'70.3', 2, N'SELECT g.gonderi_id, COALESCE((SELECT TOP (1) h.islem FROM hareket h WHERE h.gonderi_id = g.gonderi_id AND h.zaman <= ''2026-02-16'' ORDER BY h.zaman DESC), ''Henüz yok'') AS son_islem FROM gonderi g', N'16 Şubat tam gece yarısı artık ertesi gün. <= değil < kullan.'),
  (N'70.3', 3, N'SELECT g.gonderi_id, (SELECT TOP (1) h.islem FROM hareket h WHERE h.gonderi_id = g.gonderi_id AND h.zaman < ''2026-02-16'' ORDER BY h.zaman DESC) AS son_islem FROM gonderi g', N'Hareketi olmayan kargolar boş kalmış. Kutunun tamamını COALESCE içine alıp Henüz yok yazdır.'),
  (N'70.4', 1, N'SELECT zaman AS tarih, islem AS olay, sube_id FROM hareket WHERE gonderi_id = 1031 UNION ALL SELECT odeme_tarihi, ''ODEME'', NULL FROM odeme WHERE gonderi_id = 1031', N'Ödeme satırlarında şube boş. NULL yerine o anda geçerli hareketin şubesini getiren bir alt sorgu yaz.'),
  (N'70.4', 2, N'SELECT zaman AS tarih, islem AS olay, sube_id FROM hareket WHERE gonderi_id = 1031 UNION ALL SELECT o.odeme_tarihi, ''ODEME'', (SELECT TOP (1) h.sube_id FROM hareket h WHERE h.gonderi_id = o.gonderi_id ORDER BY h.zaman DESC, h.hareket_id DESC) FROM odeme o WHERE o.gonderi_id = 1031', N'Kargonun en son şubesini yazmışsın. Ödeme daha önceki bir durakta yapılmış olabilir: h.zaman <= o.odeme_tarihi.'),
  (N'70.5', 1, N'SELECT k.sikayet_id, (SELECT s.ad FROM sube s WHERE s.sube_id = (SELECT h.sube_id FROM hareket h WHERE h.gonderi_id = k.gonderi_id AND h.zaman = (SELECT MAX(x.zaman) FROM hareket x WHERE x.zaman <= k.acilis))) AS sube FROM sikayet k', N'En içteki kutu hâlâ bütün kargoların son hareketini buluyor. Oraya da x.gonderi_id = k.gonderi_id ekle.'),
  (N'70.5', 2, N'SELECT k.sikayet_id, (SELECT s.ad FROM sube s WHERE s.sube_id = (SELECT h.sube_id FROM hareket h WHERE h.gonderi_id = k.gonderi_id AND h.zaman = (SELECT MAX(x.zaman) FROM hareket x WHERE x.gonderi_id = k.gonderi_id))) AS sube FROM sikayet k', N'Tarih koşulu kaybolmuş, kargonun bugünkü yeri geliyor. x.zaman <= k.acilis kalmalı.'),
  (N'70.6', 1, N'WITH yer AS (SELECT o.odeme_id, (SELECT TOP (1) h.sube_id FROM hareket h WHERE h.gonderi_id = o.gonderi_id AND h.zaman <= o.odeme_tarihi ORDER BY h.zaman DESC, h.hareket_id DESC) AS sube_id FROM odeme o) SELECT y.odeme_id, COALESCE((SELECT c.ad FROM calisan c WHERE c.sube_id = y.sube_id AND c.gorev = ''Şube Müdürü''), ''Müdür yok'') AS mudur FROM yer y', N'Müdürü olmayan şube ile hiç hareketi olmayan kargo karışmış. Önce sube_id IS NULL olanlara Hareket yok yaz.'),
  (N'70.7', 1, N'SELECT g.gonderi_id, GREATEST(g.kabul_tarihi, g.teslim_tarihi) AS son_tarih FROM gonderi g', N'Ödeme tarihi hesaba katılmamış. Üçünü de GREATEST içine yaz.'),
  (N'70.7', 2, N'SELECT x.gonderi_id, CASE WHEN x.teslim_tarihi >= x.odeme AND x.teslim_tarihi >= x.kabul_tarihi THEN x.teslim_tarihi WHEN x.odeme >= x.teslim_tarihi AND x.odeme >= x.kabul_tarihi THEN x.odeme ELSE x.kabul_tarihi END AS son_tarih FROM (SELECT g.gonderi_id, g.kabul_tarihi, g.teslim_tarihi, (SELECT MAX(o.odeme_tarihi) FROM odeme o WHERE o.gonderi_id = g.gonderi_id) AS odeme FROM gonderi g) x', N'Bir tarih boşken karşılaştırma doğru sayılmıyor, ELSE kabul tarihini veriyor. CASE yerine GREATEST kullan.'),
  (N'70.8', 1, N'SELECT t.calisan_id, t.ad, t.teslim, t.sikayetli, CASE WHEN t.sikayetli >= 2 THEN ''Görüşülecek'' WHEN t.sikayetli = 1 THEN ''İzlenecek'' WHEN t.teslim = 0 THEN ''Teslimatı yok'' ELSE ''İyi'' END AS durum FROM (SELECT c.calisan_id, c.ad, (SELECT COUNT(*) FROM gonderi g WHERE g.kurye_id = c.calisan_id AND g.durum = ''TESLIM'') AS teslim, (SELECT COUNT(*) FROM gonderi g WHERE g.kurye_id = c.calisan_id AND g.gonderi_id IN (SELECT k.sikayet_id FROM sikayet k)) AS sikayetli FROM calisan c WHERE c.gorev = ''Kurye'') t', N'Şikâyet sayısı hâlâ 0. En derindeki kutu şikâyetin kendi numarasını veriyor, IN''in solunda ise kargo numarası var. İkisi aynı şey olmalı.'),
  (N'70.8', 2, N'SELECT t.calisan_id, t.ad, t.teslim, t.sikayetli, CASE WHEN t.sikayetli >= 2 THEN ''Görüşülecek'' WHEN t.sikayetli = 1 THEN ''İzlenecek'' WHEN t.teslim = 0 THEN ''Teslimatı yok'' ELSE ''İyi'' END AS durum FROM (SELECT c.calisan_id, c.ad, (SELECT COUNT(*) FROM gonderi g WHERE g.kurye_id = c.calisan_id AND g.durum = ''TESLIM'') AS teslim, (SELECT COUNT(*) FROM gonderi g JOIN sikayet k ON k.gonderi_id = g.gonderi_id WHERE g.kurye_id = c.calisan_id) AS sikayetli FROM calisan c WHERE c.gorev = ''Kurye'') t', N'Bir kargonun iki şikâyeti varsa iki kere sayılmış. Soru şikâyetli kargo sayısı: JOIN yerine IN kalsın.');

COMMIT;
GO

SELECT CONCAT(N'Kurulum tamam: ', (SELECT COUNT(*) FROM gonderi), N' gönderi, ', (SELECT COUNT(*) FROM kontrol_soru), N' soru hazır.') AS durum;
GO
