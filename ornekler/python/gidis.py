import oracledb

with oracledb.connect(user="ogren", password="ogren", dsn="localhost:1521/FREEPDB1") as baglanti:

    def oku(sql, *deger):
        with baglanti.cursor() as komut:
            komut.execute(sql, deger)
            return [satir[0] for satir in komut]

    def gidis():
        return oku("""
            SELECT m.value FROM v$mystat m JOIN v$statname n ON n.statistic# = m.statistic#
            WHERE  n.name = 'SQL*Net roundtrips to/from client'""")[0]

    once = gidis()   # aşağıda 1 çıkarıyoruz: ölçümün kendisi de bir gidiş
    adlar = []
    for kurye in oku("SELECT DISTINCT kurye_id FROM gonderi WHERE kurye_id IS NOT NULL"):
        adlar += oku("SELECT ad FROM calisan WHERE calisan_id = :id", kurye)
    print(f"Döngüyle:  {len(adlar)} kurye, {gidis() - once - 1} gidiş dönüş")

    once = gidis()
    adlar = oku("SELECT ad FROM calisan WHERE calisan_id IN (SELECT kurye_id FROM gonderi)")
    print(f"Tek sorgu: {len(adlar)} kurye, {gidis() - once - 1} gidiş dönüş")
