IF NOT EXISTS(SELECT 1 FROM audit.PortfolioVersion WHERE VersionID=1)
 THROW 51000,'Unexpected schema version',1;
IF (SELECT COUNT(*) FROM sys.tables WHERE schema_id=SCHEMA_ID('ops')
 AND name IN ('Agent','Queue','Block','Assignment','Requirement','Shift','Attendance','Ticket'))<>8
 THROW 51001,'Missing operations tables',1;
IF (SELECT COUNT(*) FROM sys.foreign_keys WHERE schema_id=SCHEMA_ID('ops') AND is_disabled=0 AND is_not_trusted=0)<>8
 THROW 51002,'Unexpected foreign key configuration',1;
SELECT CONCAT(DB_NAME(), ' verified. Eight operations tables and eight trusted foreign keys.');
