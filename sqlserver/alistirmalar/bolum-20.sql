-- SQL Server, 20. bölüm: Hiyerarşi: ağaç gibi veriyi gezmek
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 20.1  Şube ağacı
--
-- Genel Merkez'den (üstü olmayan şube) başlayarak bütün şubelerin ad değerini ve kaçıncı katta
-- olduğunu (kat) getir.

CREATE OR ALTER PROCEDURE cevap AS
SELECT ...
;

EXEC kontrol '20.1';

----------------------------------------------------------------------------------------------------
-- 20.2  Oya'nın patronları
--
-- 112 numaralı çalışanın üstlerini getir (kendisi hariç): ad, soyad, gorev.

CREATE OR ALTER PROCEDURE cevap AS
SELECT ...
;

EXEC kontrol '20.2';

----------------------------------------------------------------------------------------------------
-- 20.3  Kimin altında kaç kişi?
--
-- İki bölge müdürünün (gorev = 'Bölge Müdürü') ad değerini ve altlarında, bütün katlar dahil, kaç kişi
-- çalıştığını (ekip) getir. Müdürün kendisi sayılmasın.

CREATE OR ALTER PROCEDURE cevap AS
SELECT ...
;

EXEC kontrol '20.3';

----------------------------------------------------------------------------------------------------
-- 20.4  Boş günler
--
-- Mart 2026'nın 1'inden 26'sına kadar, hiç kargo kabul edilmemiş günleri (gun) getir.

CREATE OR ALTER PROCEDURE cevap AS
SELECT ...
;

EXEC kontrol '20.4';
