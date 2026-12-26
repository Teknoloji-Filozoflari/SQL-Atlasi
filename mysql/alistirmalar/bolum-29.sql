-- MySQL, 29. bölüm: View ve özet tablo
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 29.1  Borçlu müşteriler
--
-- v_borclu adında bir view kur: musteri_id, ad ve borc. Borç, müşterinin kargolarının toplam
-- ücretinden ödenen toplamı çıkarınca kalandır. Yalnızca borcu 0'dan büyük olanlar gelsin.

CREATE OR REPLACE VIEW v_borclu AS
SELECT ...
;

CALL kontrol('29.1');

----------------------------------------------------------------------------------------------------
-- 29.2  Maaşı gizle
--
-- İnsan kaynakları dışındakiler için v_rehber adında bir view kur: ad_soyad (ad, boşluk, soyad),
-- gorev, sube (şubenin adı). Ayrılmış çalışanlar görünmesin, maaş da görünmesin.

-- Komutunu buraya yaz:


CALL kontrol('29.2');
