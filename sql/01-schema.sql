SET XACT_ABORT ON;
BEGIN TRANSACTION;
EXEC('CREATE SCHEMA audit');
EXEC('CREATE SCHEMA staging');
EXEC('CREATE SCHEMA ops');
EXEC('CREATE SCHEMA rpt');

CREATE TABLE audit.PortfolioVersion(VersionID int PRIMARY KEY);
INSERT audit.PortfolioVersion VALUES(1);
CREATE TABLE audit.Run(
 RunID int IDENTITY PRIMARY KEY, Seed int NOT NULL, GeneratorVersion varchar(32) NOT NULL,
 CutoffUTC datetime2(0) NOT NULL, LoadedUTC datetime2(0) NOT NULL DEFAULT SYSUTCDATETIME(),
 Status varchar(12) NOT NULL CHECK(Status IN ('Loading','Published','Failed','Archived')),
 InputCount int NOT NULL DEFAULT 0 CHECK(InputCount>=0),
 RejectCount int NOT NULL DEFAULT 0 CHECK(RejectCount>=0)
);
CREATE UNIQUE INDEX OnePublished ON audit.Run(Status) WHERE Status='Published';
CREATE TABLE staging.Reject(
 RejectID int IDENTITY PRIMARY KEY, RunID int NOT NULL REFERENCES audit.Run,
 Entity sysname NOT NULL, SourceKey varchar(100) NOT NULL,
 RuleCode varchar(40) NOT NULL, Reason nvarchar(400) NOT NULL
);
CREATE TABLE ops.Agent(AgentID int PRIMARY KEY, AgentCode varchar(12) NOT NULL UNIQUE);
CREATE TABLE ops.Queue(QueueID int PRIMARY KEY, QueueCode varchar(12) NOT NULL UNIQUE, QueueName nvarchar(80) NOT NULL);
CREATE TABLE ops.Block(
 BlockID int PRIMARY KEY, StartLocal time(0) NOT NULL UNIQUE, EndLocal time(0) NOT NULL,
 CHECK(StartLocal IN ('08:00','12:00') AND EndLocal=DATEADD(hour,4,StartLocal))
);
CREATE TABLE ops.Assignment(
 AssignmentID int PRIMARY KEY, AgentID int NOT NULL REFERENCES ops.Agent,
 QueueID int NOT NULL REFERENCES ops.Queue, ValidFrom date NOT NULL, ValidTo date NULL,
 UNIQUE(AgentID,ValidFrom), CHECK(ValidTo>ValidFrom)
);
CREATE TABLE ops.Requirement(
 WorkDate date NOT NULL, QueueID int NOT NULL REFERENCES ops.Queue,
 BlockID int NOT NULL REFERENCES ops.Block, RequiredMinutes int NOT NULL CHECK(RequiredMinutes>=0),
 PRIMARY KEY(WorkDate,QueueID,BlockID)
);
CREATE TABLE ops.Shift(
 ShiftID int PRIMARY KEY, AssignmentID int NOT NULL REFERENCES ops.Assignment,
 WorkDate date NOT NULL, BlockID int NOT NULL REFERENCES ops.Block,
 ScheduledMinutes int NOT NULL CHECK(ScheduledMinutes BETWEEN 1 AND 240),
 UNIQUE(AssignmentID,WorkDate,BlockID)
);
CREATE TABLE ops.Attendance(
 ShiftID int PRIMARY KEY REFERENCES ops.Shift,
 WorkedMinutes int NOT NULL CHECK(WorkedMinutes BETWEEN 0 AND 240),
 UnplannedMinutes int NOT NULL CHECK(UnplannedMinutes BETWEEN 0 AND 240),
 OtherLostMinutes int NOT NULL CHECK(OtherLostMinutes BETWEEN 0 AND 240),
 CHECK(WorkedMinutes+UnplannedMinutes+OtherLostMinutes<=240)
);
CREATE TABLE ops.Ticket(
 TicketID int PRIMARY KEY, QueueID int NOT NULL REFERENCES ops.Queue,
 OpenedUTC datetime2(0) NOT NULL, FirstHumanResponseUTC datetime2(0) NULL,
 CHECK(FirstHumanResponseUTC>=OpenedUTC)
);
COMMIT;
