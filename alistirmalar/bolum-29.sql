-- 29. bölüm: View, materialized view ve synonym
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 29.1  Borçlu müşteriler
--
-- v_borclu adında bir view kur: musteri_id, ad ve borc. Borç, müşterinin kargolarının toplam
-- ücretinden ödenen toplamı çıkarınca kalandır. Yalnızca borcu 0'dan büyük olanlar gelsin.

CREATE OR REPLACE VIEW v_borclu AS
SELECT ...
;

SELECT * FROM kontrol('29.1');

----------------------------------------------------------------------------------------------------
-- 29.2  Maaşı gizle
--
-- İnsan kaynakları dışındakiler için v_rehber adında bir view kur: ad_soyad (ad, boşluk, soyad),
-- gorev, sube (şubenin adı). Ayrılmış çalışanlar görünmesin, view üzerinden değişiklik yapılamasın.

-- Komutunu buraya yaz:


SELECT * FROM kontrol('29.2');
