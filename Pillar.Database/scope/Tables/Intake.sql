-- One scoping intake per client (handoff 27): the stage, Steve's fit score, branch overrides and pricing inputs.
-- Created the first time someone opens the client's Scoping tab (scope.usp_Intake_Get). Answers and drafts hang off it.
--   StageCode        lkp.SystemCode 'ScopeStage': INQUIRY, DISCOVERY, PROPOSAL, WON, LOST
--   Fit*             0 to 2 each (template fit, budget vs. scope, decision maker, timeline, ongoing work); NULL = not scored
--   BranchOverrideJson  {"crm": true, "ats": false}: Steve's hand picks, which win over the branches the API derives from answers
--   HostingCode      lkp.SystemCode 'ScopeHosting' (NULL = use their answer to P1.32); SupportTierCode 'ScopeSupportTier'
-- Saved through scope.usp_Intake_Save with a RowVer check. Answer saves don't touch this row, so they never cause a conflict.
CREATE TABLE scope.Intake
(
    Id                  INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Intake PRIMARY KEY CLUSTERED,
    PublicId            UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_Intake_PublicId DEFAULT (NEWSEQUENTIALID()),
    TenantId            INT             NOT NULL,
    ClientId            INT             NOT NULL,
    StageCode           VARCHAR(30)     NOT NULL CONSTRAINT DF_Intake_StageCode DEFAULT ('INQUIRY'),
    FitTemplate         TINYINT         NULL,
    FitBudget           TINYINT         NULL,
    FitDecisionMaker    TINYINT         NULL,
    FitTimeline         TINYINT         NULL,
    FitOngoing          TINYINT         NULL,
    BranchOverrideJson  NVARCHAR(MAX)   NULL,
    DayRate             DECIMAL(19,2)   NULL,
    ContingencyPct      DECIMAL(5,2)    NULL,
    HostingCode         VARCHAR(30)     NULL,
    SupportTierCode     VARCHAR(30)     NULL,
    SupportMonthly      DECIMAL(19,2)   NULL,
    PricingNotes        NVARCHAR(MAX)   NULL,
    StageChangedAt      DATETIME2(0)    NULL,
    CreatedAt           DATETIME2(0)    NOT NULL CONSTRAINT DF_Intake_CreatedAt DEFAULT (SYSUTCDATETIME()),
    CreatedBy           INT             NULL CONSTRAINT DF_Intake_CreatedBy DEFAULT (CONVERT(INT, SESSION_CONTEXT(N'UserId'))),
    ModifiedAt          DATETIME2(0)    NULL,
    ModifiedBy          INT             NULL,
    RowVer              ROWVERSION      NOT NULL,
    CONSTRAINT UQ_Intake_PublicId UNIQUE (PublicId),
    CONSTRAINT UQ_Intake_Tenant_Id UNIQUE (TenantId, Id),
    CONSTRAINT UQ_Intake_Tenant_Client UNIQUE (TenantId, ClientId),
    CONSTRAINT FK_Intake_Client FOREIGN KEY (TenantId, ClientId) REFERENCES crm.Client (TenantId, Id),
    CONSTRAINT FK_Intake_CreatedBy FOREIGN KEY (TenantId, CreatedBy) REFERENCES sec.AppUser (TenantId, Id),
    CONSTRAINT FK_Intake_ModifiedBy FOREIGN KEY (TenantId, ModifiedBy) REFERENCES sec.AppUser (TenantId, Id),
    CONSTRAINT CK_Intake_Stage CHECK (StageCode = 'INQUIRY' OR StageCode = 'DISCOVERY' OR StageCode = 'PROPOSAL'
        OR StageCode = 'WON' OR StageCode = 'LOST'),
    CONSTRAINT CK_Intake_Fit CHECK ((FitTemplate IS NULL OR FitTemplate <= 2) AND (FitBudget IS NULL OR FitBudget <= 2)
        AND (FitDecisionMaker IS NULL OR FitDecisionMaker <= 2) AND (FitTimeline IS NULL OR FitTimeline <= 2)
        AND (FitOngoing IS NULL OR FitOngoing <= 2)),
    CONSTRAINT CK_Intake_BranchOverrideJson CHECK (BranchOverrideJson IS NULL OR ISJSON(BranchOverrideJson) = 1),
    CONSTRAINT CK_Intake_Pricing CHECK ((DayRate IS NULL OR DayRate >= 0) AND (SupportMonthly IS NULL OR SupportMonthly >= 0)
        AND (ContingencyPct IS NULL OR (ContingencyPct >= 0 AND ContingencyPct <= 100)))
);
GO
CREATE NONCLUSTERED INDEX IX_Intake_Stage ON scope.Intake (TenantId, StageCode);
