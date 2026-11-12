CREATE SCHEMA admin AUTHORIZATION dbo;
GO
CREATE SCHEMA sec AUTHORIZATION dbo;
GO
CREATE SCHEMA lkp AUTHORIZATION dbo;
GO
CREATE SCHEMA crm AUTHORIZATION dbo;
GO
CREATE SCHEMA ar AUTHORIZATION dbo;
GO
CREATE SCHEMA ap AUTHORIZATION dbo;
GO
CREATE SCHEMA support AUTHORIZATION dbo;
GO
CREATE SCHEMA help AUTHORIZATION dbo;
GO
CREATE SCHEMA ai AUTHORIZATION dbo;
GO
-- Ask Pilo's reporting views (handoff 24): the only objects the pillar_ai_reader login can read
CREATE SCHEMA rpt AUTHORIZATION dbo;
GO
-- Client scoping (handoff 27): the question bank, one intake per client, answers and Pilo scope drafts
CREATE SCHEMA scope AUTHORIZATION dbo;
