import oracledb

satirlar = [(n, f"BRK{n:05}") for n in range(1, 5001)]

with oracledb.connect(user="ogren", password="ogren", dsn="localhost:1521/FREEPDB1") as baglanti:
    with baglanti.cursor() as komut:
        komut.execute("TRUNCATE TABLE okutma")   # ikinci kez çalıştırabilmek için
        komut.executemany("INSERT INTO okutma (okutma_id, barkod) VALUES (:1, :2)", satirlar)   # 5000 satır, tek gidiş
        print(komut.rowcount, "satır eklendi")
    baglanti.commit()
