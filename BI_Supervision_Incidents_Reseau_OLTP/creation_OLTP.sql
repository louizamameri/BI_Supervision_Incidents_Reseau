IF DB_ID('BI_Supervision_Incidents_Reseau_OLTP') IS NULL
BEGIN
    CREATE DATABASE BI_Supervision_Incidents_Reseau_OLTP;
END;
GO

USE BI_Supervision_Incidents_Reseau_OLTP;
GO

-- 1. Création de la table SITE

CREATE TABLE SITE (
    id_site INT PRIMARY KEY,
    nom_site NVARCHAR(100) NOT NULL,
    ville NVARCHAR(100) NOT NULL,
    region NVARCHAR(100) NOT NULL
);
GO

-- 2. Création de la table EQUIPEMENT

CREATE TABLE EQUIPEMENT (
    id_equipement INT PRIMARY KEY,
    code_equipement VARCHAR(20) NOT NULL UNIQUE,
    nom NVARCHAR(100) NOT NULL,
    type NVARCHAR(50) NOT NULL,
    id_site INT NOT NULL,

    CONSTRAINT FK_Equipement_Site
        FOREIGN KEY (id_site) REFERENCES SITE(id_site),

    CONSTRAINT CK_Type_Equipement
        CHECK (type IN (
            N'Routeur',
            N'Commutateur',
            N'Serveur',
            N'Point d''accès'
        ))
);
GO

-- 3. Création de la table RELEVE_PERFORMANCE

CREATE TABLE RELEVE_PERFORMANCE (
    id_releve INT PRIMARY KEY,
    date_heure DATETIME2 NOT NULL,
    cpu DECIMAL(5,2) NOT NULL,
    memoire DECIMAL(5,2) NOT NULL,
    trafic DECIMAL(12,2) NOT NULL,
    latence DECIMAL(10,2) NOT NULL,
    id_equipement INT NOT NULL,

    CONSTRAINT FK_Releve_Equipement
        FOREIGN KEY (id_equipement)
        REFERENCES EQUIPEMENT(id_equipement),

    CONSTRAINT UQ_Releve_Equipement_Date
        UNIQUE (id_equipement, date_heure),

    CONSTRAINT CK_CPU
        CHECK (cpu BETWEEN 0 AND 100),

    CONSTRAINT CK_Memoire
        CHECK (memoire BETWEEN 0 AND 100),

    CONSTRAINT CK_Trafic
        CHECK (trafic >= 0),

    CONSTRAINT CK_Latence
        CHECK (latence >= 0)
);
GO

-- 4. Création de la table INCIDENT

CREATE TABLE INCIDENT (
    id_incident INT PRIMARY KEY,
    code_incident VARCHAR(20) NOT NULL UNIQUE,
    date_detection DATETIME2 NOT NULL,
    type NVARCHAR(100) NOT NULL,
    gravite NVARCHAR(50) NOT NULL,
    etat NVARCHAR(50) NOT NULL,
    date_cloture DATETIME2 NULL,
    id_equipement INT NOT NULL,

    CONSTRAINT FK_Incident_Equipement
        FOREIGN KEY (id_equipement)
        REFERENCES EQUIPEMENT(id_equipement),

    CONSTRAINT CK_Cloture_Incident
        CHECK (
            (etat = N'Résolu'
             AND date_cloture IS NOT NULL
             AND date_cloture >= date_detection)
            OR
            (etat <> N'Résolu'
             AND date_cloture IS NULL)
        )
);
GO