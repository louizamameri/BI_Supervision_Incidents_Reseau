USE master;
GO

IF DB_ID('BI_Supervision_Incidents_Reseau_DW') IS NULL
BEGIN
    CREATE DATABASE BI_Supervision_Incidents_Reseau_DW;
END;
GO

USE BI_Supervision_Incidents_Reseau_DW;
GO

USE BI_Supervision_Incidents_Reseau_DW;
GO

-- ============================================
-- 1. Dimension DATE
-- ============================================

CREATE TABLE DIM_DATE (
    id_date INT IDENTITY(1,1) PRIMARY KEY,
    date_complete DATE NOT NULL UNIQUE,
    jour INT NOT NULL,
    mois INT NOT NULL,
    trimestre INT NOT NULL,
    annee INT NOT NULL,

    CONSTRAINT CK_Date_Jour
        CHECK (jour BETWEEN 1 AND 31),

    CONSTRAINT CK_Date_Mois
        CHECK (mois BETWEEN 1 AND 12),

    CONSTRAINT CK_Date_Trimestre
        CHECK (trimestre BETWEEN 1 AND 4)
);
GO

-- ============================================
-- 2. Dimension HEURE
-- ============================================

CREATE TABLE DIM_HEURE (
    id_heure INT IDENTITY(1,1) PRIMARY KEY,
    heure INT NOT NULL UNIQUE,

    CONSTRAINT CK_Heure
        CHECK (heure BETWEEN 0 AND 23)
);
GO

-- ============================================
-- 3. Dimension EQUIPEMENT
-- ============================================

CREATE TABLE DIM_EQUIPEMENT (
    id_equipement_dw INT IDENTITY(1,1) PRIMARY KEY,
    code_equipement VARCHAR(20) NOT NULL UNIQUE,
    nom NVARCHAR(100) NOT NULL,
    type NVARCHAR(50) NOT NULL,
    site NVARCHAR(100) NOT NULL,
    ville NVARCHAR(100) NOT NULL,
    region NVARCHAR(100) NOT NULL,

    CONSTRAINT CK_Dim_Type_Equipement
        CHECK (type IN (
            N'Routeur',
            N'Commutateur',
            N'Serveur',
            N'Point d''accès'
        ))
);
GO

-- ============================================
-- 4. Dimension INCIDENT
-- ============================================

CREATE TABLE DIM_INCIDENT (
    id_incident_dw INT IDENTITY(1,1) PRIMARY KEY,
    code_incident VARCHAR(20) NOT NULL UNIQUE,
    type NVARCHAR(100) NOT NULL,
    gravite NVARCHAR(50) NOT NULL,
    etat NVARCHAR(50) NOT NULL
);
GO

-- ============================================
-- 5. Dimension INTERVENTION
-- ============================================

CREATE TABLE DIM_INTERVENTION (
    id_intervention_dw INT IDENTITY(1,1) PRIMARY KEY,
    type_intervention NVARCHAR(100) NOT NULL,
    technicien NVARCHAR(100) NOT NULL,
    statut NVARCHAR(50) NOT NULL,

    CONSTRAINT UQ_Profil_Intervention
        UNIQUE (type_intervention, technicien, statut)
);
GO