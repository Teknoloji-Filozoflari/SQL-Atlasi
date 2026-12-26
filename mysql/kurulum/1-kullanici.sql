-- 1. adım. Bunu tek başına çalıştırman gerekmez: Docker'da kendiliğinden, Docker'sız kurulumda yukle.sql ile çalışır.
-- "atlas" veritabanını ve içinde her şeyi yapabilen "ogren" kullanıcısını açar. Parolası da "ogren".
-- Bu sunucu yalnızca kendi bilgisayarında dursun, dışarıya açma.

-- utf8mb4_turkish_ci: metinler Türkçe alfabeyle sıralansın (c, ç, d ... ı, i), UPPER(sehir) İSTANBUL versin diye.
CREATE DATABASE IF NOT EXISTS atlas CHARACTER SET utf8mb4 COLLATE utf8mb4_turkish_ci;

CREATE USER IF NOT EXISTS 'ogren'@'%' IDENTIFIED BY 'ogren';
GRANT ALL ON atlas.* TO 'ogren'@'%';

USE atlas;
