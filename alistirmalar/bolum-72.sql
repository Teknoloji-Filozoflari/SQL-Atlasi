-- 72. bölüm: Uzun sorgu yazmak: katman katman rapor
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 72.1  Ödül günündeki hali
--
-- Her ödül için odul_id, odul (türünün adı), soyad, ödülün verildiği gündeki birim adı, unvan ve
-- derece. Birimin o günkü adı yazsın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('72.1');

----------------------------------------------------------------------------------------------------
-- 72.2  Bugün fiilen ne yapıyor?
--
-- Bugün çalışan herkes için sicil_no, birim, unvan ve kaynak. Kişinin bugün geçerli bir
-- görevlendirmesi varsa birim ve unvan oradan gelsin, kaynak Görevlendirme olsun. Yoksa atamasından
-- gelsin, kaynak Kadro olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('72.2');

----------------------------------------------------------------------------------------------------
-- 72.3  Yıl yıl maaş gideri
--
-- 2022'den 2026'ya kadar her 1 Ocak için tarih, o gün çalışan kisi sayısı ve toplam aylık maaş toplam.
-- Bir kişinin maaşı: (derecesinin puan'ı + unvanının ek_puan'ı) × katsayı. Derece, unvan ve katsayının
-- hepsi o gün geçerli olan olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('72.3');

----------------------------------------------------------------------------------------------------
-- 72.4  2025'in izin günleri
--
-- Bugün çalışan herkes için sicil_no ve gun: 2025 yılına düşen ücretli izin günlerinin toplamı. İznin
-- yıl dışında kalan günleri sayılmasın, iki uç da dahil, hafta sonları da sayılıyor. Hiç izni olmayan
-- 0 ile gelsin.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('72.4');

----------------------------------------------------------------------------------------------------
-- 72.5  Derecesi yükselecekler
--
-- Bugün çalışan ve derece kaydı olan herkes için sicil_no, bugünkü derece, hak_tarihi ve durum.
-- hak_tarihi: son derece tarihinin üstüne o derecenin bekleme_yil'ı kadar yıl. durum şu sırayla
-- belirlensin: 1. derecedeyse Son derece; son derecesinden sonra verilmiş ve silinmemiş bir cezası
-- varsa Ceza bekletiyor; hak_tarihi bugün ya da daha önceyse Hakkı doldu; değilse Bekliyor.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('72.5');

----------------------------------------------------------------------------------------------------
-- 72.6  Olmayan kaydı bulmak
--
-- Bugün çalışan herkes bütün zorunlu eğitimleri almış ve süresi geçmemiş olmalı. Eksikleri listele:
-- sicil_no, egitim, son_tarih ve durum. Hiç almadıysa son_tarih boş, durum Hiç almadı. Aldıysa ama son
-- aldığı günün üstünden gecerlilik_yil geçtiyse (bugün dolduysa da) Süresi doldu. Geçerlilik yılı boş
-- olan eğitimin süresi dolmaz. Tamam olanlar listede olmasın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('72.6');

----------------------------------------------------------------------------------------------------
-- 72.7  Sayı doğru, içi yanlış
--
-- Bu rapor 30 Haziran 2018 günü çalışan herkesi, birimin o günkü adını, unvanını ve o günkü derecesini
-- vermeliydi. Satır sayısı doğru, hata mesajı yok, ama iki sütun yanlış. Bul ve düzelt.

CREATE OR REPLACE VIEW cevap AS
WITH gun AS (
  SELECT DATE '2018-06-30' AS tarih FROM dual
),
kadro AS (
  SELECT g.tarih, a.personel_id, a.birim_id, a.unvan_id
  FROM   gun g
  JOIN   ik_atama a ON g.tarih BETWEEN a.baslama
                               AND NVL(a.bitis, DATE '9999-12-31')
),
son_derece AS (
  SELECT t.personel_id,
         MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) AS derece
  FROM   ik_terfi t
  GROUP  BY t.personel_id
)
SELECT p.sicil_no, p.soyad, b.ad AS birim, u.ad AS unvan, s.derece
FROM   kadro k
JOIN   ik_personel p     ON p.personel_id = k.personel_id
JOIN   ik_unvan u        ON u.unvan_id    = k.unvan_id
JOIN   ik_birim b        ON b.birim_id    = k.birim_id
LEFT   JOIN son_derece s ON s.personel_id = k.personel_id
;

SELECT * FROM kontrol('72.7');

----------------------------------------------------------------------------------------------------
-- 72.8  Personel dosyası
--
-- Bölümün büyük finali. Bugün çalışan herkes için tek satırda:
-- sicil_no, ad_soyad (arada boşluk), birim, ust_birim, unvan, vekalet (bugün vekaleten baktığı birimin
-- adı), derece, maas (72.3'teki kural, bugüne göre), duzey ve okul (en yüksek düzeydeki öğrenim,
-- eşitlikte mezuniyeti yeni olan), dogum_ili, izin_2025 (72.4'teki ücretli gün), odul (sayı), ceza
-- (silinmemiş ceza sayısı) ve son_puan (en son yılın değerlendirme puanı).
-- Sayılar yoksa 0, diğerleri yoksa boş. Derece kaydı olmayanın maaşı da boş.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('72.8');
