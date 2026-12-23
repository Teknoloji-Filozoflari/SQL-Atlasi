import oracledb

with oracledb.connect(user="ogren", password="ogren", dsn="localhost:1521/FREEPDB1") as baglanti:
    with baglanti.cursor() as komut:
        sube = komut.var(str)
        liste = komut.var(oracledb.DB_TYPE_CURSOR)
        komut.callproc("bekleyen_kargolar", [4, sube, liste])

        print("Şube:", sube.getvalue())
        for takip_no, durum in liste.getvalue():
            print(f"{takip_no}  {durum}")
