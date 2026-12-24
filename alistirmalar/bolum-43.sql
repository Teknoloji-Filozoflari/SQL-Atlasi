-- 43. bölüm: Hazır paketler ve zamanlanmış işler
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 43.1  Rastgele kod
--
-- rastgele_kod adında bir fonksiyon yaz: p_uzunluk alsın (varsayılan 10), büyük harf ve rakamlardan
-- oluşan o uzunlukta bir metin döndürsün.

-- Komutunu buraya yaz:


SELECT * FROM kontrol('43.1');

----------------------------------------------------------------------------------------------------
-- 43.2  Haftalık iş kur
--
-- HAFTALIK_TEMIZLIK adında bir scheduler işi kur. Türkiye saatiyle her pazar 04:00'te temizlik_yap
-- prosedürünü çalıştırsın ve açık (enabled) olsun.

-- Önce bunu çalıştır:
BEGIN
  FOR j IN (SELECT job_name FROM user_scheduler_jobs WHERE job_name = 'HAFTALIK_TEMIZLIK') LOOP
    DBMS_SCHEDULER.DROP_JOB(j.job_name);
  END LOOP;
END;
/
CREATE OR REPLACE PROCEDURE temizlik_yap IS
BEGIN
  NULL;
END;
/

-- Komutunu buraya yaz:


SELECT * FROM kontrol('43.2');
