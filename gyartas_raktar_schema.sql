-- =====================================================================
--  Gyartasi nyomonkovetesi es raktarkezelo rendszer - adatbazis sema
--  Motor: MySQL / MariaDB (InnoDB, utf8mb4)
-- =====================================================================

SET FOREIGN_KEY_CHECKS = 0;

-- =====================================================================
--  1. TORZSADATOK
-- =====================================================================

-- Partnerek (beszallitok es vevok)
CREATE TABLE partner (
    partner_id     INT AUTO_INCREMENT PRIMARY KEY,
    nev            VARCHAR(200) NOT NULL,
    tipus          ENUM('beszallito','vevo','mindketto') NOT NULL,
    adoszam        VARCHAR(30),
    cim            VARCHAR(300),
    kapcsolattarto VARCHAR(150),
    email          VARCHAR(150),
    telefon        VARCHAR(50),
    aktiv          BOOLEAN NOT NULL DEFAULT TRUE,
    letrehozva     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Alapanyag / csomagoloanyag torzs
CREATE TABLE alapanyag (
    anyag_id            INT AUTO_INCREMENT PRIMARY KEY,
    megnevezes          VARCHAR(200) NOT NULL,
    tipus               ENUM('alapanyag','csomagoloanyag') NOT NULL,
    mertekegyseg        VARCHAR(20) NOT NULL,
    alap_beszallito_id  INT,
    minimum_keszlet     DECIMAL(14,3) NOT NULL DEFAULT 0,
    ujrarendelesi_menny DECIMAL(14,3) NOT NULL DEFAULT 0,
    atfutasi_ido_nap    INT NOT NULL DEFAULT 0,
    eltarthatosag_nap   INT,
    aktiv               BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_anyag_beszallito FOREIGN KEY (alap_beszallito_id)
        REFERENCES partner(partner_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Kesztermek torzs
CREATE TABLE kesztermek (
    termek_id         INT AUTO_INCREMENT PRIMARY KEY,
    megnevezes        VARCHAR(200) NOT NULL,
    cikkszam          VARCHAR(60) UNIQUE,
    vonalkod_ean      VARCHAR(20) UNIQUE,
    mertekegyseg      VARCHAR(20) NOT NULL,
    minimum_keszlet   DECIMAL(14,3) NOT NULL DEFAULT 0,
    eltarthatosag_nap INT,
    aktiv             BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Recept / anyagjegyzek (BOM): mely termekhez mely anyag es mennyi kell
CREATE TABLE recept (
    recept_id      INT AUTO_INCREMENT PRIMARY KEY,
    termek_id      INT NOT NULL,
    anyag_id       INT NOT NULL,
    szukseges_menny DECIMAL(14,4) NOT NULL,
    CONSTRAINT fk_recept_termek FOREIGN KEY (termek_id) REFERENCES kesztermek(termek_id),
    CONSTRAINT fk_recept_anyag  FOREIGN KEY (anyag_id)  REFERENCES alapanyag(anyag_id),
    UNIQUE KEY uq_recept (termek_id, anyag_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Raktarak
CREATE TABLE raktar (
    raktar_id INT AUTO_INCREMENT PRIMARY KEY,
    nev       VARCHAR(150) NOT NULL,
    cim       VARCHAR(300),
    tipus     VARCHAR(60)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Felhasznalok (naplozas / audit)
CREATE TABLE felhasznalo (
    felhasznalo_id INT AUTO_INCREMENT PRIMARY KEY,
    nev            VARCHAR(150) NOT NULL,
    szerepkor      VARCHAR(60),
    aktiv          BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =====================================================================
--  2. BESZERZES ES BEERKEZES
-- =====================================================================

-- Megrendeles (beszerzes) - a fogyasfigyelmeztetesbol generalva
CREATE TABLE megrendeles (
    rendeles_id   INT AUTO_INCREMENT PRIMARY KEY,
    beszallito_id INT NOT NULL,
    anyag_id      INT NOT NULL,
    mennyiseg     DECIMAL(14,3) NOT NULL,
    datum         DATE NOT NULL,
    allapot       ENUM('nyitott','leadva','reszben_teljesult','teljesult','stornozott')
                  NOT NULL DEFAULT 'nyitott',
    CONSTRAINT fk_rendeles_beszallito FOREIGN KEY (beszallito_id) REFERENCES partner(partner_id),
    CONSTRAINT fk_rendeles_anyag      FOREIGN KEY (anyag_id)      REFERENCES alapanyag(anyag_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Lot / tetel nyilvantartas - a visszakoveteshez (anyag VAGY termek lot)
CREATE TABLE lot (
    lot_id       INT AUTO_INCREMENT PRIMARY KEY,
    anyag_id     INT,
    termek_id    INT,
    lotszam      VARCHAR(80) NOT NULL,
    szarmazas    ENUM('bevetelezes','gyartas') NOT NULL,
    datum        DATE NOT NULL,
    lejarat      DATE,
    maradek_menny DECIMAL(14,3) NOT NULL DEFAULT 0,
    CONSTRAINT fk_lot_anyag  FOREIGN KEY (anyag_id)  REFERENCES alapanyag(anyag_id),
    CONSTRAINT fk_lot_termek FOREIGN KEY (termek_id) REFERENCES kesztermek(termek_id),
    CONSTRAINT chk_lot_tipus CHECK (
        (anyag_id IS NOT NULL AND termek_id IS NULL) OR
        (anyag_id IS NULL AND termek_id IS NOT NULL)
    ),
    UNIQUE KEY uq_lot (lotszam, anyag_id, termek_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Bevetelezes - itt keletkezik minden beszallitoi lot
CREATE TABLE bevetelezes (
    bevet_id           INT AUTO_INCREMENT PRIMARY KEY,
    anyag_id           INT NOT NULL,
    beszallito_id      INT NOT NULL,
    megrendeles_id     INT,
    lot_id             INT NOT NULL,
    beszallitoi_lotszam VARCHAR(80),
    beerkezes_datum    DATE NOT NULL,
    lejarat            DATE,
    mennyiseg          DECIMAL(14,3) NOT NULL,
    egysegar           DECIMAL(14,2),
    raktar_id          INT NOT NULL,
    minosegi_biz       VARCHAR(200),
    CONSTRAINT fk_bevet_anyag      FOREIGN KEY (anyag_id)       REFERENCES alapanyag(anyag_id),
    CONSTRAINT fk_bevet_beszallito FOREIGN KEY (beszallito_id)  REFERENCES partner(partner_id),
    CONSTRAINT fk_bevet_rendeles   FOREIGN KEY (megrendeles_id) REFERENCES megrendeles(rendeles_id),
    CONSTRAINT fk_bevet_lot        FOREIGN KEY (lot_id)         REFERENCES lot(lot_id),
    CONSTRAINT fk_bevet_raktar     FOREIGN KEY (raktar_id)      REFERENCES raktar(raktar_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =====================================================================
--  3. GYARTAS
-- =====================================================================

-- Gyartasi program (gyartasi tetel)
CREATE TABLE gyartas (
    gyartas_id     INT AUTO_INCREMENT PRIMARY KEY,
    termek_id      INT NOT NULL,
    kimeno_lot_id  INT,
    kezelo_id      INT,
    tervezett_menny DECIMAL(14,3),
    tenyleges_menny DECIMAL(14,3),
    kezdes         DATETIME,
    befejezes      DATETIME,
    gep_gyartosor  VARCHAR(100),
    allapot        ENUM('tervezett','folyamatban','kesz','leallitva') NOT NULL DEFAULT 'tervezett',
    CONSTRAINT fk_gyartas_termek FOREIGN KEY (termek_id)     REFERENCES kesztermek(termek_id),
    CONSTRAINT fk_gyartas_lot    FOREIGN KEY (kimeno_lot_id) REFERENCES lot(lot_id),
    CONSTRAINT fk_gyartas_kezelo FOREIGN KEY (kezelo_id)     REFERENCES felhasznalo(felhasznalo_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Gyartasi parameterek / eredmeny (homerseklet, ido, hozam, selejt, elteres)
CREATE TABLE gyartasi_parameter (
    param_id           INT AUTO_INCREMENT PRIMARY KEY,
    gyartas_id         INT NOT NULL,
    parameter_nev      VARCHAR(100) NOT NULL,
    ertek              VARCHAR(100),
    elteres_megjegyzes VARCHAR(300),
    CONSTRAINT fk_param_gyartas FOREIGN KEY (gyartas_id) REFERENCES gyartas(gyartas_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Gyartasi felhasznalas - mely alapanyag-lot mely gyartasba epult (visszakovetes)
CREATE TABLE gyartasi_felhasznalas (
    felhasznalas_id  INT AUTO_INCREMENT PRIMARY KEY,
    gyartas_id       INT NOT NULL,
    anyag_id         INT NOT NULL,
    lot_id           INT NOT NULL,
    felhasznalt_menny DECIMAL(14,4) NOT NULL,
    CONSTRAINT fk_felh_gyartas FOREIGN KEY (gyartas_id) REFERENCES gyartas(gyartas_id),
    CONSTRAINT fk_felh_anyag   FOREIGN KEY (anyag_id)   REFERENCES alapanyag(anyag_id),
    CONSTRAINT fk_felh_lot     FOREIGN KEY (lot_id)     REFERENCES lot(lot_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =====================================================================
--  4. KESZLET, MOZGAS, ERTEKESITES, VONALKOD
-- =====================================================================

-- Keszlet (raktaranként, lotonként)
CREATE TABLE keszlet (
    keszlet_id  INT AUTO_INCREMENT PRIMARY KEY,
    raktar_id   INT NOT NULL,
    anyag_id    INT,
    termek_id   INT,
    lot_id      INT NOT NULL,
    mennyiseg   DECIMAL(14,3) NOT NULL DEFAULT 0,
    tarolohely  VARCHAR(60),
    vonalkod    VARCHAR(60),
    CONSTRAINT fk_keszlet_raktar FOREIGN KEY (raktar_id) REFERENCES raktar(raktar_id),
    CONSTRAINT fk_keszlet_anyag  FOREIGN KEY (anyag_id)  REFERENCES alapanyag(anyag_id),
    CONSTRAINT fk_keszlet_termek FOREIGN KEY (termek_id) REFERENCES kesztermek(termek_id),
    CONSTRAINT fk_keszlet_lot    FOREIGN KEY (lot_id)    REFERENCES lot(lot_id),
    UNIQUE KEY uq_keszlet (raktar_id, lot_id, tarolohely)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Keszletmozgas - minden be/ki/athelyezes/gyartasi mozgas
CREATE TABLE keszletmozgas (
    mozgas_id     INT AUTO_INCREMENT PRIMARY KEY,
    tipus         ENUM('bevet','kivet','athelyezes','gyartasba','gyartasbol') NOT NULL,
    lot_id        INT NOT NULL,
    honnan_raktar INT,
    hova_raktar   INT,
    mennyiseg     DECIMAL(14,3) NOT NULL,
    datum         DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    felhasznalo_id INT,
    hivatkozas    VARCHAR(150),
    CONSTRAINT fk_mozgas_lot     FOREIGN KEY (lot_id)         REFERENCES lot(lot_id),
    CONSTRAINT fk_mozgas_honnan  FOREIGN KEY (honnan_raktar)  REFERENCES raktar(raktar_id),
    CONSTRAINT fk_mozgas_hova    FOREIGN KEY (hova_raktar)    REFERENCES raktar(raktar_id),
    CONSTRAINT fk_mozgas_felh    FOREIGN KEY (felhasznalo_id) REFERENCES felhasznalo(felhasznalo_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Ertekesites / kiszallitas - mely cegnek mely termek/lot ment ki
CREATE TABLE ertekesites (
    ertekesites_id   INT AUTO_INCREMENT PRIMARY KEY,
    vevo_id          INT NOT NULL,
    termek_id        INT NOT NULL,
    lot_id           INT NOT NULL,
    raktar_id        INT NOT NULL,
    mennyiseg        DECIMAL(14,3) NOT NULL,
    datum            DATE NOT NULL,
    egysegar         DECIMAL(14,2),
    szamla_hivatkozas VARCHAR(80),
    CONSTRAINT fk_ert_vevo   FOREIGN KEY (vevo_id)   REFERENCES partner(partner_id),
    CONSTRAINT fk_ert_termek FOREIGN KEY (termek_id) REFERENCES kesztermek(termek_id),
    CONSTRAINT fk_ert_lot    FOREIGN KEY (lot_id)    REFERENCES lot(lot_id),
    CONSTRAINT fk_ert_raktar FOREIGN KEY (raktar_id) REFERENCES raktar(raktar_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Vonalkod-olvasasi naplo
CREATE TABLE vonalkod_naplo (
    olvasas_id     INT AUTO_INCREMENT PRIMARY KEY,
    vonalkod       VARCHAR(60) NOT NULL,
    muvelet        VARCHAR(60),
    raktar_id      INT,
    felhasznalo_id INT,
    idobelyeg      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_vk_raktar FOREIGN KEY (raktar_id)      REFERENCES raktar(raktar_id),
    CONSTRAINT fk_vk_felh   FOREIGN KEY (felhasznalo_id) REFERENCES felhasznalo(felhasznalo_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =====================================================================
--  5. INDEXEK (gyakori lekerdezesekhez)
-- =====================================================================
CREATE INDEX idx_lot_lotszam        ON lot(lotszam);
CREATE INDEX idx_bevet_datum        ON bevetelezes(beerkezes_datum);
CREATE INDEX idx_keszlet_raktar     ON keszlet(raktar_id);
CREATE INDEX idx_mozgas_datum       ON keszletmozgas(datum);
CREATE INDEX idx_ert_vevo           ON ertekesites(vevo_id);
CREATE INDEX idx_ert_lot            ON ertekesites(lot_id);
CREATE INDEX idx_vk_vonalkod        ON vonalkod_naplo(vonalkod);

-- =====================================================================
--  6. SEGED-NEZETEK (keszletosszesites + fogyasfigyelmeztetes)
-- =====================================================================

-- Alapanyag-keszlet osszesitve + rendelesi jelzes
CREATE OR REPLACE VIEW v_alapanyag_keszlet AS
SELECT  a.anyag_id,
        a.megnevezes,
        a.tipus,
        a.mertekegyseg,
        COALESCE(SUM(k.mennyiseg),0)          AS osszes_keszlet,
        a.minimum_keszlet,
        a.ujrarendelesi_menny,
        CASE WHEN COALESCE(SUM(k.mennyiseg),0) <= a.minimum_keszlet
             THEN 'RENDELNI' ELSE 'OK' END    AS jelzes
FROM    alapanyag a
LEFT JOIN keszlet k ON k.anyag_id = a.anyag_id
GROUP BY a.anyag_id;

-- Kesztermek-keszlet raktaranként
CREATE OR REPLACE VIEW v_termek_keszlet AS
SELECT  t.termek_id,
        t.megnevezes,
        r.raktar_id,
        r.nev AS raktar,
        COALESCE(SUM(k.mennyiseg),0) AS keszlet,
        t.minimum_keszlet,
        CASE WHEN COALESCE(SUM(k.mennyiseg),0) <= t.minimum_keszlet
             THEN 'ALACSONY' ELSE 'OK' END AS jelzes
FROM    kesztermek t
CROSS JOIN raktar r
LEFT JOIN keszlet k ON k.termek_id = t.termek_id AND k.raktar_id = r.raktar_id
GROUP BY t.termek_id, r.raktar_id;

-- Teljes visszakovetes: alapanyag-lot -> gyartas -> kesztermek-lot -> vevo
CREATE OR REPLACE VIEW v_visszakovetes AS
SELECT  al.lotszam       AS alapanyag_lot,
        a.megnevezes     AS alapanyag,
        g.gyartas_id,
        t.megnevezes     AS kesztermek,
        tl.lotszam       AS kesztermek_lot,
        e.datum          AS eladas_datum,
        p.nev            AS vevo
FROM    gyartasi_felhasznalas gf
JOIN    lot al        ON al.lot_id = gf.lot_id
JOIN    alapanyag a   ON a.anyag_id = gf.anyag_id
JOIN    gyartas g     ON g.gyartas_id = gf.gyartas_id
JOIN    kesztermek t  ON t.termek_id = g.termek_id
LEFT JOIN lot tl      ON tl.lot_id = g.kimeno_lot_id
LEFT JOIN ertekesites e ON e.lot_id = g.kimeno_lot_id
LEFT JOIN partner p   ON p.partner_id = e.vevo_id;

SET FOREIGN_KEY_CHECKS = 1;
-- =====================================================================
--  VEGE
-- =====================================================================
