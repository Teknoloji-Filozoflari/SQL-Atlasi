-- Örnek veriyi yükler. sqlcmd ile çalışır, DBeaver ile değil.
-- SQL Atlası klasöründe:   sqlcmd -S localhost -E -C -i sqlserver/kurulum/yukle.sql
-- Yeniden çalıştırınca tablolar ilk haline döner, çözdüğün soruların kaydı silinmez.
:on error exit
:r sqlserver/kurulum/1-kullanici.sql
USE atlas;
GO
:r sqlserver/kurulum/2-leylek.sql
