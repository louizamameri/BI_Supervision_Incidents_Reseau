import csv
import random
from datetime import datetime, timedelta
from pathlib import Path

SERVER = r'localhost'
DATABASE = 'BI_Supervision_Incidents_Reseau_OLTP'
DEBUT = datetime(2026, 1, 1)
FIN = datetime(2026, 7, 1)


def generer(csv_path):
    rng = random.Random(42)
    sites = [(1,'Site Alger','Alger','Centre'),
             (2,'Site Tizi Ouzou','Tizi Ouzou','Centre'),
             (3,'Site Oran','Oran','Ouest'),
             (4,'Site Constantine','Constantine','Est'),
             (5,'Site Ouargla','Ouargla','Sud')]
    types = ['Routeur','Commutateur','Serveur',"Point d'accès"]
    equipements = []
    for i in range(1,31):
        t = rng.choice(types)
        equipements.append((i,f'EQ-{i:03d}',f'{t}-{i:03d}',t,(i-1)//6+1))
    # Convention cyclique observee dans le CSV original.
    refs = {f'INC-{i:03d}':i for i in range(1,66)}
    dates = {i:[] for i in refs.values()}
    with open(csv_path,encoding='utf-8-sig',newline='') as f:
        for row in csv.DictReader(f,delimiter=';'):
            i = refs.get(row['Ref_Incident'].strip())
            if i is None or row['Code_Equipement'].strip() != f'EQ-{(i-1)%30+1:03d}':
                continue
            for fmt in ('%Y-%m-%d','%d/%m/%Y','%d-%m-%Y','%Y/%m/%d'):
                try:
                    d = datetime.strptime(row['Date_Intervention'].strip(),fmt)
                except ValueError:
                    continue
                if DEBUT <= d < FIN:
                    dates[i].append(d)
                break
    incidents = []
    for i in range(1,66):
        eq = (i-1)%30+1
        if dates[i]:
            detection = max(DEBUT,min(dates[i])-timedelta(hours=rng.randint(1,48)))
            cloture = min(FIN-timedelta(seconds=1),max(dates[i])+timedelta(days=1))
        else:
            detection = DEBUT+timedelta(hours=rng.randrange(24*176))
            cloture = detection+timedelta(hours=rng.randint(2,48))
        etat = rng.choices(['Résolu', 'En cours', 'Ouvert'], weights=[80, 10, 10], k=1)[0]
        if etat != 'Résolu':
            cloture = None
        t = rng.choice(['Panne matérielle','Surcharge CPU','Saturation mémoire','Congestion réseau','Latence élevée','Perte de connectivité'])
        g = rng.choice(['Faible','Moyenne','Élevée','Critique'])
        incident = (i,f'INC-{i:03d}',detection,t,g,etat,cloture,eq)
        incidents.append(incident)
    # Cinq équipements ont un profil plus exposé aux dégradations.
    # Les périodes sont simulées indépendamment des incidents.
    equipements_sensibles = set(rng.sample(range(1, 31), 5))
    profils = {eq: rng.uniform(0, 1) for eq in range(1, 31)}
    jours_degrades = {
        eq: set(rng.sample(range((FIN - DEBUT).days),
                           60 if eq in equipements_sensibles else 10))
        for eq in range(1, 31)
    }
    releves = []
    instant = DEBUT
    while instant < FIN:
        for eq in range(1,31):
            jour = (instant - DEBUT).days
            profil = profils[eq]
            if jour in jours_degrades[eq]:
                cpu = rng.uniform(80, 100)
                mem = rng.uniform(80, 100)
                lat = rng.uniform(80, 300)
            else:
                cpu = rng.uniform(15 + 20 * profil, 50 + 20 * profil)
                mem = rng.uniform(20 + 20 * profil, 55 + 20 * profil)
                lat = rng.uniform(5 + 10 * profil, 30 + 20 * profil)
            traf = rng.uniform(0, 1000)
            releves.append((len(releves)+1,instant,round(cpu,2),round(mem,2),round(traf,2),round(lat,2),eq))
        instant += timedelta(hours=1)
    # Verification avant toute insertion.
    assert len(sites)==5 and len(equipements)==30 and len(incidents)==65 and len(releves)==130320
    assert len({(r[6],r[1]) for r in releves})==len(releves)
    for i,code,d,t,g,e,c,eq in incidents:
        assert DEBUT <= d < FIN
        assert (e=='Résolu') == (c is not None)
        assert c is None or d <= c < FIN
        assert all(d <= v and (c is None or v <= c) for v in dates[i])
    return sites,equipements,incidents,releves


def main():
    import pyodbc
    sources = Path(__file__).resolve().parent.parent / 'BI_Supervision_Incidents_Reseau_Sources'
    fichiers = list(sources.glob('registre_interventions_externe*.csv'))
    if len(fichiers)!=1:
        raise ValueError('Le dossier Sources doit contenir exactement un CSV original.')
    donnees = generer(fichiers[0])
    driver = next((d for d in ('ODBC Driver 18 for SQL Server','ODBC Driver 17 for SQL Server') if d in pyodbc.drivers()),None)
    if not driver:
        raise RuntimeError('Pilote ODBC introuvable.')
    cn = pyodbc.connect(f'DRIVER={{{driver}}};SERVER={SERVER};DATABASE={DATABASE};Trusted_Connection=yes;TrustServerCertificate=yes;',autocommit=False)
    cur = cn.cursor()
    tables = [('SITE','id_site,nom_site,ville,region'),('EQUIPEMENT','id_equipement,code_equipement,nom,type,id_site'),('INCIDENT','id_incident,code_incident,date_detection,type,gravite,etat,date_cloture,id_equipement'),('RELEVE_PERFORMANCE','id_releve,date_heure,cpu,memoire,trafic,latence,id_equipement')]
    try:
        for table,_ in tables:
            if cur.execute(f'SELECT COUNT(*) FROM dbo.{table}').fetchone()[0]:
                raise RuntimeError(f'Table {table} non vide. Aucune suppression effectuee.')
        for (table,colonnes),lignes in zip(tables,donnees):
            params = ','.join('?' for _ in colonnes.split(','))
            cur.fast_executemany = True
            cur.executemany(f'INSERT INTO dbo.{table} ({colonnes}) VALUES ({params})',lignes)
            n = cur.execute(f'SELECT COUNT(*) FROM dbo.{table}').fetchone()[0]
            if n != len(lignes): raise RuntimeError(f'Nombre incorrect dans {table}')
            print(f'{table} : {n} lignes inserees.')
        cn.commit()
        print('[SUCCÈS] Alimentation OLTP terminee.')
    except Exception:
        cn.rollback()
        raise
    finally:
        cur.close()
        cn.close()

if __name__ == '__main__':
    main()
