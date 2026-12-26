-- Örnek veriyi yükler. mysql programı ile çalışır, DBeaver ile değil.
-- SQL Atlası klasöründe:   mysql -u root -p --default-character-set=utf8mb4 --commands -e "source mysql/kurulum/yukle.sql"
-- Yeniden çalıştırınca tablolar ilk haline döner, çözdüğün soruların kaydı silinmez.
source mysql/kurulum/1-kullanici.sql
source mysql/kurulum/2-leylek.sql
source mysql/kurulum/3-saat-dilimi.sql
