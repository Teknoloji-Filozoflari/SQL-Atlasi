-- 69. bölüm: "APEX: veritabanından web uygulaması"
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 69.1  Kontrol fonksiyonu
--
-- Kargo kabul ekranı için kabul_hatasi(p_telefon VARCHAR2, p_desi NUMBER) RETURN VARCHAR2 yaz. Sorun
-- yoksa boş dönsün. p_telefon içindeki rakamların sayısı 10 değilse Telefon 10 haneli olmalı., p_desi
-- boşsa ya da 1 ile 150 arasında değilse Desi 1 ile 150 arasında olmalı. dönsün. İkisi de yanlışsa
-- telefon mesajı gelsin. Boş telefon da hatalıdır.

-- Komutunu buraya yaz:


SELECT * FROM kontrol('69.1');

----------------------------------------------------------------------------------------------------
-- 69.2  Boş kutu "hepsi" demek
--
-- Panodaki kart, iki süzgece göre kargo sayısını gösterecek. kargo_sayisi(p_sehir VARCHAR2, p_durum
-- VARCHAR2) RETURN NUMBER yaz: varış şubesinin şehri p_sehir, durumu p_durum olan kargoların sayısını
-- döndürsün. Bir parametre boşsa o süzgeç uygulanmasın. İkisi de boşsa bütün kargolar sayılsın.

-- Komutunu buraya yaz:


SELECT * FROM kontrol('69.2');
