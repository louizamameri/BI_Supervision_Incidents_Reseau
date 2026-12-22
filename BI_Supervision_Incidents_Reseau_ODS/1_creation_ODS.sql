IF DB_ID('BI_Supervision_Incidents_Reseau_ODS') IS NULL
    CREATE DATABASE BI_Supervision_Incidents_Reseau_ODS;
GO
USE BI_Supervision_Incidents_Reseau_ODS;
GO
-- Staging : copie brute du CSV, tout en texte
CREATE TABLE stg_Intervention (
    Ref_Intervention NVARCHAR(100), Code_Equipement NVARCHAR(100), Ref_Incident NVARCHAR(100),
    Date_Intervention NVARCHAR(100), Technicien NVARCHAR(100), Type_Intervention NVARCHAR(100),
    Description NVARCHAR(200), Duree_Minutes NVARCHAR(100), Cout_DA NVARCHAR(100),
    Statut NVARCHAR(100), NomFichier NVARCHAR(200));
-- Copies de l'OLTP (mêmes types que la source)
CREATE TABLE ods_Site (id_site INT PRIMARY KEY, nom_site NVARCHAR(100), ville NVARCHAR(100), region NVARCHAR(100));
CREATE TABLE ods_Equipement (id_equipement INT PRIMARY KEY, code_equipement VARCHAR(20), nom NVARCHAR(100), type NVARCHAR(50), id_site INT);
CREATE TABLE ods_Releve (id_releve INT PRIMARY KEY, date_heure DATETIME2, cpu DECIMAL(5,2), memoire DECIMAL(5,2), trafic DECIMAL(12,2), latence DECIMAL(10,2), id_equipement INT);
CREATE TABLE ods_Incident (id_incident INT PRIMARY KEY, code_incident VARCHAR(20), date_detection DATETIME2, type NVARCHAR(100), gravite NVARCHAR(50), etat NVARCHAR(50), date_cloture DATETIME2, id_equipement INT);
-- Données CSV validées
CREATE TABLE ods_Intervention (
    Ref_Intervention NVARCHAR(100) PRIMARY KEY, code_equipement NVARCHAR(100), code_incident NVARCHAR(100),
    date_intervention DATE NOT NULL, technicien NVARCHAR(100), type_intervention NVARCHAR(100),
    statut NVARCHAR(50), duree_minutes INT NULL, cout_da DECIMAL(12,2) NULL, NomFichier NVARCHAR(200));
-- Lignes écartées
CREATE TABLE ods_Rejet (
    id INT IDENTITY PRIMARY KEY, NomFichier NVARCHAR(200), Ref_Intervention NVARCHAR(100),
    Categorie NVARCHAR(20), MotifRejet NVARCHAR(200), LigneBrute NVARCHAR(2000),
    DateRejet DATETIME2 DEFAULT SYSDATETIME());
-- Anomalies corrigées ou signalées
CREATE TABLE ods_Anomalie (
    id INT IDENTITY PRIMARY KEY, Ref_Intervention NVARCHAR(100), Colonne NVARCHAR(50),
    ValeurOrigine NVARCHAR(200), Action NVARCHAR(20), Motif NVARCHAR(200));
-- Journal ETL (jamais vidé)
CREATE TABLE etl_Journal (
    id INT IDENTITY PRIMARY KEY, DateHeure DATETIME2 DEFAULT SYSDATETIME(), Etape NVARCHAR(200),
    Statut NVARCHAR(20), Lues INT, Chargees INT, Doublons INT, Corrigees INT, Rejetees INT,
    Quarantaine INT, Message NVARCHAR(MAX));
GO
CREATE PROCEDURE dbo.sp_Journal @etape NVARCHAR(10) AS
BEGIN
    SET NOCOUNT ON;
    IF @etape = N'01'
        INSERT etl_Journal (Etape, Statut, Lues, Chargees)
        SELECT N'01 OLTP - ' + t, N'Succès', n_src, n_ods FROM (VALUES
          (N'SITE', (SELECT COUNT(*) FROM BI_Supervision_Incidents_Reseau_OLTP.dbo.SITE), (SELECT COUNT(*) FROM ods_Site)),
          (N'EQUIPEMENT', (SELECT COUNT(*) FROM BI_Supervision_Incidents_Reseau_OLTP.dbo.EQUIPEMENT), (SELECT COUNT(*) FROM ods_Equipement)),
          (N'INCIDENT', (SELECT COUNT(*) FROM BI_Supervision_Incidents_Reseau_OLTP.dbo.INCIDENT), (SELECT COUNT(*) FROM ods_Incident)),
          (N'RELEVE', (SELECT COUNT(*) FROM BI_Supervision_Incidents_Reseau_OLTP.dbo.RELEVE_PERFORMANCE), (SELECT COUNT(*) FROM ods_Releve))
        ) v(t, n_src, n_ods);
    IF @etape = N'02'
        INSERT etl_Journal (Etape, Statut, Lues, Chargees, Doublons, Corrigees, Rejetees, Quarantaine)
        SELECT N'02 CSV', N'Succès',
          (SELECT COUNT(*) FROM stg_Intervention),
          (SELECT COUNT(*) FROM ods_Intervention),
          (SELECT COUNT(*) - COUNT(DISTINCT UPPER(LTRIM(RTRIM(Ref_Intervention)))) FROM stg_Intervention),
          (SELECT COUNT(DISTINCT Ref_Intervention) FROM ods_Anomalie WHERE Action = N'Corrigée'),
          (SELECT COUNT(*) FROM ods_Rejet WHERE Categorie = N'Rejet'),
          (SELECT COUNT(*) FROM ods_Rejet WHERE Categorie = N'Quarantaine');
    IF @etape = N'03'
        INSERT etl_Journal (Etape, Statut, Chargees)
        SELECT N'03 DW - ' + t, N'Succès', n FROM (VALUES
          (N'DIM_DATE', (SELECT COUNT(*) FROM BI_Supervision_Incidents_Reseau_DW.dbo.DIM_DATE)),
          (N'DIM_HEURE', (SELECT COUNT(*) FROM BI_Supervision_Incidents_Reseau_DW.dbo.DIM_HEURE)),
          (N'DIM_EQUIPEMENT', (SELECT COUNT(*) FROM BI_Supervision_Incidents_Reseau_DW.dbo.DIM_EQUIPEMENT)),
          (N'DIM_INCIDENT', (SELECT COUNT(*) FROM BI_Supervision_Incidents_Reseau_DW.dbo.DIM_INCIDENT)),
          (N'DIM_INTERVENTION', (SELECT COUNT(*) FROM BI_Supervision_Incidents_Reseau_DW.dbo.DIM_INTERVENTION)),
          (N'FAIT_PERFORMANCE', (SELECT COUNT(*) FROM BI_Supervision_Incidents_Reseau_DW.dbo.FAIT_PERFORMANCE)),
          (N'FAIT_INCIDENT_MAINTENANCE', (SELECT COUNT(*) FROM BI_Supervision_Incidents_Reseau_DW.dbo.FAIT_INCIDENT_MAINTENANCE))
        ) v(t, n);
END;
GO
