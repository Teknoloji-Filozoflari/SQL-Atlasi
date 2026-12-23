import oracledb

okunan = ["LK2600418", "LK2602268", "YANLIS-01", "LK2602305"]

with oracledb.connect(user="ogren", password="ogren", dsn="localhost:1521/FREEPDB1") as baglanti:
    with baglanti.cursor() as komut:
        komut.executemany("""
            INSERT INTO odev_61_okutma (takip_no, gonderi_id)
            SELECT :takip_no, (SELECT gonderi_id FROM gonderi WHERE takip_no = :takip_no) FROM dual""",
            [dict(takip_no=no) for no in okunan])
    baglanti.commit()
    print(len(okunan), "okutma kaydedildi")
