-- 1. adım. Bunu tek başına çalıştırman gerekmez: Docker'da kendiliğinden, Docker'sız kurulumda yukle.sql ile çalışır.
-- "ogren" adında bir kullanıcı ve onun sahibi olduğu "atlas" veritabanını açar. Parolası da "ogren".
-- Bu sunucu yalnızca kendi bilgisayarında dursun, dışarıya açma.

-- Turkish_100_CI_AS: metinler Türk alfabesiyle sıralansın (c, ç, d ... ı, i), büyük küçük harf ayrımı olmasın diye.
IF DB_ID(N'atlas') IS NULL
  CREATE DATABASE atlas COLLATE Turkish_100_CI_AS;
GO

-- us_english: hata mesajları her bilgisayarda İngilizce gelsin. Sayfadakiyle karşılaştırması ve internette araması kolay olur.
IF SUSER_ID(N'ogren') IS NULL
  CREATE LOGIN ogren WITH PASSWORD = N'ogren', CHECK_POLICY = OFF, DEFAULT_DATABASE = atlas, DEFAULT_LANGUAGE = us_english;
GO
ALTER AUTHORIZATION ON DATABASE::atlas TO ogren;
GO
