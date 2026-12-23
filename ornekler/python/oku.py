import oracledb

with oracledb.connect(user="ogren", password="ogren", dsn="localhost:1521/FREEPDB1") as baglanti:
    with baglanti.cursor() as komut:
        komut.execute("""
            SELECT ad, kayit_tarihi, telefon
            FROM   musteri
            WHERE  sehir = :sehir
            ORDER BY ad""", sehir="İzmir")

        for ad, kayit, telefon in komut:
            print(f"{ad}, {kayit:%Y-%m-%d}, {telefon or 'telefon yok'}")
