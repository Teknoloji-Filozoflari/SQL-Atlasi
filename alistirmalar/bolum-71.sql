-- 71. bölüm: Kalabalık veri: 23 tabloda yolunu bulmak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 71.1  Kadro listesi
--
-- Bugün çalışan herkes için sicil_no, soyad, unvan, birim ve ust_birim (birimin bağlı olduğu birimin
-- adı). Üst birimi olmayan birimde çalışan varsa ust_birim boş kalsın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('71.1');

----------------------------------------------------------------------------------------------------
-- 71.2  Kimseyi kaybetmeden
--
-- ik_personel'deki herkes için (ayrılanlar dahil) sicil_no, dogum_ili, duzey, okul ve okul_ili. Okul
-- bilgisi, kişinin en yüksek düzeydeki öğreniminden gelsin. Aynı düzeyde iki okul varsa mezuniyeti
-- yeni olan alınsın. Bilinmeyen her şey boş kalsın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('71.2');

----------------------------------------------------------------------------------------------------
-- 71.3  Bugünkü derece
--
-- Bugün çalışan herkes için sicil_no, bugünkü derece, o derecenin puan'ı ve o dereceye geçtiği tarih.
-- Derece kaydı olmayan kişi de listede kalsın, üç sütunu boş gelsin.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('71.3');

----------------------------------------------------------------------------------------------------
-- 71.4  Müdürlük mevcudu
--
-- Başkan yardımcılıklarına (2 ve 3 numaralı birimler) doğrudan bağlı her birim için birim ve kisi: o
-- birimde ve altındaki bütün birimlerde bugün çalışan kişi sayısı. Kimsenin çalışmadığı birim de 0 ile
-- gelsin.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('71.4');

----------------------------------------------------------------------------------------------------
-- 71.5  Üç ayrı geçmiş, tek satır
--
-- Bugün çalışan herkes için sicil_no, aldığı odul sayısı, toplam egitim_saati ve değerlendirme
-- puanlarının ortalaması ortalama (tam sayıya yuvarla). Ödülü ya da eğitimi olmayanda 0, hiç
-- değerlendirilmemişte ortalama boş kalsın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('71.5');

----------------------------------------------------------------------------------------------------
-- 71.6  Yöneticisi olmayan birimler
--
-- Bugün açık olan ama kadrolu yöneticisi (ik_unvan.yonetici = 'E' unvanıyla atanmış kişi) bulunmayan
-- birimler: birim ve vekil. vekil, o birime bugün vekaleten bakan kişinin soyadı. Vekili de yoksa boş
-- kalsın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('71.6');
