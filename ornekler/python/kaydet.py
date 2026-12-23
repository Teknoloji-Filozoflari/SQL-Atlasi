import oracledb

with oracledb.connect(user="ogren", password="ogren", dsn="localhost:1521/FREEPDB1") as baglanti:
    with baglanti.cursor() as komut:

        def durum():
            komut.execute("SELECT durum FROM gonderi WHERE gonderi_id = 1048")
            return komut.fetchone()[0]

        try:
            komut.execute("UPDATE gonderi SET durum = 'TESLIM', teslim_tarihi = SYSDATE WHERE gonderi_id = 1048")
            print("1. adım tamam, durum:", durum())

            # 99 numaralı şube yok, bu satır hata verecek
            komut.execute("INSERT INTO hareket VALUES (9001, 1048, 99, 'TESLIM', SYSDATE)")
            baglanti.commit()
        except oracledb.DatabaseError as hata:
            baglanti.rollback()
            print("2. adım hata verdi, numarası", hata.args[0].code)

        print("Sonunda durum:", durum())
