       IDENTIFICATION DIVISION.
       PROGRAM-ID. CLAIMS-PROCESS.
       AUTHOR. TEST-GENERATOR.
       DATE-WRITTEN. 2024-01-15.
      *===============================================
      * CLAIMS-PROCESS: Healthcare Claims Processing
      * This program processes incoming healthcare
      * insurance claims, validates them against
      * policy rules, calculates co-pays and
      * deductibles, and writes approved/denied
      * claims to the output files.
      *===============================================
       ENVIRONMENT DIVISION.
       CONFIGURATION SECTION.
       SOURCE-COMPUTER. IBM-390.
       OBJECT-COMPUTER. IBM-390.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT CLAIM-INPUT-FILE
               ASSIGN TO CLMSINP
               FILE STATUS IS WS-CLAIM-FS.
           SELECT POLICY-MASTER-FILE
               ASSIGN TO POLMSTR
               FILE STATUS IS WS-POLICY-FS.
           SELECT APPROVED-OUTPUT-FILE
               ASSIGN TO APPRVOUT
               FILE STATUS IS WS-APPRV-FS.
           SELECT DENIED-OUTPUT-FILE
               ASSIGN TO DENYOUT
               FILE STATUS IS WS-DENY-FS.
           SELECT AUDIT-TRAIL-FILE
               ASSIGN TO AUDTRL
               FILE STATUS IS WS-AUDIT-FS.
           SELECT ERROR-REPORT-FILE
               ASSIGN TO ERRRPT
               FILE STATUS IS WS-ERROR-FS.
       DATA DIVISION.
       FILE SECTION.
       FD  CLAIM-INPUT-FILE.
       01  CLAIM-INPUT-REC            PIC X(500).
       FD  POLICY-MASTER-FILE.
       01  POLICY-MASTER-REC            PIC X(500).
       FD  APPROVED-OUTPUT-FILE.
       01  APPROVED-OUTPUT-REC            PIC X(500).
       FD  DENIED-OUTPUT-FILE.
       01  DENIED-OUTPUT-REC            PIC X(500).
       FD  AUDIT-TRAIL-FILE.
       01  AUDIT-TRAIL-REC            PIC X(500).
       FD  ERROR-REPORT-FILE.
       01  ERROR-REPORT-REC            PIC X(500).
       WORKING-STORAGE SECTION.
      *-----------------------------------------------
      * FILE STATUS CODES
      *-----------------------------------------------
       01  WS-CLAIM-FS           PIC XX VALUE SPACES.
       01  WS-POLICY-FS           PIC XX VALUE SPACES.
       01  WS-APPRV-FS           PIC XX VALUE SPACES.
       01  WS-DENY-FS           PIC XX VALUE SPACES.
       01  WS-AUDIT-FS           PIC XX VALUE SPACES.
       01  WS-ERROR-FS           PIC XX VALUE SPACES.
      *-----------------------------------------------
      * PROGRAM CONTROL FLAGS
      *-----------------------------------------------
       01  WS-VALID-CLAIM-FLAG   PIC X(1) VALUE 'N'.
           88 VALID-CLAIM-YES          VALUE 'Y'.
           88 VALID-CLAIM-NO           VALUE 'N'.
       01  WS-POLICY-FOUND-FLAG   PIC X(1) VALUE 'N'.
           88 POLICY-FOUND-YES          VALUE 'Y'.
           88 POLICY-FOUND-NO           VALUE 'N'.
       01  WS-COVERAGE-ACTIVE-FLAG   PIC X(1) VALUE 'N'.
           88 COVERAGE-ACTIVE-YES          VALUE 'Y'.
           88 COVERAGE-ACTIVE-NO           VALUE 'N'.
       01  WS-DEDUCTIBLE-MET-FLAG   PIC X(1) VALUE 'N'.
           88 DEDUCTIBLE-MET-YES          VALUE 'Y'.
           88 DEDUCTIBLE-MET-NO           VALUE 'N'.
       01  WS-PRE-AUTH-REQD-FLAG   PIC X(1) VALUE 'N'.
           88 PRE-AUTH-REQD-YES          VALUE 'Y'.
           88 PRE-AUTH-REQD-NO           VALUE 'N'.
       01  WS-DUPLICATE-CLM-FLAG   PIC X(1) VALUE 'N'.
           88 DUPLICATE-CLM-YES          VALUE 'Y'.
           88 DUPLICATE-CLM-NO           VALUE 'N'.
       01  WS-PROVIDER-VALID-FLAG   PIC X(1) VALUE 'N'.
           88 PROVIDER-VALID-YES          VALUE 'Y'.
           88 PROVIDER-VALID-NO           VALUE 'N'.
       01  WS-TIMELY-FILING-FLAG   PIC X(1) VALUE 'N'.
           88 TIMELY-FILING-YES          VALUE 'Y'.
           88 TIMELY-FILING-NO           VALUE 'N'.
       01  WS-COORDINATION-FLAG   PIC X(1) VALUE 'N'.
           88 COORDINATION-YES          VALUE 'Y'.
           88 COORDINATION-NO           VALUE 'N'.
       01  WS-SUBROGATION-FLAG   PIC X(1) VALUE 'N'.
           88 SUBROGATION-YES          VALUE 'Y'.
           88 SUBROGATION-NO           VALUE 'N'.
       01  WS-APPEAL-FLAG-FLAG   PIC X(1) VALUE 'N'.
           88 APPEAL-FLAG-YES          VALUE 'Y'.
           88 APPEAL-FLAG-NO           VALUE 'N'.
       01  WS-REVIEW-FLAG-FLAG   PIC X(1) VALUE 'N'.
           88 REVIEW-FLAG-YES          VALUE 'Y'.
           88 REVIEW-FLAG-NO           VALUE 'N'.
       01  WS-OVERRIDE-FLAG-FLAG   PIC X(1) VALUE 'N'.
           88 OVERRIDE-FLAG-YES          VALUE 'Y'.
           88 OVERRIDE-FLAG-NO           VALUE 'N'.
       01  WS-BATCH-MODE-FLAG   PIC X(1) VALUE 'N'.
           88 BATCH-MODE-YES          VALUE 'Y'.
           88 BATCH-MODE-NO           VALUE 'N'.
       01  WS-REPROCESS-FLAG-FLAG   PIC X(1) VALUE 'N'.
           88 REPROCESS-FLAG-YES          VALUE 'Y'.
           88 REPROCESS-FLAG-NO           VALUE 'N'.
       01  WS-MANUAL-ADJ-FLAG   PIC X(1) VALUE 'N'.
           88 MANUAL-ADJ-YES          VALUE 'Y'.
           88 MANUAL-ADJ-NO           VALUE 'N'.
      *-----------------------------------------------
      * CLAIM RECORD STRUCTURE
      *-----------------------------------------------
       01  WS-CLAIM-RECORD.
           05  WS-CLAIM-NUMBER             PIC X(15).
           05  WS-CLAIM-TYPE               PIC X(3).
           05  WS-MEMBER-ID                PIC X(12).
           05  WS-PROVIDER-ID              PIC X(10).
           05  WS-SERVICE-DATE             PIC 9(8).
           05  WS-FILING-DATE              PIC 9(8).
           05  WS-DIAGNOSIS-CODE-1         PIC X(7).
           05  WS-DIAGNOSIS-CODE-2         PIC X(7).
           05  WS-DIAGNOSIS-CODE-3         PIC X(7).
           05  WS-DIAGNOSIS-CODE-4         PIC X(7).
           05  WS-PROCEDURE-CODE           PIC X(5).
           05  WS-PROCEDURE-MOD-1          PIC X(2).
           05  WS-PROCEDURE-MOD-2          PIC X(2).
           05  WS-PLACE-OF-SERVICE         PIC X(2).
           05  WS-BILLED-AMOUNT            PIC 9(7)V99.
           05  WS-UNITS-OF-SERVICE         PIC 9(3).
           05  WS-PROVIDER-NPI             PIC X(10).
           05  WS-RENDERING-PROV           PIC X(10).
           05  WS-REFERRING-PROV           PIC X(10).
           05  WS-AUTHORIZATION-NO         PIC X(15).
           05  WS-PATIENT-ACCOUNT          PIC X(20).
           05  WS-ADMISSION-DATE           PIC 9(8).
           05  WS-DISCHARGE-DATE           PIC 9(8).
           05  WS-CLAIM-STATUS             PIC X(2).
           05  WS-REJECT-REASON-1          PIC X(5).
           05  WS-REJECT-REASON-2          PIC X(5).
           05  WS-REJECT-REASON-3          PIC X(5).
      *-----------------------------------------------
      * POLICY RECORD STRUCTURE
      *-----------------------------------------------
       01  WS-POLICY-RECORD.
           05  WS-POL-MEMBER-ID            PIC X(12).
           05  WS-POL-GROUP-NUMBER         PIC X(10).
           05  WS-POL-PLAN-TYPE            PIC X(3).
           05  WS-POL-EFFECTIVE-DATE       PIC 9(8).
           05  WS-POL-TERM-DATE            PIC 9(8).
           05  WS-POL-COPAY-AMT            PIC 9(5)V99.
           05  WS-POL-DEDUCTIBLE-AMT       PIC 9(7)V99.
           05  WS-POL-DEDUCT-MET           PIC 9(7)V99.
           05  WS-POL-OUT-OF-POCKET        PIC 9(7)V99.
           05  WS-POL-OOP-MAX              PIC 9(7)V99.
           05  WS-POL-COINSURANCE-PCT      PIC 9(3).
           05  WS-POL-COVERAGE-CODE        PIC X(5).
           05  WS-POL-NETWORK-IND          PIC X(1).
           05  WS-POL-PRE-AUTH-IND         PIC X(1).
           05  WS-POL-COB-IND              PIC X(1).
           05  WS-POL-STATUS               PIC X(1).
      *-----------------------------------------------
      * ACCUMULATORS AND COUNTERS
      *-----------------------------------------------
       01  WS-TOTAL-CLAIMS-READ            PIC 9(9)V99 VALUE ZEROS.
       01  WS-TOTAL-CLAIMS-APPROVED        PIC 9(9)V99 VALUE ZEROS.
       01  WS-TOTAL-CLAIMS-DENIED          PIC 9(9)V99 VALUE ZEROS.
       01  WS-TOTAL-CLAIMS-PENDED          PIC 9(9)V99 VALUE ZEROS.
       01  WS-TOTAL-CLAIMS-ERROR           PIC 9(9)V99 VALUE ZEROS.
       01  WS-TOTAL-BILLED-AMT             PIC 9(9)V99 VALUE ZEROS.
       01  WS-TOTAL-ALLOWED-AMT            PIC 9(9)V99 VALUE ZEROS.
       01  WS-TOTAL-PAID-AMT               PIC 9(9)V99 VALUE ZEROS.
       01  WS-TOTAL-COPAY-AMT              PIC 9(9)V99 VALUE ZEROS.
       01  WS-TOTAL-DEDUCTIBLE-AMT         PIC 9(9)V99 VALUE ZEROS.
       01  WS-TOTAL-COINSURANCE-AMT        PIC 9(9)V99 VALUE ZEROS.
       01  WS-TOTAL-DENIED-AMT             PIC 9(9)V99 VALUE ZEROS.
       01  WS-BATCH-CLAIM-COUNT            PIC 9(9)V99 VALUE ZEROS.
       01  WS-BATCH-ERROR-COUNT            PIC 9(9)V99 VALUE ZEROS.
       01  WS-BATCH-SEQUENCE-NUM           PIC 9(9)V99 VALUE ZEROS.
      *-----------------------------------------------
      * DIAGNOSIS CODE TABLE (up to 25 codes)
      *-----------------------------------------------
       01  WS-DIAGNOSIS-TABLE.
           05  WS-DIAG-ENTRY OCCURS 25 TIMES
                             INDEXED BY WS-DIAG-IDX.
               10  WS-DIAG-CODE     PIC X(7).
               10  WS-DIAG-DESC     PIC X(60).
               10  WS-DIAG-VALID    PIC X(1).
      *-----------------------------------------------
      * PROCEDURE FEE SCHEDULE TABLE
      *-----------------------------------------------
       01  WS-FEE-SCHEDULE-TABLE.
           05  WS-FEE-ENTRY OCCURS 100 TIMES
                            INDEXED BY WS-FEE-IDX.
               10  WS-FEE-PROC-CODE PIC X(5).
               10  WS-FEE-ALLOWED   PIC 9(7)V99.
               10  WS-FEE-EFF-DATE  PIC 9(8).
      *-----------------------------------------------
      * EDIT RULES TABLE (200 rules)
      *-----------------------------------------------
       01  WS-EDIT-RULES-TABLE.
           05  WS-EDIT-RULE OCCURS 200 TIMES
                            INDEXED BY WS-EDIT-IDX.
               10  WS-EDIT-RULE-ID  PIC X(5).
               10  WS-EDIT-RULE-TYP PIC X(2).
               10  WS-EDIT-FIELD-1  PIC X(30).
               10  WS-EDIT-FIELD-2  PIC X(30).
               10  WS-EDIT-OPERATOR PIC X(2).
               10  WS-EDIT-VALUE    PIC X(30).
               10  WS-EDIT-ACTION   PIC X(1).
               10  WS-EDIT-MSG      PIC X(80).
      *-----------------------------------------------
      * ERROR MESSAGE TABLE
      *-----------------------------------------------
       01  WS-ERROR-MSG-TABLE.
           05  WS-ERR-MSG-001      PIC X(80)
               VALUE 'ERR-001: Claim edit rule 001 failed'.
           05  WS-ERR-MSG-002      PIC X(80)
               VALUE 'ERR-002: Claim edit rule 002 failed'.
           05  WS-ERR-MSG-003      PIC X(80)
               VALUE 'ERR-003: Claim edit rule 003 failed'.
           05  WS-ERR-MSG-004      PIC X(80)
               VALUE 'ERR-004: Claim edit rule 004 failed'.
           05  WS-ERR-MSG-005      PIC X(80)
               VALUE 'ERR-005: Claim edit rule 005 failed'.
           05  WS-ERR-MSG-006      PIC X(80)
               VALUE 'ERR-006: Claim edit rule 006 failed'.
           05  WS-ERR-MSG-007      PIC X(80)
               VALUE 'ERR-007: Claim edit rule 007 failed'.
           05  WS-ERR-MSG-008      PIC X(80)
               VALUE 'ERR-008: Claim edit rule 008 failed'.
           05  WS-ERR-MSG-009      PIC X(80)
               VALUE 'ERR-009: Claim edit rule 009 failed'.
           05  WS-ERR-MSG-010      PIC X(80)
               VALUE 'ERR-010: Claim edit rule 010 failed'.
           05  WS-ERR-MSG-011      PIC X(80)
               VALUE 'ERR-011: Claim edit rule 011 failed'.
           05  WS-ERR-MSG-012      PIC X(80)
               VALUE 'ERR-012: Claim edit rule 012 failed'.
           05  WS-ERR-MSG-013      PIC X(80)
               VALUE 'ERR-013: Claim edit rule 013 failed'.
           05  WS-ERR-MSG-014      PIC X(80)
               VALUE 'ERR-014: Claim edit rule 014 failed'.
           05  WS-ERR-MSG-015      PIC X(80)
               VALUE 'ERR-015: Claim edit rule 015 failed'.
           05  WS-ERR-MSG-016      PIC X(80)
               VALUE 'ERR-016: Claim edit rule 016 failed'.
           05  WS-ERR-MSG-017      PIC X(80)
               VALUE 'ERR-017: Claim edit rule 017 failed'.
           05  WS-ERR-MSG-018      PIC X(80)
               VALUE 'ERR-018: Claim edit rule 018 failed'.
           05  WS-ERR-MSG-019      PIC X(80)
               VALUE 'ERR-019: Claim edit rule 019 failed'.
           05  WS-ERR-MSG-020      PIC X(80)
               VALUE 'ERR-020: Claim edit rule 020 failed'.
           05  WS-ERR-MSG-021      PIC X(80)
               VALUE 'ERR-021: Claim edit rule 021 failed'.
           05  WS-ERR-MSG-022      PIC X(80)
               VALUE 'ERR-022: Claim edit rule 022 failed'.
           05  WS-ERR-MSG-023      PIC X(80)
               VALUE 'ERR-023: Claim edit rule 023 failed'.
           05  WS-ERR-MSG-024      PIC X(80)
               VALUE 'ERR-024: Claim edit rule 024 failed'.
           05  WS-ERR-MSG-025      PIC X(80)
               VALUE 'ERR-025: Claim edit rule 025 failed'.
           05  WS-ERR-MSG-026      PIC X(80)
               VALUE 'ERR-026: Claim edit rule 026 failed'.
           05  WS-ERR-MSG-027      PIC X(80)
               VALUE 'ERR-027: Claim edit rule 027 failed'.
           05  WS-ERR-MSG-028      PIC X(80)
               VALUE 'ERR-028: Claim edit rule 028 failed'.
           05  WS-ERR-MSG-029      PIC X(80)
               VALUE 'ERR-029: Claim edit rule 029 failed'.
           05  WS-ERR-MSG-030      PIC X(80)
               VALUE 'ERR-030: Claim edit rule 030 failed'.
           05  WS-ERR-MSG-031      PIC X(80)
               VALUE 'ERR-031: Claim edit rule 031 failed'.
           05  WS-ERR-MSG-032      PIC X(80)
               VALUE 'ERR-032: Claim edit rule 032 failed'.
           05  WS-ERR-MSG-033      PIC X(80)
               VALUE 'ERR-033: Claim edit rule 033 failed'.
           05  WS-ERR-MSG-034      PIC X(80)
               VALUE 'ERR-034: Claim edit rule 034 failed'.
           05  WS-ERR-MSG-035      PIC X(80)
               VALUE 'ERR-035: Claim edit rule 035 failed'.
           05  WS-ERR-MSG-036      PIC X(80)
               VALUE 'ERR-036: Claim edit rule 036 failed'.
           05  WS-ERR-MSG-037      PIC X(80)
               VALUE 'ERR-037: Claim edit rule 037 failed'.
           05  WS-ERR-MSG-038      PIC X(80)
               VALUE 'ERR-038: Claim edit rule 038 failed'.
           05  WS-ERR-MSG-039      PIC X(80)
               VALUE 'ERR-039: Claim edit rule 039 failed'.
           05  WS-ERR-MSG-040      PIC X(80)
               VALUE 'ERR-040: Claim edit rule 040 failed'.
           05  WS-ERR-MSG-041      PIC X(80)
               VALUE 'ERR-041: Claim edit rule 041 failed'.
           05  WS-ERR-MSG-042      PIC X(80)
               VALUE 'ERR-042: Claim edit rule 042 failed'.
           05  WS-ERR-MSG-043      PIC X(80)
               VALUE 'ERR-043: Claim edit rule 043 failed'.
           05  WS-ERR-MSG-044      PIC X(80)
               VALUE 'ERR-044: Claim edit rule 044 failed'.
           05  WS-ERR-MSG-045      PIC X(80)
               VALUE 'ERR-045: Claim edit rule 045 failed'.
           05  WS-ERR-MSG-046      PIC X(80)
               VALUE 'ERR-046: Claim edit rule 046 failed'.
           05  WS-ERR-MSG-047      PIC X(80)
               VALUE 'ERR-047: Claim edit rule 047 failed'.
           05  WS-ERR-MSG-048      PIC X(80)
               VALUE 'ERR-048: Claim edit rule 048 failed'.
           05  WS-ERR-MSG-049      PIC X(80)
               VALUE 'ERR-049: Claim edit rule 049 failed'.
           05  WS-ERR-MSG-050      PIC X(80)
               VALUE 'ERR-050: Claim edit rule 050 failed'.
           05  WS-ERR-MSG-051      PIC X(80)
               VALUE 'ERR-051: Claim edit rule 051 failed'.
           05  WS-ERR-MSG-052      PIC X(80)
               VALUE 'ERR-052: Claim edit rule 052 failed'.
           05  WS-ERR-MSG-053      PIC X(80)
               VALUE 'ERR-053: Claim edit rule 053 failed'.
           05  WS-ERR-MSG-054      PIC X(80)
               VALUE 'ERR-054: Claim edit rule 054 failed'.
           05  WS-ERR-MSG-055      PIC X(80)
               VALUE 'ERR-055: Claim edit rule 055 failed'.
           05  WS-ERR-MSG-056      PIC X(80)
               VALUE 'ERR-056: Claim edit rule 056 failed'.
           05  WS-ERR-MSG-057      PIC X(80)
               VALUE 'ERR-057: Claim edit rule 057 failed'.
           05  WS-ERR-MSG-058      PIC X(80)
               VALUE 'ERR-058: Claim edit rule 058 failed'.
           05  WS-ERR-MSG-059      PIC X(80)
               VALUE 'ERR-059: Claim edit rule 059 failed'.
           05  WS-ERR-MSG-060      PIC X(80)
               VALUE 'ERR-060: Claim edit rule 060 failed'.
           05  WS-ERR-MSG-061      PIC X(80)
               VALUE 'ERR-061: Claim edit rule 061 failed'.
           05  WS-ERR-MSG-062      PIC X(80)
               VALUE 'ERR-062: Claim edit rule 062 failed'.
           05  WS-ERR-MSG-063      PIC X(80)
               VALUE 'ERR-063: Claim edit rule 063 failed'.
           05  WS-ERR-MSG-064      PIC X(80)
               VALUE 'ERR-064: Claim edit rule 064 failed'.
           05  WS-ERR-MSG-065      PIC X(80)
               VALUE 'ERR-065: Claim edit rule 065 failed'.
           05  WS-ERR-MSG-066      PIC X(80)
               VALUE 'ERR-066: Claim edit rule 066 failed'.
           05  WS-ERR-MSG-067      PIC X(80)
               VALUE 'ERR-067: Claim edit rule 067 failed'.
           05  WS-ERR-MSG-068      PIC X(80)
               VALUE 'ERR-068: Claim edit rule 068 failed'.
           05  WS-ERR-MSG-069      PIC X(80)
               VALUE 'ERR-069: Claim edit rule 069 failed'.
           05  WS-ERR-MSG-070      PIC X(80)
               VALUE 'ERR-070: Claim edit rule 070 failed'.
           05  WS-ERR-MSG-071      PIC X(80)
               VALUE 'ERR-071: Claim edit rule 071 failed'.
           05  WS-ERR-MSG-072      PIC X(80)
               VALUE 'ERR-072: Claim edit rule 072 failed'.
           05  WS-ERR-MSG-073      PIC X(80)
               VALUE 'ERR-073: Claim edit rule 073 failed'.
           05  WS-ERR-MSG-074      PIC X(80)
               VALUE 'ERR-074: Claim edit rule 074 failed'.
           05  WS-ERR-MSG-075      PIC X(80)
               VALUE 'ERR-075: Claim edit rule 075 failed'.
           05  WS-ERR-MSG-076      PIC X(80)
               VALUE 'ERR-076: Claim edit rule 076 failed'.
           05  WS-ERR-MSG-077      PIC X(80)
               VALUE 'ERR-077: Claim edit rule 077 failed'.
           05  WS-ERR-MSG-078      PIC X(80)
               VALUE 'ERR-078: Claim edit rule 078 failed'.
           05  WS-ERR-MSG-079      PIC X(80)
               VALUE 'ERR-079: Claim edit rule 079 failed'.
           05  WS-ERR-MSG-080      PIC X(80)
               VALUE 'ERR-080: Claim edit rule 080 failed'.
           05  WS-ERR-MSG-081      PIC X(80)
               VALUE 'ERR-081: Claim edit rule 081 failed'.
           05  WS-ERR-MSG-082      PIC X(80)
               VALUE 'ERR-082: Claim edit rule 082 failed'.
           05  WS-ERR-MSG-083      PIC X(80)
               VALUE 'ERR-083: Claim edit rule 083 failed'.
           05  WS-ERR-MSG-084      PIC X(80)
               VALUE 'ERR-084: Claim edit rule 084 failed'.
           05  WS-ERR-MSG-085      PIC X(80)
               VALUE 'ERR-085: Claim edit rule 085 failed'.
           05  WS-ERR-MSG-086      PIC X(80)
               VALUE 'ERR-086: Claim edit rule 086 failed'.
           05  WS-ERR-MSG-087      PIC X(80)
               VALUE 'ERR-087: Claim edit rule 087 failed'.
           05  WS-ERR-MSG-088      PIC X(80)
               VALUE 'ERR-088: Claim edit rule 088 failed'.
           05  WS-ERR-MSG-089      PIC X(80)
               VALUE 'ERR-089: Claim edit rule 089 failed'.
           05  WS-ERR-MSG-090      PIC X(80)
               VALUE 'ERR-090: Claim edit rule 090 failed'.
           05  WS-ERR-MSG-091      PIC X(80)
               VALUE 'ERR-091: Claim edit rule 091 failed'.
           05  WS-ERR-MSG-092      PIC X(80)
               VALUE 'ERR-092: Claim edit rule 092 failed'.
           05  WS-ERR-MSG-093      PIC X(80)
               VALUE 'ERR-093: Claim edit rule 093 failed'.
           05  WS-ERR-MSG-094      PIC X(80)
               VALUE 'ERR-094: Claim edit rule 094 failed'.
           05  WS-ERR-MSG-095      PIC X(80)
               VALUE 'ERR-095: Claim edit rule 095 failed'.
           05  WS-ERR-MSG-096      PIC X(80)
               VALUE 'ERR-096: Claim edit rule 096 failed'.
           05  WS-ERR-MSG-097      PIC X(80)
               VALUE 'ERR-097: Claim edit rule 097 failed'.
           05  WS-ERR-MSG-098      PIC X(80)
               VALUE 'ERR-098: Claim edit rule 098 failed'.
           05  WS-ERR-MSG-099      PIC X(80)
               VALUE 'ERR-099: Claim edit rule 099 failed'.
           05  WS-ERR-MSG-100      PIC X(80)
               VALUE 'ERR-100: Claim edit rule 100 failed'.
      *-----------------------------------------------
      * WORK AREAS AND TEMPORARY FIELDS
      *-----------------------------------------------
       01  WS-WORK-AREA-000       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-001       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-002       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-003       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-004       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-005       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-006       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-007       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-008       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-009       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-010       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-011       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-012       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-013       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-014       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-015       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-016       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-017       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-018       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-019       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-020       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-021       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-022       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-023       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-024       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-025       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-026       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-027       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-028       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-029       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-030       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-031       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-032       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-033       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-034       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-035       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-036       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-037       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-038       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-039       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-040       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-041       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-042       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-043       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-044       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-045       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-046       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-047       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-048       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-049       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-050       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-051       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-052       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-053       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-054       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-055       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-056       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-057       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-058       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-059       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-060       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-061       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-062       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-063       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-064       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-065       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-066       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-067       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-068       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-069       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-070       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-071       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-072       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-073       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-074       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-075       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-076       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-077       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-078       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-079       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-080       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-081       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-082       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-083       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-084       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-085       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-086       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-087       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-088       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-089       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-090       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-091       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-092       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-093       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-094       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-095       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-096       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-097       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-098       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-099       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-100       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-101       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-102       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-103       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-104       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-105       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-106       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-107       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-108       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-109       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-110       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-111       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-112       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-113       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-114       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-115       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-116       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-117       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-118       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-119       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-120       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-121       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-122       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-123       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-124       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-125       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-126       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-127       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-128       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-129       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-130       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-131       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-132       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-133       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-134       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-135       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-136       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-137       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-138       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-139       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-140       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-141       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-142       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-143       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-144       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-145       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-146       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-147       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-148       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-149       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-150       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-151       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-152       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-153       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-154       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-155       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-156       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-157       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-158       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-159       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-160       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-161       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-162       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-163       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-164       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-165       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-166       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-167       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-168       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-169       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-170       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-171       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-172       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-173       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-174       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-175       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-176       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-177       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-178       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-179       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-180       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-181       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-182       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-183       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-184       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-185       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-186       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-187       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-188       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-189       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-190       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-191       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-192       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-193       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-194       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-195       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-196       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-197       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-198       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-199       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-200       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-201       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-202       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-203       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-204       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-205       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-206       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-207       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-208       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-209       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-210       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-211       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-212       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-213       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-214       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-215       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-216       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-217       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-218       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-219       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-220       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-221       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-222       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-223       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-224       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-225       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-226       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-227       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-228       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-229       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-230       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-231       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-232       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-233       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-234       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-235       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-236       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-237       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-238       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-239       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-240       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-241       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-242       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-243       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-244       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-245       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-246       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-247       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-248       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-249       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-250       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-251       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-252       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-253       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-254       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-255       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-256       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-257       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-258       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-259       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-260       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-261       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-262       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-263       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-264       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-265       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-266       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-267       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-268       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-269       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-270       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-271       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-272       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-273       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-274       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-275       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-276       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-277       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-278       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-279       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-280       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-281       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-282       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-283       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-284       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-285       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-286       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-287       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-288       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-289       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-290       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-291       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-292       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-293       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-294       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-295       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-296       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-297       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-298       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-299       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-300       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-301       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-302       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-303       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-304       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-305       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-306       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-307       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-308       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-309       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-310       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-311       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-312       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-313       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-314       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-315       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-316       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-317       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-318       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-319       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-320       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-321       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-322       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-323       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-324       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-325       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-326       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-327       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-328       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-329       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-330       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-331       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-332       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-333       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-334       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-335       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-336       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-337       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-338       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-339       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-340       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-341       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-342       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-343       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-344       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-345       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-346       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-347       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-348       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-349       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-350       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-351       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-352       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-353       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-354       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-355       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-356       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-357       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-358       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-359       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-360       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-361       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-362       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-363       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-364       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-365       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-366       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-367       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-368       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-369       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-370       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-371       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-372       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-373       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-374       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-375       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-376       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-377       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-378       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-379       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-380       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-381       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-382       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-383       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-384       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-385       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-386       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-387       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-388       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-389       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-390       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-391       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-392       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-393       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-394       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-395       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-396       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-397       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-398       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-399       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-400       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-401       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-402       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-403       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-404       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-405       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-406       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-407       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-408       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-409       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-410       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-411       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-412       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-413       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-414       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-415       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-416       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-417       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-418       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-419       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-420       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-421       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-422       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-423       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-424       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-425       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-426       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-427       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-428       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-429       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-430       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-431       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-432       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-433       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-434       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-435       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-436       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-437       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-438       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-439       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-440       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-441       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-442       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-443       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-444       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-445       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-446       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-447       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-448       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-449       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-450       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-451       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-452       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-453       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-454       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-455       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-456       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-457       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-458       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-459       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-460       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-461       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-462       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-463       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-464       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-465       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-466       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-467       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-468       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-469       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-470       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-471       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-472       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-473       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-474       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-475       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-476       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-477       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-478       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-479       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-480       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-481       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-482       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-483       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-484       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-485       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-486       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-487       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-488       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-489       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-490       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-491       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-492       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-493       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-494       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-495       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-496       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-497       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-498       PIC X(80) VALUE SPACES.
       01  WS-WORK-AREA-499       PIC X(80) VALUE SPACES.
      *-----------------------------------------------
      * SQL COMMUNICATION AREA
      *-----------------------------------------------
           EXEC SQL INCLUDE SQLCA END-EXEC.
       01  WS-SQLCODE-SAVE         PIC S9(9) COMP VALUE 0.
       01  WS-DB2-ERROR-MSG        PIC X(200) VALUE SPACES.
       PROCEDURE DIVISION.
       0000-MAIN-PROCESS.
           PERFORM 1000-INITIALIZATION
           PERFORM 2000-PROCESS-CLAIMS
               UNTIL WS-CLAIM-FS NOT = '00'
           PERFORM 9000-TERMINATION
           STOP RUN.
       1000-INITIALIZATION.
           MOVE FUNCTION CURRENT-DATE TO WS-WORK-AREA-001
           OPEN INPUT  CLAIM-INPUT-FILE
                       POLICY-MASTER-FILE
           OPEN OUTPUT APPROVED-OUTPUT-FILE
                       DENIED-OUTPUT-FILE
                       AUDIT-TRAIL-FILE
                       ERROR-REPORT-FILE
           IF WS-CLAIM-FS NOT = '00'
               DISPLAY 'ERROR OPENING CLAIM FILE: ' WS-CLAIM-FS
       8600-SUPPLEMENTAL-00.
      * Supplemental processing rule 0
           MOVE WS-WORK-AREA-000 TO WS-WORK-AREA-001
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-001 TO WS-WORK-AREA-002
           MOVE WS-WORK-AREA-002 TO WS-WORK-AREA-003
           MOVE WS-WORK-AREA-003 TO WS-WORK-AREA-004
           MOVE WS-WORK-AREA-004 TO WS-WORK-AREA-005
           MOVE WS-WORK-AREA-005 TO WS-WORK-AREA-006
           MOVE WS-WORK-AREA-006 TO WS-WORK-AREA-007
           MOVE WS-WORK-AREA-007 TO WS-WORK-AREA-008
           MOVE WS-WORK-AREA-008 TO WS-WORK-AREA-009
           MOVE WS-WORK-AREA-009 TO WS-WORK-AREA-010
           MOVE WS-WORK-AREA-010 TO WS-WORK-AREA-011
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-011 TO WS-WORK-AREA-012
           MOVE WS-WORK-AREA-012 TO WS-WORK-AREA-013
           MOVE WS-WORK-AREA-013 TO WS-WORK-AREA-014
           MOVE WS-WORK-AREA-014 TO WS-WORK-AREA-015
           MOVE WS-WORK-AREA-015 TO WS-WORK-AREA-016
           MOVE WS-WORK-AREA-016 TO WS-WORK-AREA-017
           MOVE WS-WORK-AREA-017 TO WS-WORK-AREA-018
           MOVE WS-WORK-AREA-018 TO WS-WORK-AREA-019
           MOVE WS-WORK-AREA-019 TO WS-WORK-AREA-020
           MOVE WS-WORK-AREA-020 TO WS-WORK-AREA-021
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-021 TO WS-WORK-AREA-022
           MOVE WS-WORK-AREA-022 TO WS-WORK-AREA-023
           MOVE WS-WORK-AREA-023 TO WS-WORK-AREA-024
           MOVE WS-WORK-AREA-024 TO WS-WORK-AREA-025
           MOVE WS-WORK-AREA-025 TO WS-WORK-AREA-026
           MOVE WS-WORK-AREA-026 TO WS-WORK-AREA-027
           MOVE WS-WORK-AREA-027 TO WS-WORK-AREA-028
           MOVE WS-WORK-AREA-028 TO WS-WORK-AREA-029
           MOVE WS-WORK-AREA-029 TO WS-WORK-AREA-030
           MOVE WS-WORK-AREA-030 TO WS-WORK-AREA-031
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-031 TO WS-WORK-AREA-032
           MOVE WS-WORK-AREA-032 TO WS-WORK-AREA-033
           MOVE WS-WORK-AREA-033 TO WS-WORK-AREA-034
           MOVE WS-WORK-AREA-034 TO WS-WORK-AREA-035
           MOVE WS-WORK-AREA-035 TO WS-WORK-AREA-036
           MOVE WS-WORK-AREA-036 TO WS-WORK-AREA-037
           MOVE WS-WORK-AREA-037 TO WS-WORK-AREA-038
           MOVE WS-WORK-AREA-038 TO WS-WORK-AREA-039
           MOVE WS-WORK-AREA-039 TO WS-WORK-AREA-040
           MOVE WS-WORK-AREA-040 TO WS-WORK-AREA-041
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-041 TO WS-WORK-AREA-042
           MOVE WS-WORK-AREA-042 TO WS-WORK-AREA-043
           MOVE WS-WORK-AREA-043 TO WS-WORK-AREA-044
           MOVE WS-WORK-AREA-044 TO WS-WORK-AREA-045
           MOVE WS-WORK-AREA-045 TO WS-WORK-AREA-046
           MOVE WS-WORK-AREA-046 TO WS-WORK-AREA-047
           MOVE WS-WORK-AREA-047 TO WS-WORK-AREA-048
           MOVE WS-WORK-AREA-048 TO WS-WORK-AREA-049
           MOVE WS-WORK-AREA-049 TO WS-WORK-AREA-050
           MOVE WS-WORK-AREA-050 TO WS-WORK-AREA-051
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-051 TO WS-WORK-AREA-052
           MOVE WS-WORK-AREA-052 TO WS-WORK-AREA-053
           MOVE WS-WORK-AREA-053 TO WS-WORK-AREA-054
           MOVE WS-WORK-AREA-054 TO WS-WORK-AREA-055
           MOVE WS-WORK-AREA-055 TO WS-WORK-AREA-056
           MOVE WS-WORK-AREA-056 TO WS-WORK-AREA-057
           MOVE WS-WORK-AREA-057 TO WS-WORK-AREA-058
           MOVE WS-WORK-AREA-058 TO WS-WORK-AREA-059
           MOVE WS-WORK-AREA-059 TO WS-WORK-AREA-060
           .
       8601-SUPPLEMENTAL-01.
      * Supplemental processing rule 1
           MOVE WS-WORK-AREA-060 TO WS-WORK-AREA-061
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-061 TO WS-WORK-AREA-062
           MOVE WS-WORK-AREA-062 TO WS-WORK-AREA-063
           MOVE WS-WORK-AREA-063 TO WS-WORK-AREA-064
           MOVE WS-WORK-AREA-064 TO WS-WORK-AREA-065
           MOVE WS-WORK-AREA-065 TO WS-WORK-AREA-066
           MOVE WS-WORK-AREA-066 TO WS-WORK-AREA-067
           MOVE WS-WORK-AREA-067 TO WS-WORK-AREA-068
           MOVE WS-WORK-AREA-068 TO WS-WORK-AREA-069
           MOVE WS-WORK-AREA-069 TO WS-WORK-AREA-070
           MOVE WS-WORK-AREA-070 TO WS-WORK-AREA-071
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-071 TO WS-WORK-AREA-072
           MOVE WS-WORK-AREA-072 TO WS-WORK-AREA-073
           MOVE WS-WORK-AREA-073 TO WS-WORK-AREA-074
           MOVE WS-WORK-AREA-074 TO WS-WORK-AREA-075
           MOVE WS-WORK-AREA-075 TO WS-WORK-AREA-076
           MOVE WS-WORK-AREA-076 TO WS-WORK-AREA-077
           MOVE WS-WORK-AREA-077 TO WS-WORK-AREA-078
           MOVE WS-WORK-AREA-078 TO WS-WORK-AREA-079
           MOVE WS-WORK-AREA-079 TO WS-WORK-AREA-080
           MOVE WS-WORK-AREA-080 TO WS-WORK-AREA-081
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-081 TO WS-WORK-AREA-082
           MOVE WS-WORK-AREA-082 TO WS-WORK-AREA-083
           MOVE WS-WORK-AREA-083 TO WS-WORK-AREA-084
           MOVE WS-WORK-AREA-084 TO WS-WORK-AREA-085
           MOVE WS-WORK-AREA-085 TO WS-WORK-AREA-086
           MOVE WS-WORK-AREA-086 TO WS-WORK-AREA-087
           MOVE WS-WORK-AREA-087 TO WS-WORK-AREA-088
           MOVE WS-WORK-AREA-088 TO WS-WORK-AREA-089
           MOVE WS-WORK-AREA-089 TO WS-WORK-AREA-090
           MOVE WS-WORK-AREA-090 TO WS-WORK-AREA-091
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-091 TO WS-WORK-AREA-092
           MOVE WS-WORK-AREA-092 TO WS-WORK-AREA-093
           MOVE WS-WORK-AREA-093 TO WS-WORK-AREA-094
           MOVE WS-WORK-AREA-094 TO WS-WORK-AREA-095
           MOVE WS-WORK-AREA-095 TO WS-WORK-AREA-096
           MOVE WS-WORK-AREA-096 TO WS-WORK-AREA-097
           MOVE WS-WORK-AREA-097 TO WS-WORK-AREA-098
           MOVE WS-WORK-AREA-098 TO WS-WORK-AREA-099
           MOVE WS-WORK-AREA-099 TO WS-WORK-AREA-100
           MOVE WS-WORK-AREA-100 TO WS-WORK-AREA-101
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-101 TO WS-WORK-AREA-102
           MOVE WS-WORK-AREA-102 TO WS-WORK-AREA-103
           MOVE WS-WORK-AREA-103 TO WS-WORK-AREA-104
           MOVE WS-WORK-AREA-104 TO WS-WORK-AREA-105
           MOVE WS-WORK-AREA-105 TO WS-WORK-AREA-106
           MOVE WS-WORK-AREA-106 TO WS-WORK-AREA-107
           MOVE WS-WORK-AREA-107 TO WS-WORK-AREA-108
           MOVE WS-WORK-AREA-108 TO WS-WORK-AREA-109
           MOVE WS-WORK-AREA-109 TO WS-WORK-AREA-110
           MOVE WS-WORK-AREA-110 TO WS-WORK-AREA-111
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-111 TO WS-WORK-AREA-112
           MOVE WS-WORK-AREA-112 TO WS-WORK-AREA-113
           MOVE WS-WORK-AREA-113 TO WS-WORK-AREA-114
           MOVE WS-WORK-AREA-114 TO WS-WORK-AREA-115
           MOVE WS-WORK-AREA-115 TO WS-WORK-AREA-116
           MOVE WS-WORK-AREA-116 TO WS-WORK-AREA-117
           MOVE WS-WORK-AREA-117 TO WS-WORK-AREA-118
           MOVE WS-WORK-AREA-118 TO WS-WORK-AREA-119
           MOVE WS-WORK-AREA-119 TO WS-WORK-AREA-120
           .
       8602-SUPPLEMENTAL-02.
      * Supplemental processing rule 2
           MOVE WS-WORK-AREA-120 TO WS-WORK-AREA-121
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-121 TO WS-WORK-AREA-122
           MOVE WS-WORK-AREA-122 TO WS-WORK-AREA-123
           MOVE WS-WORK-AREA-123 TO WS-WORK-AREA-124
           MOVE WS-WORK-AREA-124 TO WS-WORK-AREA-125
           MOVE WS-WORK-AREA-125 TO WS-WORK-AREA-126
           MOVE WS-WORK-AREA-126 TO WS-WORK-AREA-127
           MOVE WS-WORK-AREA-127 TO WS-WORK-AREA-128
           MOVE WS-WORK-AREA-128 TO WS-WORK-AREA-129
           MOVE WS-WORK-AREA-129 TO WS-WORK-AREA-130
           MOVE WS-WORK-AREA-130 TO WS-WORK-AREA-131
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-131 TO WS-WORK-AREA-132
           MOVE WS-WORK-AREA-132 TO WS-WORK-AREA-133
           MOVE WS-WORK-AREA-133 TO WS-WORK-AREA-134
           MOVE WS-WORK-AREA-134 TO WS-WORK-AREA-135
           MOVE WS-WORK-AREA-135 TO WS-WORK-AREA-136
           MOVE WS-WORK-AREA-136 TO WS-WORK-AREA-137
           MOVE WS-WORK-AREA-137 TO WS-WORK-AREA-138
           MOVE WS-WORK-AREA-138 TO WS-WORK-AREA-139
           MOVE WS-WORK-AREA-139 TO WS-WORK-AREA-140
           MOVE WS-WORK-AREA-140 TO WS-WORK-AREA-141
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-141 TO WS-WORK-AREA-142
           MOVE WS-WORK-AREA-142 TO WS-WORK-AREA-143
           MOVE WS-WORK-AREA-143 TO WS-WORK-AREA-144
           MOVE WS-WORK-AREA-144 TO WS-WORK-AREA-145
           MOVE WS-WORK-AREA-145 TO WS-WORK-AREA-146
           MOVE WS-WORK-AREA-146 TO WS-WORK-AREA-147
           MOVE WS-WORK-AREA-147 TO WS-WORK-AREA-148
           MOVE WS-WORK-AREA-148 TO WS-WORK-AREA-149
           MOVE WS-WORK-AREA-149 TO WS-WORK-AREA-150
           MOVE WS-WORK-AREA-150 TO WS-WORK-AREA-151
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-151 TO WS-WORK-AREA-152
           MOVE WS-WORK-AREA-152 TO WS-WORK-AREA-153
           MOVE WS-WORK-AREA-153 TO WS-WORK-AREA-154
           MOVE WS-WORK-AREA-154 TO WS-WORK-AREA-155
           MOVE WS-WORK-AREA-155 TO WS-WORK-AREA-156
           MOVE WS-WORK-AREA-156 TO WS-WORK-AREA-157
           MOVE WS-WORK-AREA-157 TO WS-WORK-AREA-158
           MOVE WS-WORK-AREA-158 TO WS-WORK-AREA-159
           MOVE WS-WORK-AREA-159 TO WS-WORK-AREA-160
           MOVE WS-WORK-AREA-160 TO WS-WORK-AREA-161
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-161 TO WS-WORK-AREA-162
           MOVE WS-WORK-AREA-162 TO WS-WORK-AREA-163
           MOVE WS-WORK-AREA-163 TO WS-WORK-AREA-164
           MOVE WS-WORK-AREA-164 TO WS-WORK-AREA-165
           MOVE WS-WORK-AREA-165 TO WS-WORK-AREA-166
           MOVE WS-WORK-AREA-166 TO WS-WORK-AREA-167
           MOVE WS-WORK-AREA-167 TO WS-WORK-AREA-168
           MOVE WS-WORK-AREA-168 TO WS-WORK-AREA-169
           MOVE WS-WORK-AREA-169 TO WS-WORK-AREA-170
           MOVE WS-WORK-AREA-170 TO WS-WORK-AREA-171
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-171 TO WS-WORK-AREA-172
           MOVE WS-WORK-AREA-172 TO WS-WORK-AREA-173
           MOVE WS-WORK-AREA-173 TO WS-WORK-AREA-174
           MOVE WS-WORK-AREA-174 TO WS-WORK-AREA-175
           MOVE WS-WORK-AREA-175 TO WS-WORK-AREA-176
           MOVE WS-WORK-AREA-176 TO WS-WORK-AREA-177
           MOVE WS-WORK-AREA-177 TO WS-WORK-AREA-178
           MOVE WS-WORK-AREA-178 TO WS-WORK-AREA-179
           MOVE WS-WORK-AREA-179 TO WS-WORK-AREA-180
           .
       8603-SUPPLEMENTAL-03.
      * Supplemental processing rule 3
           MOVE WS-WORK-AREA-180 TO WS-WORK-AREA-181
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-181 TO WS-WORK-AREA-182
           MOVE WS-WORK-AREA-182 TO WS-WORK-AREA-183
           MOVE WS-WORK-AREA-183 TO WS-WORK-AREA-184
           MOVE WS-WORK-AREA-184 TO WS-WORK-AREA-185
           MOVE WS-WORK-AREA-185 TO WS-WORK-AREA-186
           MOVE WS-WORK-AREA-186 TO WS-WORK-AREA-187
           MOVE WS-WORK-AREA-187 TO WS-WORK-AREA-188
           MOVE WS-WORK-AREA-188 TO WS-WORK-AREA-189
           MOVE WS-WORK-AREA-189 TO WS-WORK-AREA-190
           MOVE WS-WORK-AREA-190 TO WS-WORK-AREA-191
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-191 TO WS-WORK-AREA-192
           MOVE WS-WORK-AREA-192 TO WS-WORK-AREA-193
           MOVE WS-WORK-AREA-193 TO WS-WORK-AREA-194
           MOVE WS-WORK-AREA-194 TO WS-WORK-AREA-195
           MOVE WS-WORK-AREA-195 TO WS-WORK-AREA-196
           MOVE WS-WORK-AREA-196 TO WS-WORK-AREA-197
           MOVE WS-WORK-AREA-197 TO WS-WORK-AREA-198
           MOVE WS-WORK-AREA-198 TO WS-WORK-AREA-199
           MOVE WS-WORK-AREA-199 TO WS-WORK-AREA-200
           MOVE WS-WORK-AREA-200 TO WS-WORK-AREA-201
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-201 TO WS-WORK-AREA-202
           MOVE WS-WORK-AREA-202 TO WS-WORK-AREA-203
           MOVE WS-WORK-AREA-203 TO WS-WORK-AREA-204
           MOVE WS-WORK-AREA-204 TO WS-WORK-AREA-205
           MOVE WS-WORK-AREA-205 TO WS-WORK-AREA-206
           MOVE WS-WORK-AREA-206 TO WS-WORK-AREA-207
           MOVE WS-WORK-AREA-207 TO WS-WORK-AREA-208
           MOVE WS-WORK-AREA-208 TO WS-WORK-AREA-209
           MOVE WS-WORK-AREA-209 TO WS-WORK-AREA-210
           MOVE WS-WORK-AREA-210 TO WS-WORK-AREA-211
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-211 TO WS-WORK-AREA-212
           MOVE WS-WORK-AREA-212 TO WS-WORK-AREA-213
           MOVE WS-WORK-AREA-213 TO WS-WORK-AREA-214
           MOVE WS-WORK-AREA-214 TO WS-WORK-AREA-215
           MOVE WS-WORK-AREA-215 TO WS-WORK-AREA-216
           MOVE WS-WORK-AREA-216 TO WS-WORK-AREA-217
           MOVE WS-WORK-AREA-217 TO WS-WORK-AREA-218
           MOVE WS-WORK-AREA-218 TO WS-WORK-AREA-219
           MOVE WS-WORK-AREA-219 TO WS-WORK-AREA-220
           MOVE WS-WORK-AREA-220 TO WS-WORK-AREA-221
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-221 TO WS-WORK-AREA-222
           MOVE WS-WORK-AREA-222 TO WS-WORK-AREA-223
           MOVE WS-WORK-AREA-223 TO WS-WORK-AREA-224
           MOVE WS-WORK-AREA-224 TO WS-WORK-AREA-225
           MOVE WS-WORK-AREA-225 TO WS-WORK-AREA-226
           MOVE WS-WORK-AREA-226 TO WS-WORK-AREA-227
           MOVE WS-WORK-AREA-227 TO WS-WORK-AREA-228
           MOVE WS-WORK-AREA-228 TO WS-WORK-AREA-229
           MOVE WS-WORK-AREA-229 TO WS-WORK-AREA-230
           MOVE WS-WORK-AREA-230 TO WS-WORK-AREA-231
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-231 TO WS-WORK-AREA-232
           MOVE WS-WORK-AREA-232 TO WS-WORK-AREA-233
           MOVE WS-WORK-AREA-233 TO WS-WORK-AREA-234
           MOVE WS-WORK-AREA-234 TO WS-WORK-AREA-235
           MOVE WS-WORK-AREA-235 TO WS-WORK-AREA-236
           MOVE WS-WORK-AREA-236 TO WS-WORK-AREA-237
           MOVE WS-WORK-AREA-237 TO WS-WORK-AREA-238
           MOVE WS-WORK-AREA-238 TO WS-WORK-AREA-239
           MOVE WS-WORK-AREA-239 TO WS-WORK-AREA-240
           .
       8604-SUPPLEMENTAL-04.
      * Supplemental processing rule 4
           MOVE WS-WORK-AREA-240 TO WS-WORK-AREA-241
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-241 TO WS-WORK-AREA-242
           MOVE WS-WORK-AREA-242 TO WS-WORK-AREA-243
           MOVE WS-WORK-AREA-243 TO WS-WORK-AREA-244
           MOVE WS-WORK-AREA-244 TO WS-WORK-AREA-245
           MOVE WS-WORK-AREA-245 TO WS-WORK-AREA-246
           MOVE WS-WORK-AREA-246 TO WS-WORK-AREA-247
           MOVE WS-WORK-AREA-247 TO WS-WORK-AREA-248
           MOVE WS-WORK-AREA-248 TO WS-WORK-AREA-249
           MOVE WS-WORK-AREA-249 TO WS-WORK-AREA-250
           MOVE WS-WORK-AREA-250 TO WS-WORK-AREA-251
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-251 TO WS-WORK-AREA-252
           MOVE WS-WORK-AREA-252 TO WS-WORK-AREA-253
           MOVE WS-WORK-AREA-253 TO WS-WORK-AREA-254
           MOVE WS-WORK-AREA-254 TO WS-WORK-AREA-255
           MOVE WS-WORK-AREA-255 TO WS-WORK-AREA-256
           MOVE WS-WORK-AREA-256 TO WS-WORK-AREA-257
           MOVE WS-WORK-AREA-257 TO WS-WORK-AREA-258
           MOVE WS-WORK-AREA-258 TO WS-WORK-AREA-259
           MOVE WS-WORK-AREA-259 TO WS-WORK-AREA-260
           MOVE WS-WORK-AREA-260 TO WS-WORK-AREA-261
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-261 TO WS-WORK-AREA-262
           MOVE WS-WORK-AREA-262 TO WS-WORK-AREA-263
           MOVE WS-WORK-AREA-263 TO WS-WORK-AREA-264
           MOVE WS-WORK-AREA-264 TO WS-WORK-AREA-265
           MOVE WS-WORK-AREA-265 TO WS-WORK-AREA-266
           MOVE WS-WORK-AREA-266 TO WS-WORK-AREA-267
           MOVE WS-WORK-AREA-267 TO WS-WORK-AREA-268
           MOVE WS-WORK-AREA-268 TO WS-WORK-AREA-269
           MOVE WS-WORK-AREA-269 TO WS-WORK-AREA-270
           MOVE WS-WORK-AREA-270 TO WS-WORK-AREA-271
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-271 TO WS-WORK-AREA-272
           MOVE WS-WORK-AREA-272 TO WS-WORK-AREA-273
           MOVE WS-WORK-AREA-273 TO WS-WORK-AREA-274
           MOVE WS-WORK-AREA-274 TO WS-WORK-AREA-275
           MOVE WS-WORK-AREA-275 TO WS-WORK-AREA-276
           MOVE WS-WORK-AREA-276 TO WS-WORK-AREA-277
           MOVE WS-WORK-AREA-277 TO WS-WORK-AREA-278
           MOVE WS-WORK-AREA-278 TO WS-WORK-AREA-279
           MOVE WS-WORK-AREA-279 TO WS-WORK-AREA-280
           MOVE WS-WORK-AREA-280 TO WS-WORK-AREA-281
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-281 TO WS-WORK-AREA-282
           MOVE WS-WORK-AREA-282 TO WS-WORK-AREA-283
           MOVE WS-WORK-AREA-283 TO WS-WORK-AREA-284
           MOVE WS-WORK-AREA-284 TO WS-WORK-AREA-285
           MOVE WS-WORK-AREA-285 TO WS-WORK-AREA-286
           MOVE WS-WORK-AREA-286 TO WS-WORK-AREA-287
           MOVE WS-WORK-AREA-287 TO WS-WORK-AREA-288
           MOVE WS-WORK-AREA-288 TO WS-WORK-AREA-289
           MOVE WS-WORK-AREA-289 TO WS-WORK-AREA-290
           MOVE WS-WORK-AREA-290 TO WS-WORK-AREA-291
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-291 TO WS-WORK-AREA-292
           MOVE WS-WORK-AREA-292 TO WS-WORK-AREA-293
           MOVE WS-WORK-AREA-293 TO WS-WORK-AREA-294
           MOVE WS-WORK-AREA-294 TO WS-WORK-AREA-295
           MOVE WS-WORK-AREA-295 TO WS-WORK-AREA-296
           MOVE WS-WORK-AREA-296 TO WS-WORK-AREA-297
           MOVE WS-WORK-AREA-297 TO WS-WORK-AREA-298
           MOVE WS-WORK-AREA-298 TO WS-WORK-AREA-299
           MOVE WS-WORK-AREA-299 TO WS-WORK-AREA-300
           .
       8605-SUPPLEMENTAL-05.
      * Supplemental processing rule 5
           MOVE WS-WORK-AREA-300 TO WS-WORK-AREA-301
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-301 TO WS-WORK-AREA-302
           MOVE WS-WORK-AREA-302 TO WS-WORK-AREA-303
           MOVE WS-WORK-AREA-303 TO WS-WORK-AREA-304
           MOVE WS-WORK-AREA-304 TO WS-WORK-AREA-305
           MOVE WS-WORK-AREA-305 TO WS-WORK-AREA-306
           MOVE WS-WORK-AREA-306 TO WS-WORK-AREA-307
           MOVE WS-WORK-AREA-307 TO WS-WORK-AREA-308
           MOVE WS-WORK-AREA-308 TO WS-WORK-AREA-309
           MOVE WS-WORK-AREA-309 TO WS-WORK-AREA-310
           MOVE WS-WORK-AREA-310 TO WS-WORK-AREA-311
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-311 TO WS-WORK-AREA-312
           MOVE WS-WORK-AREA-312 TO WS-WORK-AREA-313
           MOVE WS-WORK-AREA-313 TO WS-WORK-AREA-314
           MOVE WS-WORK-AREA-314 TO WS-WORK-AREA-315
           MOVE WS-WORK-AREA-315 TO WS-WORK-AREA-316
           MOVE WS-WORK-AREA-316 TO WS-WORK-AREA-317
           MOVE WS-WORK-AREA-317 TO WS-WORK-AREA-318
           MOVE WS-WORK-AREA-318 TO WS-WORK-AREA-319
           MOVE WS-WORK-AREA-319 TO WS-WORK-AREA-320
           MOVE WS-WORK-AREA-320 TO WS-WORK-AREA-321
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-321 TO WS-WORK-AREA-322
           MOVE WS-WORK-AREA-322 TO WS-WORK-AREA-323
           MOVE WS-WORK-AREA-323 TO WS-WORK-AREA-324
           MOVE WS-WORK-AREA-324 TO WS-WORK-AREA-325
           MOVE WS-WORK-AREA-325 TO WS-WORK-AREA-326
           MOVE WS-WORK-AREA-326 TO WS-WORK-AREA-327
           MOVE WS-WORK-AREA-327 TO WS-WORK-AREA-328
           MOVE WS-WORK-AREA-328 TO WS-WORK-AREA-329
           MOVE WS-WORK-AREA-329 TO WS-WORK-AREA-330
           MOVE WS-WORK-AREA-330 TO WS-WORK-AREA-331
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-331 TO WS-WORK-AREA-332
           MOVE WS-WORK-AREA-332 TO WS-WORK-AREA-333
           MOVE WS-WORK-AREA-333 TO WS-WORK-AREA-334
           MOVE WS-WORK-AREA-334 TO WS-WORK-AREA-335
           MOVE WS-WORK-AREA-335 TO WS-WORK-AREA-336
           MOVE WS-WORK-AREA-336 TO WS-WORK-AREA-337
           MOVE WS-WORK-AREA-337 TO WS-WORK-AREA-338
           MOVE WS-WORK-AREA-338 TO WS-WORK-AREA-339
           MOVE WS-WORK-AREA-339 TO WS-WORK-AREA-340
           MOVE WS-WORK-AREA-340 TO WS-WORK-AREA-341
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-341 TO WS-WORK-AREA-342
           MOVE WS-WORK-AREA-342 TO WS-WORK-AREA-343
           MOVE WS-WORK-AREA-343 TO WS-WORK-AREA-344
           MOVE WS-WORK-AREA-344 TO WS-WORK-AREA-345
           MOVE WS-WORK-AREA-345 TO WS-WORK-AREA-346
           MOVE WS-WORK-AREA-346 TO WS-WORK-AREA-347
           MOVE WS-WORK-AREA-347 TO WS-WORK-AREA-348
           MOVE WS-WORK-AREA-348 TO WS-WORK-AREA-349
           MOVE WS-WORK-AREA-349 TO WS-WORK-AREA-350
           MOVE WS-WORK-AREA-350 TO WS-WORK-AREA-351
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-351 TO WS-WORK-AREA-352
           MOVE WS-WORK-AREA-352 TO WS-WORK-AREA-353
           MOVE WS-WORK-AREA-353 TO WS-WORK-AREA-354
           MOVE WS-WORK-AREA-354 TO WS-WORK-AREA-355
           MOVE WS-WORK-AREA-355 TO WS-WORK-AREA-356
           MOVE WS-WORK-AREA-356 TO WS-WORK-AREA-357
           MOVE WS-WORK-AREA-357 TO WS-WORK-AREA-358
           MOVE WS-WORK-AREA-358 TO WS-WORK-AREA-359
           MOVE WS-WORK-AREA-359 TO WS-WORK-AREA-360
           .
       8606-SUPPLEMENTAL-06.
      * Supplemental processing rule 6
           MOVE WS-WORK-AREA-360 TO WS-WORK-AREA-361
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-361 TO WS-WORK-AREA-362
           MOVE WS-WORK-AREA-362 TO WS-WORK-AREA-363
           MOVE WS-WORK-AREA-363 TO WS-WORK-AREA-364
           MOVE WS-WORK-AREA-364 TO WS-WORK-AREA-365
           MOVE WS-WORK-AREA-365 TO WS-WORK-AREA-366
           MOVE WS-WORK-AREA-366 TO WS-WORK-AREA-367
           MOVE WS-WORK-AREA-367 TO WS-WORK-AREA-368
           MOVE WS-WORK-AREA-368 TO WS-WORK-AREA-369
           MOVE WS-WORK-AREA-369 TO WS-WORK-AREA-370
           MOVE WS-WORK-AREA-370 TO WS-WORK-AREA-371
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-371 TO WS-WORK-AREA-372
           MOVE WS-WORK-AREA-372 TO WS-WORK-AREA-373
           MOVE WS-WORK-AREA-373 TO WS-WORK-AREA-374
           MOVE WS-WORK-AREA-374 TO WS-WORK-AREA-375
           MOVE WS-WORK-AREA-375 TO WS-WORK-AREA-376
           MOVE WS-WORK-AREA-376 TO WS-WORK-AREA-377
           MOVE WS-WORK-AREA-377 TO WS-WORK-AREA-378
           MOVE WS-WORK-AREA-378 TO WS-WORK-AREA-379
           MOVE WS-WORK-AREA-379 TO WS-WORK-AREA-380
           MOVE WS-WORK-AREA-380 TO WS-WORK-AREA-381
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-381 TO WS-WORK-AREA-382
           MOVE WS-WORK-AREA-382 TO WS-WORK-AREA-383
           MOVE WS-WORK-AREA-383 TO WS-WORK-AREA-384
           MOVE WS-WORK-AREA-384 TO WS-WORK-AREA-385
           MOVE WS-WORK-AREA-385 TO WS-WORK-AREA-386
           MOVE WS-WORK-AREA-386 TO WS-WORK-AREA-387
           MOVE WS-WORK-AREA-387 TO WS-WORK-AREA-388
           MOVE WS-WORK-AREA-388 TO WS-WORK-AREA-389
           MOVE WS-WORK-AREA-389 TO WS-WORK-AREA-390
           MOVE WS-WORK-AREA-390 TO WS-WORK-AREA-391
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-391 TO WS-WORK-AREA-392
           MOVE WS-WORK-AREA-392 TO WS-WORK-AREA-393
           MOVE WS-WORK-AREA-393 TO WS-WORK-AREA-394
           MOVE WS-WORK-AREA-394 TO WS-WORK-AREA-395
           MOVE WS-WORK-AREA-395 TO WS-WORK-AREA-396
           MOVE WS-WORK-AREA-396 TO WS-WORK-AREA-397
           MOVE WS-WORK-AREA-397 TO WS-WORK-AREA-398
           MOVE WS-WORK-AREA-398 TO WS-WORK-AREA-399
           MOVE WS-WORK-AREA-399 TO WS-WORK-AREA-400
           MOVE WS-WORK-AREA-400 TO WS-WORK-AREA-401
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-401 TO WS-WORK-AREA-402
           MOVE WS-WORK-AREA-402 TO WS-WORK-AREA-403
           MOVE WS-WORK-AREA-403 TO WS-WORK-AREA-404
           MOVE WS-WORK-AREA-404 TO WS-WORK-AREA-405
           MOVE WS-WORK-AREA-405 TO WS-WORK-AREA-406
           MOVE WS-WORK-AREA-406 TO WS-WORK-AREA-407
           MOVE WS-WORK-AREA-407 TO WS-WORK-AREA-408
           MOVE WS-WORK-AREA-408 TO WS-WORK-AREA-409
           MOVE WS-WORK-AREA-409 TO WS-WORK-AREA-410
           MOVE WS-WORK-AREA-410 TO WS-WORK-AREA-411
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-411 TO WS-WORK-AREA-412
           MOVE WS-WORK-AREA-412 TO WS-WORK-AREA-413
           MOVE WS-WORK-AREA-413 TO WS-WORK-AREA-414
           MOVE WS-WORK-AREA-414 TO WS-WORK-AREA-415
           MOVE WS-WORK-AREA-415 TO WS-WORK-AREA-416
           MOVE WS-WORK-AREA-416 TO WS-WORK-AREA-417
           MOVE WS-WORK-AREA-417 TO WS-WORK-AREA-418
           MOVE WS-WORK-AREA-418 TO WS-WORK-AREA-419
           MOVE WS-WORK-AREA-419 TO WS-WORK-AREA-420
           .
       8607-SUPPLEMENTAL-07.
      * Supplemental processing rule 7
           MOVE WS-WORK-AREA-420 TO WS-WORK-AREA-421
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-421 TO WS-WORK-AREA-422
           MOVE WS-WORK-AREA-422 TO WS-WORK-AREA-423
           MOVE WS-WORK-AREA-423 TO WS-WORK-AREA-424
           MOVE WS-WORK-AREA-424 TO WS-WORK-AREA-425
           MOVE WS-WORK-AREA-425 TO WS-WORK-AREA-426
           MOVE WS-WORK-AREA-426 TO WS-WORK-AREA-427
           MOVE WS-WORK-AREA-427 TO WS-WORK-AREA-428
           MOVE WS-WORK-AREA-428 TO WS-WORK-AREA-429
           MOVE WS-WORK-AREA-429 TO WS-WORK-AREA-430
           MOVE WS-WORK-AREA-430 TO WS-WORK-AREA-431
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-431 TO WS-WORK-AREA-432
           MOVE WS-WORK-AREA-432 TO WS-WORK-AREA-433
           MOVE WS-WORK-AREA-433 TO WS-WORK-AREA-434
           MOVE WS-WORK-AREA-434 TO WS-WORK-AREA-435
           MOVE WS-WORK-AREA-435 TO WS-WORK-AREA-436
           MOVE WS-WORK-AREA-436 TO WS-WORK-AREA-437
           MOVE WS-WORK-AREA-437 TO WS-WORK-AREA-438
           MOVE WS-WORK-AREA-438 TO WS-WORK-AREA-439
           MOVE WS-WORK-AREA-439 TO WS-WORK-AREA-440
           MOVE WS-WORK-AREA-440 TO WS-WORK-AREA-441
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-441 TO WS-WORK-AREA-442
           MOVE WS-WORK-AREA-442 TO WS-WORK-AREA-443
           MOVE WS-WORK-AREA-443 TO WS-WORK-AREA-444
           MOVE WS-WORK-AREA-444 TO WS-WORK-AREA-445
           MOVE WS-WORK-AREA-445 TO WS-WORK-AREA-446
           MOVE WS-WORK-AREA-446 TO WS-WORK-AREA-447
           MOVE WS-WORK-AREA-447 TO WS-WORK-AREA-448
           MOVE WS-WORK-AREA-448 TO WS-WORK-AREA-449
           MOVE WS-WORK-AREA-449 TO WS-WORK-AREA-450
           MOVE WS-WORK-AREA-450 TO WS-WORK-AREA-451
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-451 TO WS-WORK-AREA-452
           MOVE WS-WORK-AREA-452 TO WS-WORK-AREA-453
           MOVE WS-WORK-AREA-453 TO WS-WORK-AREA-454
           MOVE WS-WORK-AREA-454 TO WS-WORK-AREA-455
           MOVE WS-WORK-AREA-455 TO WS-WORK-AREA-456
           MOVE WS-WORK-AREA-456 TO WS-WORK-AREA-457
           MOVE WS-WORK-AREA-457 TO WS-WORK-AREA-458
           MOVE WS-WORK-AREA-458 TO WS-WORK-AREA-459
           MOVE WS-WORK-AREA-459 TO WS-WORK-AREA-460
           MOVE WS-WORK-AREA-460 TO WS-WORK-AREA-461
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-461 TO WS-WORK-AREA-462
           MOVE WS-WORK-AREA-462 TO WS-WORK-AREA-463
           MOVE WS-WORK-AREA-463 TO WS-WORK-AREA-464
           MOVE WS-WORK-AREA-464 TO WS-WORK-AREA-465
           MOVE WS-WORK-AREA-465 TO WS-WORK-AREA-466
           MOVE WS-WORK-AREA-466 TO WS-WORK-AREA-467
           MOVE WS-WORK-AREA-467 TO WS-WORK-AREA-468
           MOVE WS-WORK-AREA-468 TO WS-WORK-AREA-469
           MOVE WS-WORK-AREA-469 TO WS-WORK-AREA-470
           MOVE WS-WORK-AREA-470 TO WS-WORK-AREA-471
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-471 TO WS-WORK-AREA-472
           MOVE WS-WORK-AREA-472 TO WS-WORK-AREA-473
           MOVE WS-WORK-AREA-473 TO WS-WORK-AREA-474
           MOVE WS-WORK-AREA-474 TO WS-WORK-AREA-475
           MOVE WS-WORK-AREA-475 TO WS-WORK-AREA-476
           MOVE WS-WORK-AREA-476 TO WS-WORK-AREA-477
           MOVE WS-WORK-AREA-477 TO WS-WORK-AREA-478
           MOVE WS-WORK-AREA-478 TO WS-WORK-AREA-479
           MOVE WS-WORK-AREA-479 TO WS-WORK-AREA-480
           .
       8608-SUPPLEMENTAL-08.
      * Supplemental processing rule 8
           MOVE WS-WORK-AREA-480 TO WS-WORK-AREA-481
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-481 TO WS-WORK-AREA-482
           MOVE WS-WORK-AREA-482 TO WS-WORK-AREA-483
           MOVE WS-WORK-AREA-483 TO WS-WORK-AREA-484
           MOVE WS-WORK-AREA-484 TO WS-WORK-AREA-485
           MOVE WS-WORK-AREA-485 TO WS-WORK-AREA-486
           MOVE WS-WORK-AREA-486 TO WS-WORK-AREA-487
           MOVE WS-WORK-AREA-487 TO WS-WORK-AREA-488
           MOVE WS-WORK-AREA-488 TO WS-WORK-AREA-489
           MOVE WS-WORK-AREA-489 TO WS-WORK-AREA-490
           MOVE WS-WORK-AREA-490 TO WS-WORK-AREA-491
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-491 TO WS-WORK-AREA-492
           MOVE WS-WORK-AREA-492 TO WS-WORK-AREA-493
           MOVE WS-WORK-AREA-493 TO WS-WORK-AREA-494
           MOVE WS-WORK-AREA-494 TO WS-WORK-AREA-495
           MOVE WS-WORK-AREA-495 TO WS-WORK-AREA-496
           MOVE WS-WORK-AREA-496 TO WS-WORK-AREA-497
           MOVE WS-WORK-AREA-497 TO WS-WORK-AREA-498
           MOVE WS-WORK-AREA-498 TO WS-WORK-AREA-499
           MOVE WS-WORK-AREA-499 TO WS-WORK-AREA-000
           MOVE WS-WORK-AREA-000 TO WS-WORK-AREA-001
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-001 TO WS-WORK-AREA-002
           MOVE WS-WORK-AREA-002 TO WS-WORK-AREA-003
           MOVE WS-WORK-AREA-003 TO WS-WORK-AREA-004
           MOVE WS-WORK-AREA-004 TO WS-WORK-AREA-005
           MOVE WS-WORK-AREA-005 TO WS-WORK-AREA-006
           MOVE WS-WORK-AREA-006 TO WS-WORK-AREA-007
           MOVE WS-WORK-AREA-007 TO WS-WORK-AREA-008
           MOVE WS-WORK-AREA-008 TO WS-WORK-AREA-009
           MOVE WS-WORK-AREA-009 TO WS-WORK-AREA-010
           MOVE WS-WORK-AREA-010 TO WS-WORK-AREA-011
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-011 TO WS-WORK-AREA-012
           MOVE WS-WORK-AREA-012 TO WS-WORK-AREA-013
           MOVE WS-WORK-AREA-013 TO WS-WORK-AREA-014
           MOVE WS-WORK-AREA-014 TO WS-WORK-AREA-015
           MOVE WS-WORK-AREA-015 TO WS-WORK-AREA-016
           MOVE WS-WORK-AREA-016 TO WS-WORK-AREA-017
           MOVE WS-WORK-AREA-017 TO WS-WORK-AREA-018
           MOVE WS-WORK-AREA-018 TO WS-WORK-AREA-019
           MOVE WS-WORK-AREA-019 TO WS-WORK-AREA-020
           MOVE WS-WORK-AREA-020 TO WS-WORK-AREA-021
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-021 TO WS-WORK-AREA-022
           MOVE WS-WORK-AREA-022 TO WS-WORK-AREA-023
           MOVE WS-WORK-AREA-023 TO WS-WORK-AREA-024
           MOVE WS-WORK-AREA-024 TO WS-WORK-AREA-025
           MOVE WS-WORK-AREA-025 TO WS-WORK-AREA-026
           MOVE WS-WORK-AREA-026 TO WS-WORK-AREA-027
           MOVE WS-WORK-AREA-027 TO WS-WORK-AREA-028
           MOVE WS-WORK-AREA-028 TO WS-WORK-AREA-029
           MOVE WS-WORK-AREA-029 TO WS-WORK-AREA-030
           MOVE WS-WORK-AREA-030 TO WS-WORK-AREA-031
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-031 TO WS-WORK-AREA-032
           MOVE WS-WORK-AREA-032 TO WS-WORK-AREA-033
           MOVE WS-WORK-AREA-033 TO WS-WORK-AREA-034
           MOVE WS-WORK-AREA-034 TO WS-WORK-AREA-035
           MOVE WS-WORK-AREA-035 TO WS-WORK-AREA-036
           MOVE WS-WORK-AREA-036 TO WS-WORK-AREA-037
           MOVE WS-WORK-AREA-037 TO WS-WORK-AREA-038
           MOVE WS-WORK-AREA-038 TO WS-WORK-AREA-039
           MOVE WS-WORK-AREA-039 TO WS-WORK-AREA-040
           .
       8609-SUPPLEMENTAL-09.
      * Supplemental processing rule 9
           MOVE WS-WORK-AREA-040 TO WS-WORK-AREA-041
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-041 TO WS-WORK-AREA-042
           MOVE WS-WORK-AREA-042 TO WS-WORK-AREA-043
           MOVE WS-WORK-AREA-043 TO WS-WORK-AREA-044
           MOVE WS-WORK-AREA-044 TO WS-WORK-AREA-045
           MOVE WS-WORK-AREA-045 TO WS-WORK-AREA-046
           MOVE WS-WORK-AREA-046 TO WS-WORK-AREA-047
           MOVE WS-WORK-AREA-047 TO WS-WORK-AREA-048
           MOVE WS-WORK-AREA-048 TO WS-WORK-AREA-049
           MOVE WS-WORK-AREA-049 TO WS-WORK-AREA-050
           MOVE WS-WORK-AREA-050 TO WS-WORK-AREA-051
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-051 TO WS-WORK-AREA-052
           MOVE WS-WORK-AREA-052 TO WS-WORK-AREA-053
           MOVE WS-WORK-AREA-053 TO WS-WORK-AREA-054
           MOVE WS-WORK-AREA-054 TO WS-WORK-AREA-055
           MOVE WS-WORK-AREA-055 TO WS-WORK-AREA-056
           MOVE WS-WORK-AREA-056 TO WS-WORK-AREA-057
           MOVE WS-WORK-AREA-057 TO WS-WORK-AREA-058
           MOVE WS-WORK-AREA-058 TO WS-WORK-AREA-059
           MOVE WS-WORK-AREA-059 TO WS-WORK-AREA-060
           MOVE WS-WORK-AREA-060 TO WS-WORK-AREA-061
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-061 TO WS-WORK-AREA-062
           MOVE WS-WORK-AREA-062 TO WS-WORK-AREA-063
           MOVE WS-WORK-AREA-063 TO WS-WORK-AREA-064
           MOVE WS-WORK-AREA-064 TO WS-WORK-AREA-065
           MOVE WS-WORK-AREA-065 TO WS-WORK-AREA-066
           MOVE WS-WORK-AREA-066 TO WS-WORK-AREA-067
           MOVE WS-WORK-AREA-067 TO WS-WORK-AREA-068
           MOVE WS-WORK-AREA-068 TO WS-WORK-AREA-069
           MOVE WS-WORK-AREA-069 TO WS-WORK-AREA-070
           MOVE WS-WORK-AREA-070 TO WS-WORK-AREA-071
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-071 TO WS-WORK-AREA-072
           MOVE WS-WORK-AREA-072 TO WS-WORK-AREA-073
           MOVE WS-WORK-AREA-073 TO WS-WORK-AREA-074
           MOVE WS-WORK-AREA-074 TO WS-WORK-AREA-075
           MOVE WS-WORK-AREA-075 TO WS-WORK-AREA-076
           MOVE WS-WORK-AREA-076 TO WS-WORK-AREA-077
           MOVE WS-WORK-AREA-077 TO WS-WORK-AREA-078
           MOVE WS-WORK-AREA-078 TO WS-WORK-AREA-079
           MOVE WS-WORK-AREA-079 TO WS-WORK-AREA-080
           MOVE WS-WORK-AREA-080 TO WS-WORK-AREA-081
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-081 TO WS-WORK-AREA-082
           MOVE WS-WORK-AREA-082 TO WS-WORK-AREA-083
           MOVE WS-WORK-AREA-083 TO WS-WORK-AREA-084
           MOVE WS-WORK-AREA-084 TO WS-WORK-AREA-085
           MOVE WS-WORK-AREA-085 TO WS-WORK-AREA-086
           MOVE WS-WORK-AREA-086 TO WS-WORK-AREA-087
           MOVE WS-WORK-AREA-087 TO WS-WORK-AREA-088
           MOVE WS-WORK-AREA-088 TO WS-WORK-AREA-089
           MOVE WS-WORK-AREA-089 TO WS-WORK-AREA-090
           MOVE WS-WORK-AREA-090 TO WS-WORK-AREA-091
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-091 TO WS-WORK-AREA-092
           MOVE WS-WORK-AREA-092 TO WS-WORK-AREA-093
           MOVE WS-WORK-AREA-093 TO WS-WORK-AREA-094
           MOVE WS-WORK-AREA-094 TO WS-WORK-AREA-095
           MOVE WS-WORK-AREA-095 TO WS-WORK-AREA-096
           MOVE WS-WORK-AREA-096 TO WS-WORK-AREA-097
           MOVE WS-WORK-AREA-097 TO WS-WORK-AREA-098
           MOVE WS-WORK-AREA-098 TO WS-WORK-AREA-099
           MOVE WS-WORK-AREA-099 TO WS-WORK-AREA-100
           .
       8610-SUPPLEMENTAL-10.
      * Supplemental processing rule 10
           MOVE WS-WORK-AREA-100 TO WS-WORK-AREA-101
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-101 TO WS-WORK-AREA-102
           MOVE WS-WORK-AREA-102 TO WS-WORK-AREA-103
           MOVE WS-WORK-AREA-103 TO WS-WORK-AREA-104
           MOVE WS-WORK-AREA-104 TO WS-WORK-AREA-105
           MOVE WS-WORK-AREA-105 TO WS-WORK-AREA-106
           MOVE WS-WORK-AREA-106 TO WS-WORK-AREA-107
           MOVE WS-WORK-AREA-107 TO WS-WORK-AREA-108
           MOVE WS-WORK-AREA-108 TO WS-WORK-AREA-109
           MOVE WS-WORK-AREA-109 TO WS-WORK-AREA-110
           MOVE WS-WORK-AREA-110 TO WS-WORK-AREA-111
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-111 TO WS-WORK-AREA-112
           MOVE WS-WORK-AREA-112 TO WS-WORK-AREA-113
           MOVE WS-WORK-AREA-113 TO WS-WORK-AREA-114
           MOVE WS-WORK-AREA-114 TO WS-WORK-AREA-115
           MOVE WS-WORK-AREA-115 TO WS-WORK-AREA-116
           MOVE WS-WORK-AREA-116 TO WS-WORK-AREA-117
           MOVE WS-WORK-AREA-117 TO WS-WORK-AREA-118
           MOVE WS-WORK-AREA-118 TO WS-WORK-AREA-119
           MOVE WS-WORK-AREA-119 TO WS-WORK-AREA-120
           MOVE WS-WORK-AREA-120 TO WS-WORK-AREA-121
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-121 TO WS-WORK-AREA-122
           MOVE WS-WORK-AREA-122 TO WS-WORK-AREA-123
           MOVE WS-WORK-AREA-123 TO WS-WORK-AREA-124
           MOVE WS-WORK-AREA-124 TO WS-WORK-AREA-125
           MOVE WS-WORK-AREA-125 TO WS-WORK-AREA-126
           MOVE WS-WORK-AREA-126 TO WS-WORK-AREA-127
           MOVE WS-WORK-AREA-127 TO WS-WORK-AREA-128
           MOVE WS-WORK-AREA-128 TO WS-WORK-AREA-129
           MOVE WS-WORK-AREA-129 TO WS-WORK-AREA-130
           MOVE WS-WORK-AREA-130 TO WS-WORK-AREA-131
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-131 TO WS-WORK-AREA-132
           MOVE WS-WORK-AREA-132 TO WS-WORK-AREA-133
           MOVE WS-WORK-AREA-133 TO WS-WORK-AREA-134
           MOVE WS-WORK-AREA-134 TO WS-WORK-AREA-135
           MOVE WS-WORK-AREA-135 TO WS-WORK-AREA-136
           MOVE WS-WORK-AREA-136 TO WS-WORK-AREA-137
           MOVE WS-WORK-AREA-137 TO WS-WORK-AREA-138
           MOVE WS-WORK-AREA-138 TO WS-WORK-AREA-139
           MOVE WS-WORK-AREA-139 TO WS-WORK-AREA-140
           MOVE WS-WORK-AREA-140 TO WS-WORK-AREA-141
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-141 TO WS-WORK-AREA-142
           MOVE WS-WORK-AREA-142 TO WS-WORK-AREA-143
           MOVE WS-WORK-AREA-143 TO WS-WORK-AREA-144
           MOVE WS-WORK-AREA-144 TO WS-WORK-AREA-145
           MOVE WS-WORK-AREA-145 TO WS-WORK-AREA-146
           MOVE WS-WORK-AREA-146 TO WS-WORK-AREA-147
           MOVE WS-WORK-AREA-147 TO WS-WORK-AREA-148
           MOVE WS-WORK-AREA-148 TO WS-WORK-AREA-149
           MOVE WS-WORK-AREA-149 TO WS-WORK-AREA-150
           MOVE WS-WORK-AREA-150 TO WS-WORK-AREA-151
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-151 TO WS-WORK-AREA-152
           MOVE WS-WORK-AREA-152 TO WS-WORK-AREA-153
           MOVE WS-WORK-AREA-153 TO WS-WORK-AREA-154
           MOVE WS-WORK-AREA-154 TO WS-WORK-AREA-155
           MOVE WS-WORK-AREA-155 TO WS-WORK-AREA-156
           MOVE WS-WORK-AREA-156 TO WS-WORK-AREA-157
           MOVE WS-WORK-AREA-157 TO WS-WORK-AREA-158
           MOVE WS-WORK-AREA-158 TO WS-WORK-AREA-159
           MOVE WS-WORK-AREA-159 TO WS-WORK-AREA-160
           .
       8611-SUPPLEMENTAL-11.
      * Supplemental processing rule 11
           MOVE WS-WORK-AREA-160 TO WS-WORK-AREA-161
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-161 TO WS-WORK-AREA-162
           MOVE WS-WORK-AREA-162 TO WS-WORK-AREA-163
           MOVE WS-WORK-AREA-163 TO WS-WORK-AREA-164
           MOVE WS-WORK-AREA-164 TO WS-WORK-AREA-165
           MOVE WS-WORK-AREA-165 TO WS-WORK-AREA-166
           MOVE WS-WORK-AREA-166 TO WS-WORK-AREA-167
           MOVE WS-WORK-AREA-167 TO WS-WORK-AREA-168
           MOVE WS-WORK-AREA-168 TO WS-WORK-AREA-169
           MOVE WS-WORK-AREA-169 TO WS-WORK-AREA-170
           MOVE WS-WORK-AREA-170 TO WS-WORK-AREA-171
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-171 TO WS-WORK-AREA-172
           MOVE WS-WORK-AREA-172 TO WS-WORK-AREA-173
           MOVE WS-WORK-AREA-173 TO WS-WORK-AREA-174
           MOVE WS-WORK-AREA-174 TO WS-WORK-AREA-175
           MOVE WS-WORK-AREA-175 TO WS-WORK-AREA-176
           MOVE WS-WORK-AREA-176 TO WS-WORK-AREA-177
           MOVE WS-WORK-AREA-177 TO WS-WORK-AREA-178
           MOVE WS-WORK-AREA-178 TO WS-WORK-AREA-179
           MOVE WS-WORK-AREA-179 TO WS-WORK-AREA-180
           MOVE WS-WORK-AREA-180 TO WS-WORK-AREA-181
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-181 TO WS-WORK-AREA-182
           MOVE WS-WORK-AREA-182 TO WS-WORK-AREA-183
           MOVE WS-WORK-AREA-183 TO WS-WORK-AREA-184
           MOVE WS-WORK-AREA-184 TO WS-WORK-AREA-185
           MOVE WS-WORK-AREA-185 TO WS-WORK-AREA-186
           MOVE WS-WORK-AREA-186 TO WS-WORK-AREA-187
           MOVE WS-WORK-AREA-187 TO WS-WORK-AREA-188
           MOVE WS-WORK-AREA-188 TO WS-WORK-AREA-189
           MOVE WS-WORK-AREA-189 TO WS-WORK-AREA-190
           MOVE WS-WORK-AREA-190 TO WS-WORK-AREA-191
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-191 TO WS-WORK-AREA-192
           MOVE WS-WORK-AREA-192 TO WS-WORK-AREA-193
           MOVE WS-WORK-AREA-193 TO WS-WORK-AREA-194
           MOVE WS-WORK-AREA-194 TO WS-WORK-AREA-195
           MOVE WS-WORK-AREA-195 TO WS-WORK-AREA-196
           MOVE WS-WORK-AREA-196 TO WS-WORK-AREA-197
           MOVE WS-WORK-AREA-197 TO WS-WORK-AREA-198
           MOVE WS-WORK-AREA-198 TO WS-WORK-AREA-199
           MOVE WS-WORK-AREA-199 TO WS-WORK-AREA-200
           MOVE WS-WORK-AREA-200 TO WS-WORK-AREA-201
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-201 TO WS-WORK-AREA-202
           MOVE WS-WORK-AREA-202 TO WS-WORK-AREA-203
           MOVE WS-WORK-AREA-203 TO WS-WORK-AREA-204
           MOVE WS-WORK-AREA-204 TO WS-WORK-AREA-205
           MOVE WS-WORK-AREA-205 TO WS-WORK-AREA-206
           MOVE WS-WORK-AREA-206 TO WS-WORK-AREA-207
           MOVE WS-WORK-AREA-207 TO WS-WORK-AREA-208
           MOVE WS-WORK-AREA-208 TO WS-WORK-AREA-209
           MOVE WS-WORK-AREA-209 TO WS-WORK-AREA-210
           MOVE WS-WORK-AREA-210 TO WS-WORK-AREA-211
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-211 TO WS-WORK-AREA-212
           MOVE WS-WORK-AREA-212 TO WS-WORK-AREA-213
           MOVE WS-WORK-AREA-213 TO WS-WORK-AREA-214
           MOVE WS-WORK-AREA-214 TO WS-WORK-AREA-215
           MOVE WS-WORK-AREA-215 TO WS-WORK-AREA-216
           MOVE WS-WORK-AREA-216 TO WS-WORK-AREA-217
           MOVE WS-WORK-AREA-217 TO WS-WORK-AREA-218
           MOVE WS-WORK-AREA-218 TO WS-WORK-AREA-219
           MOVE WS-WORK-AREA-219 TO WS-WORK-AREA-220
           .
       8612-SUPPLEMENTAL-12.
      * Supplemental processing rule 12
           MOVE WS-WORK-AREA-220 TO WS-WORK-AREA-221
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-221 TO WS-WORK-AREA-222
           MOVE WS-WORK-AREA-222 TO WS-WORK-AREA-223
           MOVE WS-WORK-AREA-223 TO WS-WORK-AREA-224
           MOVE WS-WORK-AREA-224 TO WS-WORK-AREA-225
           MOVE WS-WORK-AREA-225 TO WS-WORK-AREA-226
           MOVE WS-WORK-AREA-226 TO WS-WORK-AREA-227
           MOVE WS-WORK-AREA-227 TO WS-WORK-AREA-228
           MOVE WS-WORK-AREA-228 TO WS-WORK-AREA-229
           MOVE WS-WORK-AREA-229 TO WS-WORK-AREA-230
           MOVE WS-WORK-AREA-230 TO WS-WORK-AREA-231
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-231 TO WS-WORK-AREA-232
           MOVE WS-WORK-AREA-232 TO WS-WORK-AREA-233
           MOVE WS-WORK-AREA-233 TO WS-WORK-AREA-234
           MOVE WS-WORK-AREA-234 TO WS-WORK-AREA-235
           MOVE WS-WORK-AREA-235 TO WS-WORK-AREA-236
           MOVE WS-WORK-AREA-236 TO WS-WORK-AREA-237
           MOVE WS-WORK-AREA-237 TO WS-WORK-AREA-238
           MOVE WS-WORK-AREA-238 TO WS-WORK-AREA-239
           MOVE WS-WORK-AREA-239 TO WS-WORK-AREA-240
           MOVE WS-WORK-AREA-240 TO WS-WORK-AREA-241
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-241 TO WS-WORK-AREA-242
           MOVE WS-WORK-AREA-242 TO WS-WORK-AREA-243
           MOVE WS-WORK-AREA-243 TO WS-WORK-AREA-244
           MOVE WS-WORK-AREA-244 TO WS-WORK-AREA-245
           MOVE WS-WORK-AREA-245 TO WS-WORK-AREA-246
           MOVE WS-WORK-AREA-246 TO WS-WORK-AREA-247
           MOVE WS-WORK-AREA-247 TO WS-WORK-AREA-248
           MOVE WS-WORK-AREA-248 TO WS-WORK-AREA-249
           MOVE WS-WORK-AREA-249 TO WS-WORK-AREA-250
           MOVE WS-WORK-AREA-250 TO WS-WORK-AREA-251
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-251 TO WS-WORK-AREA-252
           MOVE WS-WORK-AREA-252 TO WS-WORK-AREA-253
           MOVE WS-WORK-AREA-253 TO WS-WORK-AREA-254
           MOVE WS-WORK-AREA-254 TO WS-WORK-AREA-255
           MOVE WS-WORK-AREA-255 TO WS-WORK-AREA-256
           MOVE WS-WORK-AREA-256 TO WS-WORK-AREA-257
           MOVE WS-WORK-AREA-257 TO WS-WORK-AREA-258
           MOVE WS-WORK-AREA-258 TO WS-WORK-AREA-259
           MOVE WS-WORK-AREA-259 TO WS-WORK-AREA-260
           MOVE WS-WORK-AREA-260 TO WS-WORK-AREA-261
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-261 TO WS-WORK-AREA-262
           MOVE WS-WORK-AREA-262 TO WS-WORK-AREA-263
           MOVE WS-WORK-AREA-263 TO WS-WORK-AREA-264
           MOVE WS-WORK-AREA-264 TO WS-WORK-AREA-265
           MOVE WS-WORK-AREA-265 TO WS-WORK-AREA-266
           MOVE WS-WORK-AREA-266 TO WS-WORK-AREA-267
           MOVE WS-WORK-AREA-267 TO WS-WORK-AREA-268
           MOVE WS-WORK-AREA-268 TO WS-WORK-AREA-269
           MOVE WS-WORK-AREA-269 TO WS-WORK-AREA-270
           MOVE WS-WORK-AREA-270 TO WS-WORK-AREA-271
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-271 TO WS-WORK-AREA-272
           MOVE WS-WORK-AREA-272 TO WS-WORK-AREA-273
           MOVE WS-WORK-AREA-273 TO WS-WORK-AREA-274
           MOVE WS-WORK-AREA-274 TO WS-WORK-AREA-275
           MOVE WS-WORK-AREA-275 TO WS-WORK-AREA-276
           MOVE WS-WORK-AREA-276 TO WS-WORK-AREA-277
           MOVE WS-WORK-AREA-277 TO WS-WORK-AREA-278
           MOVE WS-WORK-AREA-278 TO WS-WORK-AREA-279
           MOVE WS-WORK-AREA-279 TO WS-WORK-AREA-280
           .
       8613-SUPPLEMENTAL-13.
      * Supplemental processing rule 13
           MOVE WS-WORK-AREA-280 TO WS-WORK-AREA-281
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-281 TO WS-WORK-AREA-282
           MOVE WS-WORK-AREA-282 TO WS-WORK-AREA-283
           MOVE WS-WORK-AREA-283 TO WS-WORK-AREA-284
           MOVE WS-WORK-AREA-284 TO WS-WORK-AREA-285
           MOVE WS-WORK-AREA-285 TO WS-WORK-AREA-286
           MOVE WS-WORK-AREA-286 TO WS-WORK-AREA-287
           MOVE WS-WORK-AREA-287 TO WS-WORK-AREA-288
           MOVE WS-WORK-AREA-288 TO WS-WORK-AREA-289
           MOVE WS-WORK-AREA-289 TO WS-WORK-AREA-290
           MOVE WS-WORK-AREA-290 TO WS-WORK-AREA-291
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-291 TO WS-WORK-AREA-292
           MOVE WS-WORK-AREA-292 TO WS-WORK-AREA-293
           MOVE WS-WORK-AREA-293 TO WS-WORK-AREA-294
           MOVE WS-WORK-AREA-294 TO WS-WORK-AREA-295
           MOVE WS-WORK-AREA-295 TO WS-WORK-AREA-296
           MOVE WS-WORK-AREA-296 TO WS-WORK-AREA-297
           MOVE WS-WORK-AREA-297 TO WS-WORK-AREA-298
           MOVE WS-WORK-AREA-298 TO WS-WORK-AREA-299
           MOVE WS-WORK-AREA-299 TO WS-WORK-AREA-300
           MOVE WS-WORK-AREA-300 TO WS-WORK-AREA-301
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-301 TO WS-WORK-AREA-302
           MOVE WS-WORK-AREA-302 TO WS-WORK-AREA-303
           MOVE WS-WORK-AREA-303 TO WS-WORK-AREA-304
           MOVE WS-WORK-AREA-304 TO WS-WORK-AREA-305
           MOVE WS-WORK-AREA-305 TO WS-WORK-AREA-306
           MOVE WS-WORK-AREA-306 TO WS-WORK-AREA-307
           MOVE WS-WORK-AREA-307 TO WS-WORK-AREA-308
           MOVE WS-WORK-AREA-308 TO WS-WORK-AREA-309
           MOVE WS-WORK-AREA-309 TO WS-WORK-AREA-310
           MOVE WS-WORK-AREA-310 TO WS-WORK-AREA-311
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-311 TO WS-WORK-AREA-312
           MOVE WS-WORK-AREA-312 TO WS-WORK-AREA-313
           MOVE WS-WORK-AREA-313 TO WS-WORK-AREA-314
           MOVE WS-WORK-AREA-314 TO WS-WORK-AREA-315
           MOVE WS-WORK-AREA-315 TO WS-WORK-AREA-316
           MOVE WS-WORK-AREA-316 TO WS-WORK-AREA-317
           MOVE WS-WORK-AREA-317 TO WS-WORK-AREA-318
           MOVE WS-WORK-AREA-318 TO WS-WORK-AREA-319
           MOVE WS-WORK-AREA-319 TO WS-WORK-AREA-320
           MOVE WS-WORK-AREA-320 TO WS-WORK-AREA-321
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-321 TO WS-WORK-AREA-322
           MOVE WS-WORK-AREA-322 TO WS-WORK-AREA-323
           MOVE WS-WORK-AREA-323 TO WS-WORK-AREA-324
           MOVE WS-WORK-AREA-324 TO WS-WORK-AREA-325
           MOVE WS-WORK-AREA-325 TO WS-WORK-AREA-326
           MOVE WS-WORK-AREA-326 TO WS-WORK-AREA-327
           MOVE WS-WORK-AREA-327 TO WS-WORK-AREA-328
           MOVE WS-WORK-AREA-328 TO WS-WORK-AREA-329
           MOVE WS-WORK-AREA-329 TO WS-WORK-AREA-330
           MOVE WS-WORK-AREA-330 TO WS-WORK-AREA-331
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-331 TO WS-WORK-AREA-332
           MOVE WS-WORK-AREA-332 TO WS-WORK-AREA-333
           MOVE WS-WORK-AREA-333 TO WS-WORK-AREA-334
           MOVE WS-WORK-AREA-334 TO WS-WORK-AREA-335
           MOVE WS-WORK-AREA-335 TO WS-WORK-AREA-336
           MOVE WS-WORK-AREA-336 TO WS-WORK-AREA-337
           MOVE WS-WORK-AREA-337 TO WS-WORK-AREA-338
           MOVE WS-WORK-AREA-338 TO WS-WORK-AREA-339
           MOVE WS-WORK-AREA-339 TO WS-WORK-AREA-340
           .
       8614-SUPPLEMENTAL-14.
      * Supplemental processing rule 14
           MOVE WS-WORK-AREA-340 TO WS-WORK-AREA-341
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-341 TO WS-WORK-AREA-342
           MOVE WS-WORK-AREA-342 TO WS-WORK-AREA-343
           MOVE WS-WORK-AREA-343 TO WS-WORK-AREA-344
           MOVE WS-WORK-AREA-344 TO WS-WORK-AREA-345
           MOVE WS-WORK-AREA-345 TO WS-WORK-AREA-346
           MOVE WS-WORK-AREA-346 TO WS-WORK-AREA-347
           MOVE WS-WORK-AREA-347 TO WS-WORK-AREA-348
           MOVE WS-WORK-AREA-348 TO WS-WORK-AREA-349
           MOVE WS-WORK-AREA-349 TO WS-WORK-AREA-350
           MOVE WS-WORK-AREA-350 TO WS-WORK-AREA-351
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-351 TO WS-WORK-AREA-352
           MOVE WS-WORK-AREA-352 TO WS-WORK-AREA-353
           MOVE WS-WORK-AREA-353 TO WS-WORK-AREA-354
           MOVE WS-WORK-AREA-354 TO WS-WORK-AREA-355
           MOVE WS-WORK-AREA-355 TO WS-WORK-AREA-356
           MOVE WS-WORK-AREA-356 TO WS-WORK-AREA-357
           MOVE WS-WORK-AREA-357 TO WS-WORK-AREA-358
           MOVE WS-WORK-AREA-358 TO WS-WORK-AREA-359
           MOVE WS-WORK-AREA-359 TO WS-WORK-AREA-360
           MOVE WS-WORK-AREA-360 TO WS-WORK-AREA-361
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-361 TO WS-WORK-AREA-362
           MOVE WS-WORK-AREA-362 TO WS-WORK-AREA-363
           MOVE WS-WORK-AREA-363 TO WS-WORK-AREA-364
           MOVE WS-WORK-AREA-364 TO WS-WORK-AREA-365
           MOVE WS-WORK-AREA-365 TO WS-WORK-AREA-366
           MOVE WS-WORK-AREA-366 TO WS-WORK-AREA-367
           MOVE WS-WORK-AREA-367 TO WS-WORK-AREA-368
           MOVE WS-WORK-AREA-368 TO WS-WORK-AREA-369
           MOVE WS-WORK-AREA-369 TO WS-WORK-AREA-370
           MOVE WS-WORK-AREA-370 TO WS-WORK-AREA-371
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-371 TO WS-WORK-AREA-372
           MOVE WS-WORK-AREA-372 TO WS-WORK-AREA-373
           MOVE WS-WORK-AREA-373 TO WS-WORK-AREA-374
           MOVE WS-WORK-AREA-374 TO WS-WORK-AREA-375
           MOVE WS-WORK-AREA-375 TO WS-WORK-AREA-376
           MOVE WS-WORK-AREA-376 TO WS-WORK-AREA-377
           MOVE WS-WORK-AREA-377 TO WS-WORK-AREA-378
           MOVE WS-WORK-AREA-378 TO WS-WORK-AREA-379
           MOVE WS-WORK-AREA-379 TO WS-WORK-AREA-380
           MOVE WS-WORK-AREA-380 TO WS-WORK-AREA-381
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-381 TO WS-WORK-AREA-382
           MOVE WS-WORK-AREA-382 TO WS-WORK-AREA-383
           MOVE WS-WORK-AREA-383 TO WS-WORK-AREA-384
           MOVE WS-WORK-AREA-384 TO WS-WORK-AREA-385
           MOVE WS-WORK-AREA-385 TO WS-WORK-AREA-386
           MOVE WS-WORK-AREA-386 TO WS-WORK-AREA-387
           MOVE WS-WORK-AREA-387 TO WS-WORK-AREA-388
           MOVE WS-WORK-AREA-388 TO WS-WORK-AREA-389
           MOVE WS-WORK-AREA-389 TO WS-WORK-AREA-390
           MOVE WS-WORK-AREA-390 TO WS-WORK-AREA-391
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-391 TO WS-WORK-AREA-392
           MOVE WS-WORK-AREA-392 TO WS-WORK-AREA-393
           MOVE WS-WORK-AREA-393 TO WS-WORK-AREA-394
           MOVE WS-WORK-AREA-394 TO WS-WORK-AREA-395
           MOVE WS-WORK-AREA-395 TO WS-WORK-AREA-396
           MOVE WS-WORK-AREA-396 TO WS-WORK-AREA-397
           MOVE WS-WORK-AREA-397 TO WS-WORK-AREA-398
           MOVE WS-WORK-AREA-398 TO WS-WORK-AREA-399
           MOVE WS-WORK-AREA-399 TO WS-WORK-AREA-400
           .
       8615-SUPPLEMENTAL-15.
      * Supplemental processing rule 15
           MOVE WS-WORK-AREA-400 TO WS-WORK-AREA-401
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-401 TO WS-WORK-AREA-402
           MOVE WS-WORK-AREA-402 TO WS-WORK-AREA-403
           MOVE WS-WORK-AREA-403 TO WS-WORK-AREA-404
           MOVE WS-WORK-AREA-404 TO WS-WORK-AREA-405
           MOVE WS-WORK-AREA-405 TO WS-WORK-AREA-406
           MOVE WS-WORK-AREA-406 TO WS-WORK-AREA-407
           MOVE WS-WORK-AREA-407 TO WS-WORK-AREA-408
           MOVE WS-WORK-AREA-408 TO WS-WORK-AREA-409
           MOVE WS-WORK-AREA-409 TO WS-WORK-AREA-410
           MOVE WS-WORK-AREA-410 TO WS-WORK-AREA-411
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-411 TO WS-WORK-AREA-412
           MOVE WS-WORK-AREA-412 TO WS-WORK-AREA-413
           MOVE WS-WORK-AREA-413 TO WS-WORK-AREA-414
           MOVE WS-WORK-AREA-414 TO WS-WORK-AREA-415
           MOVE WS-WORK-AREA-415 TO WS-WORK-AREA-416
           MOVE WS-WORK-AREA-416 TO WS-WORK-AREA-417
           MOVE WS-WORK-AREA-417 TO WS-WORK-AREA-418
           MOVE WS-WORK-AREA-418 TO WS-WORK-AREA-419
           MOVE WS-WORK-AREA-419 TO WS-WORK-AREA-420
           MOVE WS-WORK-AREA-420 TO WS-WORK-AREA-421
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-421 TO WS-WORK-AREA-422
           MOVE WS-WORK-AREA-422 TO WS-WORK-AREA-423
           MOVE WS-WORK-AREA-423 TO WS-WORK-AREA-424
           MOVE WS-WORK-AREA-424 TO WS-WORK-AREA-425
           MOVE WS-WORK-AREA-425 TO WS-WORK-AREA-426
           MOVE WS-WORK-AREA-426 TO WS-WORK-AREA-427
           MOVE WS-WORK-AREA-427 TO WS-WORK-AREA-428
           MOVE WS-WORK-AREA-428 TO WS-WORK-AREA-429
           MOVE WS-WORK-AREA-429 TO WS-WORK-AREA-430
           MOVE WS-WORK-AREA-430 TO WS-WORK-AREA-431
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-431 TO WS-WORK-AREA-432
           MOVE WS-WORK-AREA-432 TO WS-WORK-AREA-433
           MOVE WS-WORK-AREA-433 TO WS-WORK-AREA-434
           MOVE WS-WORK-AREA-434 TO WS-WORK-AREA-435
           MOVE WS-WORK-AREA-435 TO WS-WORK-AREA-436
           MOVE WS-WORK-AREA-436 TO WS-WORK-AREA-437
           MOVE WS-WORK-AREA-437 TO WS-WORK-AREA-438
           MOVE WS-WORK-AREA-438 TO WS-WORK-AREA-439
           MOVE WS-WORK-AREA-439 TO WS-WORK-AREA-440
           MOVE WS-WORK-AREA-440 TO WS-WORK-AREA-441
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-441 TO WS-WORK-AREA-442
           MOVE WS-WORK-AREA-442 TO WS-WORK-AREA-443
           MOVE WS-WORK-AREA-443 TO WS-WORK-AREA-444
           MOVE WS-WORK-AREA-444 TO WS-WORK-AREA-445
           MOVE WS-WORK-AREA-445 TO WS-WORK-AREA-446
           MOVE WS-WORK-AREA-446 TO WS-WORK-AREA-447
           MOVE WS-WORK-AREA-447 TO WS-WORK-AREA-448
           MOVE WS-WORK-AREA-448 TO WS-WORK-AREA-449
           MOVE WS-WORK-AREA-449 TO WS-WORK-AREA-450
           MOVE WS-WORK-AREA-450 TO WS-WORK-AREA-451
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-451 TO WS-WORK-AREA-452
           MOVE WS-WORK-AREA-452 TO WS-WORK-AREA-453
           MOVE WS-WORK-AREA-453 TO WS-WORK-AREA-454
           MOVE WS-WORK-AREA-454 TO WS-WORK-AREA-455
           MOVE WS-WORK-AREA-455 TO WS-WORK-AREA-456
           MOVE WS-WORK-AREA-456 TO WS-WORK-AREA-457
           MOVE WS-WORK-AREA-457 TO WS-WORK-AREA-458
           MOVE WS-WORK-AREA-458 TO WS-WORK-AREA-459
           MOVE WS-WORK-AREA-459 TO WS-WORK-AREA-460
           .
       8616-SUPPLEMENTAL-16.
      * Supplemental processing rule 16
           MOVE WS-WORK-AREA-460 TO WS-WORK-AREA-461
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-461 TO WS-WORK-AREA-462
           MOVE WS-WORK-AREA-462 TO WS-WORK-AREA-463
           MOVE WS-WORK-AREA-463 TO WS-WORK-AREA-464
           MOVE WS-WORK-AREA-464 TO WS-WORK-AREA-465
           MOVE WS-WORK-AREA-465 TO WS-WORK-AREA-466
           MOVE WS-WORK-AREA-466 TO WS-WORK-AREA-467
           MOVE WS-WORK-AREA-467 TO WS-WORK-AREA-468
           MOVE WS-WORK-AREA-468 TO WS-WORK-AREA-469
           MOVE WS-WORK-AREA-469 TO WS-WORK-AREA-470
           MOVE WS-WORK-AREA-470 TO WS-WORK-AREA-471
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-471 TO WS-WORK-AREA-472
           MOVE WS-WORK-AREA-472 TO WS-WORK-AREA-473
           MOVE WS-WORK-AREA-473 TO WS-WORK-AREA-474
           MOVE WS-WORK-AREA-474 TO WS-WORK-AREA-475
           MOVE WS-WORK-AREA-475 TO WS-WORK-AREA-476
           MOVE WS-WORK-AREA-476 TO WS-WORK-AREA-477
           MOVE WS-WORK-AREA-477 TO WS-WORK-AREA-478
           MOVE WS-WORK-AREA-478 TO WS-WORK-AREA-479
           MOVE WS-WORK-AREA-479 TO WS-WORK-AREA-480
           MOVE WS-WORK-AREA-480 TO WS-WORK-AREA-481
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-481 TO WS-WORK-AREA-482
           MOVE WS-WORK-AREA-482 TO WS-WORK-AREA-483
           MOVE WS-WORK-AREA-483 TO WS-WORK-AREA-484
           MOVE WS-WORK-AREA-484 TO WS-WORK-AREA-485
           MOVE WS-WORK-AREA-485 TO WS-WORK-AREA-486
           MOVE WS-WORK-AREA-486 TO WS-WORK-AREA-487
           MOVE WS-WORK-AREA-487 TO WS-WORK-AREA-488
           MOVE WS-WORK-AREA-488 TO WS-WORK-AREA-489
           MOVE WS-WORK-AREA-489 TO WS-WORK-AREA-490
           MOVE WS-WORK-AREA-490 TO WS-WORK-AREA-491
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-491 TO WS-WORK-AREA-492
           MOVE WS-WORK-AREA-492 TO WS-WORK-AREA-493
           MOVE WS-WORK-AREA-493 TO WS-WORK-AREA-494
           MOVE WS-WORK-AREA-494 TO WS-WORK-AREA-495
           MOVE WS-WORK-AREA-495 TO WS-WORK-AREA-496
           MOVE WS-WORK-AREA-496 TO WS-WORK-AREA-497
           MOVE WS-WORK-AREA-497 TO WS-WORK-AREA-498
           MOVE WS-WORK-AREA-498 TO WS-WORK-AREA-499
           MOVE WS-WORK-AREA-499 TO WS-WORK-AREA-000
           MOVE WS-WORK-AREA-000 TO WS-WORK-AREA-001
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-001 TO WS-WORK-AREA-002
           MOVE WS-WORK-AREA-002 TO WS-WORK-AREA-003
           MOVE WS-WORK-AREA-003 TO WS-WORK-AREA-004
           MOVE WS-WORK-AREA-004 TO WS-WORK-AREA-005
           MOVE WS-WORK-AREA-005 TO WS-WORK-AREA-006
           MOVE WS-WORK-AREA-006 TO WS-WORK-AREA-007
           MOVE WS-WORK-AREA-007 TO WS-WORK-AREA-008
           MOVE WS-WORK-AREA-008 TO WS-WORK-AREA-009
           MOVE WS-WORK-AREA-009 TO WS-WORK-AREA-010
           MOVE WS-WORK-AREA-010 TO WS-WORK-AREA-011
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-011 TO WS-WORK-AREA-012
           MOVE WS-WORK-AREA-012 TO WS-WORK-AREA-013
           MOVE WS-WORK-AREA-013 TO WS-WORK-AREA-014
           MOVE WS-WORK-AREA-014 TO WS-WORK-AREA-015
           MOVE WS-WORK-AREA-015 TO WS-WORK-AREA-016
           MOVE WS-WORK-AREA-016 TO WS-WORK-AREA-017
           MOVE WS-WORK-AREA-017 TO WS-WORK-AREA-018
           MOVE WS-WORK-AREA-018 TO WS-WORK-AREA-019
           MOVE WS-WORK-AREA-019 TO WS-WORK-AREA-020
           .
       8617-SUPPLEMENTAL-17.
      * Supplemental processing rule 17
           MOVE WS-WORK-AREA-020 TO WS-WORK-AREA-021
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-021 TO WS-WORK-AREA-022
           MOVE WS-WORK-AREA-022 TO WS-WORK-AREA-023
           MOVE WS-WORK-AREA-023 TO WS-WORK-AREA-024
           MOVE WS-WORK-AREA-024 TO WS-WORK-AREA-025
           MOVE WS-WORK-AREA-025 TO WS-WORK-AREA-026
           MOVE WS-WORK-AREA-026 TO WS-WORK-AREA-027
           MOVE WS-WORK-AREA-027 TO WS-WORK-AREA-028
           MOVE WS-WORK-AREA-028 TO WS-WORK-AREA-029
           MOVE WS-WORK-AREA-029 TO WS-WORK-AREA-030
           MOVE WS-WORK-AREA-030 TO WS-WORK-AREA-031
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-031 TO WS-WORK-AREA-032
           MOVE WS-WORK-AREA-032 TO WS-WORK-AREA-033
           MOVE WS-WORK-AREA-033 TO WS-WORK-AREA-034
           MOVE WS-WORK-AREA-034 TO WS-WORK-AREA-035
           MOVE WS-WORK-AREA-035 TO WS-WORK-AREA-036
           MOVE WS-WORK-AREA-036 TO WS-WORK-AREA-037
           MOVE WS-WORK-AREA-037 TO WS-WORK-AREA-038
           MOVE WS-WORK-AREA-038 TO WS-WORK-AREA-039
           MOVE WS-WORK-AREA-039 TO WS-WORK-AREA-040
           MOVE WS-WORK-AREA-040 TO WS-WORK-AREA-041
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-041 TO WS-WORK-AREA-042
           MOVE WS-WORK-AREA-042 TO WS-WORK-AREA-043
           MOVE WS-WORK-AREA-043 TO WS-WORK-AREA-044
           MOVE WS-WORK-AREA-044 TO WS-WORK-AREA-045
           MOVE WS-WORK-AREA-045 TO WS-WORK-AREA-046
           MOVE WS-WORK-AREA-046 TO WS-WORK-AREA-047
           MOVE WS-WORK-AREA-047 TO WS-WORK-AREA-048
           MOVE WS-WORK-AREA-048 TO WS-WORK-AREA-049
           MOVE WS-WORK-AREA-049 TO WS-WORK-AREA-050
           MOVE WS-WORK-AREA-050 TO WS-WORK-AREA-051
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-051 TO WS-WORK-AREA-052
           MOVE WS-WORK-AREA-052 TO WS-WORK-AREA-053
           MOVE WS-WORK-AREA-053 TO WS-WORK-AREA-054
           MOVE WS-WORK-AREA-054 TO WS-WORK-AREA-055
           MOVE WS-WORK-AREA-055 TO WS-WORK-AREA-056
           MOVE WS-WORK-AREA-056 TO WS-WORK-AREA-057
           MOVE WS-WORK-AREA-057 TO WS-WORK-AREA-058
           MOVE WS-WORK-AREA-058 TO WS-WORK-AREA-059
           MOVE WS-WORK-AREA-059 TO WS-WORK-AREA-060
           MOVE WS-WORK-AREA-060 TO WS-WORK-AREA-061
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-061 TO WS-WORK-AREA-062
           MOVE WS-WORK-AREA-062 TO WS-WORK-AREA-063
           MOVE WS-WORK-AREA-063 TO WS-WORK-AREA-064
           MOVE WS-WORK-AREA-064 TO WS-WORK-AREA-065
           MOVE WS-WORK-AREA-065 TO WS-WORK-AREA-066
           MOVE WS-WORK-AREA-066 TO WS-WORK-AREA-067
           MOVE WS-WORK-AREA-067 TO WS-WORK-AREA-068
           MOVE WS-WORK-AREA-068 TO WS-WORK-AREA-069
           MOVE WS-WORK-AREA-069 TO WS-WORK-AREA-070
           MOVE WS-WORK-AREA-070 TO WS-WORK-AREA-071
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-071 TO WS-WORK-AREA-072
           MOVE WS-WORK-AREA-072 TO WS-WORK-AREA-073
           MOVE WS-WORK-AREA-073 TO WS-WORK-AREA-074
           MOVE WS-WORK-AREA-074 TO WS-WORK-AREA-075
           MOVE WS-WORK-AREA-075 TO WS-WORK-AREA-076
           MOVE WS-WORK-AREA-076 TO WS-WORK-AREA-077
           MOVE WS-WORK-AREA-077 TO WS-WORK-AREA-078
           MOVE WS-WORK-AREA-078 TO WS-WORK-AREA-079
           MOVE WS-WORK-AREA-079 TO WS-WORK-AREA-080
           .
       8618-SUPPLEMENTAL-18.
      * Supplemental processing rule 18
           MOVE WS-WORK-AREA-080 TO WS-WORK-AREA-081
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-081 TO WS-WORK-AREA-082
           MOVE WS-WORK-AREA-082 TO WS-WORK-AREA-083
           MOVE WS-WORK-AREA-083 TO WS-WORK-AREA-084
           MOVE WS-WORK-AREA-084 TO WS-WORK-AREA-085
           MOVE WS-WORK-AREA-085 TO WS-WORK-AREA-086
           MOVE WS-WORK-AREA-086 TO WS-WORK-AREA-087
           MOVE WS-WORK-AREA-087 TO WS-WORK-AREA-088
           MOVE WS-WORK-AREA-088 TO WS-WORK-AREA-089
           MOVE WS-WORK-AREA-089 TO WS-WORK-AREA-090
           MOVE WS-WORK-AREA-090 TO WS-WORK-AREA-091
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-091 TO WS-WORK-AREA-092
           MOVE WS-WORK-AREA-092 TO WS-WORK-AREA-093
           MOVE WS-WORK-AREA-093 TO WS-WORK-AREA-094
           MOVE WS-WORK-AREA-094 TO WS-WORK-AREA-095
           MOVE WS-WORK-AREA-095 TO WS-WORK-AREA-096
           MOVE WS-WORK-AREA-096 TO WS-WORK-AREA-097
           MOVE WS-WORK-AREA-097 TO WS-WORK-AREA-098
           MOVE WS-WORK-AREA-098 TO WS-WORK-AREA-099
           MOVE WS-WORK-AREA-099 TO WS-WORK-AREA-100
           MOVE WS-WORK-AREA-100 TO WS-WORK-AREA-101
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-101 TO WS-WORK-AREA-102
           MOVE WS-WORK-AREA-102 TO WS-WORK-AREA-103
           MOVE WS-WORK-AREA-103 TO WS-WORK-AREA-104
           MOVE WS-WORK-AREA-104 TO WS-WORK-AREA-105
           MOVE WS-WORK-AREA-105 TO WS-WORK-AREA-106
           MOVE WS-WORK-AREA-106 TO WS-WORK-AREA-107
           MOVE WS-WORK-AREA-107 TO WS-WORK-AREA-108
           MOVE WS-WORK-AREA-108 TO WS-WORK-AREA-109
           MOVE WS-WORK-AREA-109 TO WS-WORK-AREA-110
           MOVE WS-WORK-AREA-110 TO WS-WORK-AREA-111
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-111 TO WS-WORK-AREA-112
           MOVE WS-WORK-AREA-112 TO WS-WORK-AREA-113
           MOVE WS-WORK-AREA-113 TO WS-WORK-AREA-114
           MOVE WS-WORK-AREA-114 TO WS-WORK-AREA-115
           MOVE WS-WORK-AREA-115 TO WS-WORK-AREA-116
           MOVE WS-WORK-AREA-116 TO WS-WORK-AREA-117
           MOVE WS-WORK-AREA-117 TO WS-WORK-AREA-118
           MOVE WS-WORK-AREA-118 TO WS-WORK-AREA-119
           MOVE WS-WORK-AREA-119 TO WS-WORK-AREA-120
           MOVE WS-WORK-AREA-120 TO WS-WORK-AREA-121
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-121 TO WS-WORK-AREA-122
           MOVE WS-WORK-AREA-122 TO WS-WORK-AREA-123
           MOVE WS-WORK-AREA-123 TO WS-WORK-AREA-124
           MOVE WS-WORK-AREA-124 TO WS-WORK-AREA-125
           MOVE WS-WORK-AREA-125 TO WS-WORK-AREA-126
           MOVE WS-WORK-AREA-126 TO WS-WORK-AREA-127
           MOVE WS-WORK-AREA-127 TO WS-WORK-AREA-128
           MOVE WS-WORK-AREA-128 TO WS-WORK-AREA-129
           MOVE WS-WORK-AREA-129 TO WS-WORK-AREA-130
           MOVE WS-WORK-AREA-130 TO WS-WORK-AREA-131
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-131 TO WS-WORK-AREA-132
           MOVE WS-WORK-AREA-132 TO WS-WORK-AREA-133
           MOVE WS-WORK-AREA-133 TO WS-WORK-AREA-134
           MOVE WS-WORK-AREA-134 TO WS-WORK-AREA-135
           MOVE WS-WORK-AREA-135 TO WS-WORK-AREA-136
           MOVE WS-WORK-AREA-136 TO WS-WORK-AREA-137
           MOVE WS-WORK-AREA-137 TO WS-WORK-AREA-138
           MOVE WS-WORK-AREA-138 TO WS-WORK-AREA-139
           MOVE WS-WORK-AREA-139 TO WS-WORK-AREA-140
           .
       8619-SUPPLEMENTAL-19.
      * Supplemental processing rule 19
           MOVE WS-WORK-AREA-140 TO WS-WORK-AREA-141
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-141 TO WS-WORK-AREA-142
           MOVE WS-WORK-AREA-142 TO WS-WORK-AREA-143
           MOVE WS-WORK-AREA-143 TO WS-WORK-AREA-144
           MOVE WS-WORK-AREA-144 TO WS-WORK-AREA-145
           MOVE WS-WORK-AREA-145 TO WS-WORK-AREA-146
           MOVE WS-WORK-AREA-146 TO WS-WORK-AREA-147
           MOVE WS-WORK-AREA-147 TO WS-WORK-AREA-148
           MOVE WS-WORK-AREA-148 TO WS-WORK-AREA-149
           MOVE WS-WORK-AREA-149 TO WS-WORK-AREA-150
           MOVE WS-WORK-AREA-150 TO WS-WORK-AREA-151
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-151 TO WS-WORK-AREA-152
           MOVE WS-WORK-AREA-152 TO WS-WORK-AREA-153
           MOVE WS-WORK-AREA-153 TO WS-WORK-AREA-154
           MOVE WS-WORK-AREA-154 TO WS-WORK-AREA-155
           MOVE WS-WORK-AREA-155 TO WS-WORK-AREA-156
           MOVE WS-WORK-AREA-156 TO WS-WORK-AREA-157
           MOVE WS-WORK-AREA-157 TO WS-WORK-AREA-158
           MOVE WS-WORK-AREA-158 TO WS-WORK-AREA-159
           MOVE WS-WORK-AREA-159 TO WS-WORK-AREA-160
           MOVE WS-WORK-AREA-160 TO WS-WORK-AREA-161
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-161 TO WS-WORK-AREA-162
           MOVE WS-WORK-AREA-162 TO WS-WORK-AREA-163
           MOVE WS-WORK-AREA-163 TO WS-WORK-AREA-164
           MOVE WS-WORK-AREA-164 TO WS-WORK-AREA-165
           MOVE WS-WORK-AREA-165 TO WS-WORK-AREA-166
           MOVE WS-WORK-AREA-166 TO WS-WORK-AREA-167
           MOVE WS-WORK-AREA-167 TO WS-WORK-AREA-168
           MOVE WS-WORK-AREA-168 TO WS-WORK-AREA-169
           MOVE WS-WORK-AREA-169 TO WS-WORK-AREA-170
           MOVE WS-WORK-AREA-170 TO WS-WORK-AREA-171
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-171 TO WS-WORK-AREA-172
           MOVE WS-WORK-AREA-172 TO WS-WORK-AREA-173
           MOVE WS-WORK-AREA-173 TO WS-WORK-AREA-174
           MOVE WS-WORK-AREA-174 TO WS-WORK-AREA-175
           MOVE WS-WORK-AREA-175 TO WS-WORK-AREA-176
           MOVE WS-WORK-AREA-176 TO WS-WORK-AREA-177
           MOVE WS-WORK-AREA-177 TO WS-WORK-AREA-178
           MOVE WS-WORK-AREA-178 TO WS-WORK-AREA-179
           MOVE WS-WORK-AREA-179 TO WS-WORK-AREA-180
           MOVE WS-WORK-AREA-180 TO WS-WORK-AREA-181
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-181 TO WS-WORK-AREA-182
           MOVE WS-WORK-AREA-182 TO WS-WORK-AREA-183
           MOVE WS-WORK-AREA-183 TO WS-WORK-AREA-184
           MOVE WS-WORK-AREA-184 TO WS-WORK-AREA-185
           MOVE WS-WORK-AREA-185 TO WS-WORK-AREA-186
           MOVE WS-WORK-AREA-186 TO WS-WORK-AREA-187
           MOVE WS-WORK-AREA-187 TO WS-WORK-AREA-188
           MOVE WS-WORK-AREA-188 TO WS-WORK-AREA-189
           MOVE WS-WORK-AREA-189 TO WS-WORK-AREA-190
           MOVE WS-WORK-AREA-190 TO WS-WORK-AREA-191
           IF WS-VALID-CLAIM-FLAG = 'Y'
               ADD 1 TO WS-BATCH-CLAIM-COUNT
           END-IF
           MOVE WS-WORK-AREA-191 TO WS-WORK-AREA-192
           MOVE WS-WORK-AREA-192 TO WS-WORK-AREA-193
           MOVE WS-WORK-AREA-193 TO WS-WORK-AREA-194
           MOVE WS-WORK-AREA-194 TO WS-WORK-AREA-195
           MOVE WS-WORK-AREA-195 TO WS-WORK-AREA-196
           MOVE WS-WORK-AREA-196 TO WS-WORK-AREA-197
           MOVE WS-WORK-AREA-197 TO WS-WORK-AREA-198
           MOVE WS-WORK-AREA-198 TO WS-WORK-AREA-199
           MOVE WS-WORK-AREA-199 TO WS-WORK-AREA-200
           .
               PERFORM 9500-ABEND-HANDLER
           END-IF
           PERFORM 1100-LOAD-FEE-SCHEDULE
           PERFORM 1200-LOAD-EDIT-RULES
           READ CLAIM-INPUT-FILE INTO WS-CLAIM-RECORD
           ADD 1 TO WS-TOTAL-CLAIMS-READ.
       1100-LOAD-FEE-SCHEDULE.
           EXEC SQL
               SELECT PROC_CODE, ALLOWED_AMT, EFF_DATE
               INTO :WS-FEE-PROC-CODE,
                    :WS-FEE-ALLOWED,
                    :WS-FEE-EFF-DATE
               FROM CLAIM_FEE_SCHEDULE
               WHERE STATUS = 'A'
           END-EXEC
           IF SQLCODE NOT = 0
               DISPLAY 'FEE SCHEDULE LOAD ERROR: ' SQLCODE
               PERFORM 9500-ABEND-HANDLER
           END-IF.
       1200-LOAD-EDIT-RULES.
           EXEC SQL
               SELECT RULE_ID, RULE_TYPE, FIELD1, FIELD2,
                      OPERATOR, VALUE, ACTION, MESSAGE
               INTO :WS-EDIT-RULE-ID,
                    :WS-EDIT-RULE-TYP,
                    :WS-EDIT-FIELD-1,
                    :WS-EDIT-FIELD-2,
                    :WS-EDIT-OPERATOR,
                    :WS-EDIT-VALUE,
                    :WS-EDIT-ACTION,
                    :WS-EDIT-MSG
               FROM CLAIM_EDIT_RULES
               WHERE ACTIVE_IND = 'Y'
           END-EXEC.
       2000-PROCESS-CLAIMS.
           INITIALIZE WS-VALID-CLAIM-FLAG
           SET VALID-CLAIM-YES TO TRUE
           PERFORM 2100-VALIDATE-CLAIM-FORMAT
           IF VALID-CLAIM-YES
               PERFORM 2200-LOOKUP-POLICY
           END-IF
           IF VALID-CLAIM-YES
               PERFORM 2300-CHECK-COVERAGE
           END-IF
           IF VALID-CLAIM-YES
               PERFORM 2400-CHECK-DUPLICATES
           END-IF
           IF VALID-CLAIM-YES
               PERFORM 2500-VALIDATE-PROVIDER
           END-IF
           IF VALID-CLAIM-YES
               PERFORM 2600-CHECK-TIMELY-FILING
           END-IF
           IF VALID-CLAIM-YES
               PERFORM 2700-CHECK-PRE-AUTH
           END-IF
           IF VALID-CLAIM-YES
               PERFORM 2800-RUN-EDIT-RULES
           END-IF
           IF VALID-CLAIM-YES
               PERFORM 3000-CALCULATE-PAYMENT
               PERFORM 4000-WRITE-APPROVED-CLAIM
           ELSE
               PERFORM 5000-WRITE-DENIED-CLAIM
           END-IF
           PERFORM 6000-WRITE-AUDIT-TRAIL
           READ CLAIM-INPUT-FILE INTO WS-CLAIM-RECORD
           ADD 1 TO WS-TOTAL-CLAIMS-READ.
       2100-VALIDATE-CLAIM-FORMAT.
      *-----------------------------------------------
      * Validate all required fields in the claim record
      *-----------------------------------------------
      * Check: Claim Number
           IF WS-CLAIM-NUMBER = SPACES
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM01' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Claim Number'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
      * Check: Member ID
           IF WS-MEMBER-ID = SPACES
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM02' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Member ID'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
      * Check: Provider ID
           IF WS-PROVIDER-ID = SPACES
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM03' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Provider ID'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
      * Check: Service Date
           IF WS-SERVICE-DATE = ZEROS
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM04' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Service Date'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
      * Check: Billed Amount
           IF WS-BILLED-AMOUNT = ZEROS
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM05' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Billed Amount'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
      * Check: Claim Type
           IF WS-CLAIM-TYPE = SPACES
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM06' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Claim Type'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
      * Check: Diagnosis Code
           IF WS-DIAGNOSIS-CODE-1 = SPACES
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM07' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Diagnosis Code'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
      * Check: Procedure Code
           IF WS-PROCEDURE-CODE = SPACES
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM08' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Procedure Code'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
      * Check: Place of Service
           IF WS-PLACE-OF-SERVICE = SPACES
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM09' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Place of Service'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
      * Check: Provider NPI
           IF WS-PROVIDER-NPI = SPACES
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM10' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Provider NPI'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
      * Check: Filing Date
           IF WS-FILING-DATE = ZEROS
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM11' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Filing Date'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
      * Check: Units of Service
           IF WS-UNITS-OF-SERVICE = ZEROS
               SET VALID-CLAIM-NO TO TRUE
               MOVE 'CLM12' TO WS-REJECT-REASON-1
               DISPLAY 'CLAIM ' WS-CLAIM-NUMBER
                   ' FAILED: Units of Service'
               MOVE SPACES TO WS-WORK-AREA-000
               MOVE SPACES TO WS-WORK-AREA-001
               MOVE SPACES TO WS-WORK-AREA-002
               MOVE SPACES TO WS-WORK-AREA-003
               MOVE SPACES TO WS-WORK-AREA-004
           END-IF
           .
       2200-LOOKUP-POLICY.
      *-----------------------------------------------
      * Look up member's policy in DB2
      *-----------------------------------------------
           EXEC SQL
               SELECT MEMBER_ID, GROUP_NUM, PLAN_TYPE,
                      EFF_DATE, TERM_DATE, COPAY_AMT,
                      DEDUCT_AMT, DEDUCT_MET,
                      OOP_AMT, OOP_MAX,
                      COINS_PCT, COVERAGE_CD,
                      NETWORK_IND, PRE_AUTH_IND,
                      COB_IND, STATUS
               INTO :WS-POL-MEMBER-ID,
                    :WS-POL-GROUP-NUMBER,
                    :WS-POL-PLAN-TYPE,
                    :WS-POL-EFFECTIVE-DATE,
                    :WS-POL-TERM-DATE,
                    :WS-POL-COPAY-AMT,
                    :WS-POL-DEDUCTIBLE-AMT,
                    :WS-POL-DEDUCT-MET,
                    :WS-POL-OUT-OF-POCKET,
                    :WS-POL-OOP-MAX,
                    :WS-POL-COINSURANCE-PCT,
                    :WS-POL-COVERAGE-CODE,
                    :WS-POL-NETWORK-IND,
                    :WS-POL-PRE-AUTH-IND,
                    :WS-POL-COB-IND,
                    :WS-POL-STATUS
               FROM POLICY_MASTER
               WHERE MEMBER_ID = :WS-MEMBER-ID
                 AND STATUS = 'A'
           END-EXEC
           EVALUATE SQLCODE
               WHEN 0
                   SET POLICY-FOUND-YES TO TRUE
               WHEN +100
                   SET VALID-CLAIM-NO TO TRUE
                   MOVE 'POL01' TO WS-REJECT-REASON-1
                   DISPLAY 'NO ACTIVE POLICY FOR MEMBER '
                       WS-MEMBER-ID
               WHEN OTHER
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   PERFORM 9500-ABEND-HANDLER
           END-EVALUATE.
       2300-CHECK-COVERAGE.
      *-----------------------------------------------
      * Verify coverage is active for the service date
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-241
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-244
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-246
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-251
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2300-CHECK-COVERAGE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-256
               INSPECT WS-WORK-AREA-258
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-260
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-258 TO WS-WORK-AREA-265
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-261
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-264
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-266
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-271
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2300-CHECK-COVERAGE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-276
               INSPECT WS-WORK-AREA-278
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-280
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-278 TO WS-WORK-AREA-285
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-281
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-284
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-286
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-291
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2300-CHECK-COVERAGE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-296
               INSPECT WS-WORK-AREA-298
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-300
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-298 TO WS-WORK-AREA-305
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-301
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-304
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-306
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-311
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2300-CHECK-COVERAGE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-316
               INSPECT WS-WORK-AREA-318
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-320
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-318 TO WS-WORK-AREA-325
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-321
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-324
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-326
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-331
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2300-CHECK-COVERAGE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-336
               INSPECT WS-WORK-AREA-338
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-340
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-338 TO WS-WORK-AREA-345
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-341
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-344
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-346
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-351
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2300-CHECK-COVERAGE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-356
               INSPECT WS-WORK-AREA-358
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-360
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-358 TO WS-WORK-AREA-365
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2400-CHECK-DUPLICATES.
      *-----------------------------------------------
      * Check for duplicate claim submissions
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-068
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-071
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-073
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-078
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2400-CHECK-DUPLICATES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-083
               INSPECT WS-WORK-AREA-085
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-087
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-085 TO WS-WORK-AREA-092
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-088
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-091
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-093
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-098
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2400-CHECK-DUPLICATES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-103
               INSPECT WS-WORK-AREA-105
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-107
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-105 TO WS-WORK-AREA-112
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-108
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-111
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-113
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-118
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2400-CHECK-DUPLICATES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-123
               INSPECT WS-WORK-AREA-125
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-127
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-125 TO WS-WORK-AREA-132
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-128
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-131
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-133
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-138
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2400-CHECK-DUPLICATES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-143
               INSPECT WS-WORK-AREA-145
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-147
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-145 TO WS-WORK-AREA-152
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-148
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-151
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-153
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-158
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2400-CHECK-DUPLICATES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-163
               INSPECT WS-WORK-AREA-165
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-167
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-165 TO WS-WORK-AREA-172
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-168
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-171
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-173
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-178
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2400-CHECK-DUPLICATES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-183
               INSPECT WS-WORK-AREA-185
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-187
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-185 TO WS-WORK-AREA-192
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2500-VALIDATE-PROVIDER.
      *-----------------------------------------------
      * Validate provider is in-network and credentialed
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-280
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-283
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-285
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-290
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2500-VALIDATE-PROVIDER: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-295
               INSPECT WS-WORK-AREA-297
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-299
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-297 TO WS-WORK-AREA-304
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-300
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-303
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-305
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-310
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2500-VALIDATE-PROVIDER: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-315
               INSPECT WS-WORK-AREA-317
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-319
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-317 TO WS-WORK-AREA-324
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-320
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-323
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-325
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-330
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2500-VALIDATE-PROVIDER: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-335
               INSPECT WS-WORK-AREA-337
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-339
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-337 TO WS-WORK-AREA-344
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-340
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-343
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-345
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-350
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2500-VALIDATE-PROVIDER: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-355
               INSPECT WS-WORK-AREA-357
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-359
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-357 TO WS-WORK-AREA-364
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-360
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-363
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-365
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-370
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2500-VALIDATE-PROVIDER: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-375
               INSPECT WS-WORK-AREA-377
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-379
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-377 TO WS-WORK-AREA-384
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-380
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-383
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-385
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-390
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2500-VALIDATE-PROVIDER: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-395
               INSPECT WS-WORK-AREA-397
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-399
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-397 TO WS-WORK-AREA-404
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2600-CHECK-TIMELY-FILING.
      *-----------------------------------------------
      * Verify claim was filed within allowed timeframe
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-312
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-315
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-317
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-322
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2600-CHECK-TIMELY-FILING: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-327
               INSPECT WS-WORK-AREA-329
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-331
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-329 TO WS-WORK-AREA-336
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-332
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-335
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-337
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-342
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2600-CHECK-TIMELY-FILING: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-347
               INSPECT WS-WORK-AREA-349
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-351
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-349 TO WS-WORK-AREA-356
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-352
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-355
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-357
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-362
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2600-CHECK-TIMELY-FILING: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-367
               INSPECT WS-WORK-AREA-369
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-371
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-369 TO WS-WORK-AREA-376
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-372
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-375
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-377
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-382
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2600-CHECK-TIMELY-FILING: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-387
               INSPECT WS-WORK-AREA-389
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-391
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-389 TO WS-WORK-AREA-396
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-392
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-395
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-397
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-402
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2600-CHECK-TIMELY-FILING: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-407
               INSPECT WS-WORK-AREA-409
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-411
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-409 TO WS-WORK-AREA-416
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-412
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-415
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-417
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-422
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2600-CHECK-TIMELY-FILING: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-427
               INSPECT WS-WORK-AREA-429
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-431
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-429 TO WS-WORK-AREA-436
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2700-CHECK-PRE-AUTH.
      *-----------------------------------------------
      * Verify pre-authorization if required by plan
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-346
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-349
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-351
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-356
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2700-CHECK-PRE-AUTH: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-361
               INSPECT WS-WORK-AREA-363
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-365
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-363 TO WS-WORK-AREA-370
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-366
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-369
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-371
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-376
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2700-CHECK-PRE-AUTH: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-381
               INSPECT WS-WORK-AREA-383
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-385
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-383 TO WS-WORK-AREA-390
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-386
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-389
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-391
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-396
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2700-CHECK-PRE-AUTH: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-401
               INSPECT WS-WORK-AREA-403
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-405
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-403 TO WS-WORK-AREA-410
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-406
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-409
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-411
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-416
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2700-CHECK-PRE-AUTH: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-421
               INSPECT WS-WORK-AREA-423
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-425
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-423 TO WS-WORK-AREA-430
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-426
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-429
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-431
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-436
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2700-CHECK-PRE-AUTH: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-441
               INSPECT WS-WORK-AREA-443
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-445
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-443 TO WS-WORK-AREA-450
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-446
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-449
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-451
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-456
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2700-CHECK-PRE-AUTH: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-461
               INSPECT WS-WORK-AREA-463
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-465
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-463 TO WS-WORK-AREA-470
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2800-RUN-EDIT-RULES.
      *-----------------------------------------------
      * Execute all applicable claim edit rules
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-478
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-481
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-483
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-488
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2800-RUN-EDIT-RULES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-493
               INSPECT WS-WORK-AREA-495
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-497
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-495 TO WS-WORK-AREA-002
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-498
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-001
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-003
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-008
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2800-RUN-EDIT-RULES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-013
               INSPECT WS-WORK-AREA-015
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-017
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-015 TO WS-WORK-AREA-022
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-018
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-021
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-023
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-028
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2800-RUN-EDIT-RULES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-033
               INSPECT WS-WORK-AREA-035
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-037
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-035 TO WS-WORK-AREA-042
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-038
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-041
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-043
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-048
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2800-RUN-EDIT-RULES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-053
               INSPECT WS-WORK-AREA-055
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-057
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-055 TO WS-WORK-AREA-062
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-058
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-061
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-063
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-068
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2800-RUN-EDIT-RULES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-073
               INSPECT WS-WORK-AREA-075
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-077
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-075 TO WS-WORK-AREA-082
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-078
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-081
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-083
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-088
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2800-RUN-EDIT-RULES: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-093
               INSPECT WS-WORK-AREA-095
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-097
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-095 TO WS-WORK-AREA-102
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2810-APPLY-EDIT-RULE.
      *-----------------------------------------------
      * Apply a single edit rule to the claim
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-375
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-378
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-380
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-385
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2810-APPLY-EDIT-RULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-390
               INSPECT WS-WORK-AREA-392
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-394
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-392 TO WS-WORK-AREA-399
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-395
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-398
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-400
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-405
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2810-APPLY-EDIT-RULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-410
               INSPECT WS-WORK-AREA-412
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-414
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-412 TO WS-WORK-AREA-419
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-415
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-418
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-420
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-425
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2810-APPLY-EDIT-RULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-430
               INSPECT WS-WORK-AREA-432
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-434
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-432 TO WS-WORK-AREA-439
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-435
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-438
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-440
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-445
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2810-APPLY-EDIT-RULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-450
               INSPECT WS-WORK-AREA-452
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-454
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-452 TO WS-WORK-AREA-459
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-455
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-458
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-460
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-465
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2810-APPLY-EDIT-RULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-470
               INSPECT WS-WORK-AREA-472
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-474
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-472 TO WS-WORK-AREA-479
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-475
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-478
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-480
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-485
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2810-APPLY-EDIT-RULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-490
               INSPECT WS-WORK-AREA-492
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-494
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-492 TO WS-WORK-AREA-499
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2820-CHECK-DIAGNOSIS-EDIT.
      *-----------------------------------------------
      * Validate diagnosis code combinations
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-014
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-017
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-019
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-024
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2820-CHECK-DIAGNOSIS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-029
               INSPECT WS-WORK-AREA-031
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-033
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-031 TO WS-WORK-AREA-038
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-034
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-037
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-039
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-044
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2820-CHECK-DIAGNOSIS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-049
               INSPECT WS-WORK-AREA-051
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-053
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-051 TO WS-WORK-AREA-058
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-054
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-057
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-059
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-064
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2820-CHECK-DIAGNOSIS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-069
               INSPECT WS-WORK-AREA-071
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-073
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-071 TO WS-WORK-AREA-078
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-074
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-077
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-079
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-084
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2820-CHECK-DIAGNOSIS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-089
               INSPECT WS-WORK-AREA-091
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-093
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-091 TO WS-WORK-AREA-098
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-094
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-097
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-099
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-104
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2820-CHECK-DIAGNOSIS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-109
               INSPECT WS-WORK-AREA-111
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-113
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-111 TO WS-WORK-AREA-118
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-114
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-117
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-119
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-124
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2820-CHECK-DIAGNOSIS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-129
               INSPECT WS-WORK-AREA-131
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-133
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-131 TO WS-WORK-AREA-138
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2830-CHECK-PROCEDURE-EDIT.
      *-----------------------------------------------
      * Validate procedure code requirements
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-035
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-038
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-040
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-045
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2830-CHECK-PROCEDURE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-050
               INSPECT WS-WORK-AREA-052
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-054
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-052 TO WS-WORK-AREA-059
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-055
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-058
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-060
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-065
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2830-CHECK-PROCEDURE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-070
               INSPECT WS-WORK-AREA-072
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-074
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-072 TO WS-WORK-AREA-079
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-075
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-078
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-080
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-085
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2830-CHECK-PROCEDURE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-090
               INSPECT WS-WORK-AREA-092
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-094
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-092 TO WS-WORK-AREA-099
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-095
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-098
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-100
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-105
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2830-CHECK-PROCEDURE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-110
               INSPECT WS-WORK-AREA-112
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-114
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-112 TO WS-WORK-AREA-119
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-115
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-118
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-120
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-125
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2830-CHECK-PROCEDURE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-130
               INSPECT WS-WORK-AREA-132
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-134
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-132 TO WS-WORK-AREA-139
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-135
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-138
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-140
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-145
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2830-CHECK-PROCEDURE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-150
               INSPECT WS-WORK-AREA-152
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-154
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-152 TO WS-WORK-AREA-159
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2840-CHECK-MODIFIER-EDIT.
      *-----------------------------------------------
      * Validate procedure modifier combinations
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-206
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-209
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-211
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-216
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2840-CHECK-MODIFIER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-221
               INSPECT WS-WORK-AREA-223
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-225
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-223 TO WS-WORK-AREA-230
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-226
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-229
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-231
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-236
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2840-CHECK-MODIFIER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-241
               INSPECT WS-WORK-AREA-243
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-245
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-243 TO WS-WORK-AREA-250
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-246
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-249
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-251
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-256
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2840-CHECK-MODIFIER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-261
               INSPECT WS-WORK-AREA-263
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-265
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-263 TO WS-WORK-AREA-270
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-266
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-269
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-271
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-276
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2840-CHECK-MODIFIER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-281
               INSPECT WS-WORK-AREA-283
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-285
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-283 TO WS-WORK-AREA-290
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-286
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-289
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-291
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-296
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2840-CHECK-MODIFIER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-301
               INSPECT WS-WORK-AREA-303
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-305
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-303 TO WS-WORK-AREA-310
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-306
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-309
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-311
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-316
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2840-CHECK-MODIFIER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-321
               INSPECT WS-WORK-AREA-323
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-325
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-323 TO WS-WORK-AREA-330
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2850-CHECK-PLACE-OF-SVC.
      *-----------------------------------------------
      * Validate place of service for procedure
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-002
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-005
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-007
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-012
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2850-CHECK-PLACE-OF-SVC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-017
               INSPECT WS-WORK-AREA-019
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-021
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-019 TO WS-WORK-AREA-026
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-022
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-025
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-027
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-032
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2850-CHECK-PLACE-OF-SVC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-037
               INSPECT WS-WORK-AREA-039
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-041
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-039 TO WS-WORK-AREA-046
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-042
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-045
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-047
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-052
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2850-CHECK-PLACE-OF-SVC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-057
               INSPECT WS-WORK-AREA-059
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-061
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-059 TO WS-WORK-AREA-066
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-062
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-065
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-067
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-072
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2850-CHECK-PLACE-OF-SVC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-077
               INSPECT WS-WORK-AREA-079
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-081
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-079 TO WS-WORK-AREA-086
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-082
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-085
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-087
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-092
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2850-CHECK-PLACE-OF-SVC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-097
               INSPECT WS-WORK-AREA-099
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-101
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-099 TO WS-WORK-AREA-106
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-102
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-105
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-107
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-112
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2850-CHECK-PLACE-OF-SVC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-117
               INSPECT WS-WORK-AREA-119
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-121
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-119 TO WS-WORK-AREA-126
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2860-CHECK-UNITS-EDIT.
      *-----------------------------------------------
      * Validate units of service limits
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-214
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-217
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-219
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-224
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2860-CHECK-UNITS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-229
               INSPECT WS-WORK-AREA-231
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-233
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-231 TO WS-WORK-AREA-238
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-234
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-237
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-239
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-244
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2860-CHECK-UNITS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-249
               INSPECT WS-WORK-AREA-251
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-253
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-251 TO WS-WORK-AREA-258
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-254
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-257
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-259
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-264
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2860-CHECK-UNITS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-269
               INSPECT WS-WORK-AREA-271
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-273
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-271 TO WS-WORK-AREA-278
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-274
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-277
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-279
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-284
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2860-CHECK-UNITS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-289
               INSPECT WS-WORK-AREA-291
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-293
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-291 TO WS-WORK-AREA-298
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-294
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-297
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-299
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-304
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2860-CHECK-UNITS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-309
               INSPECT WS-WORK-AREA-311
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-313
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-311 TO WS-WORK-AREA-318
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-314
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-317
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-319
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-324
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2860-CHECK-UNITS-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-329
               INSPECT WS-WORK-AREA-331
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-333
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-331 TO WS-WORK-AREA-338
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2870-CHECK-AGE-EDIT.
      *-----------------------------------------------
      * Validate patient age for procedure
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-398
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-401
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-403
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-408
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2870-CHECK-AGE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-413
               INSPECT WS-WORK-AREA-415
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-417
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-415 TO WS-WORK-AREA-422
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-418
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-421
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-423
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-428
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2870-CHECK-AGE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-433
               INSPECT WS-WORK-AREA-435
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-437
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-435 TO WS-WORK-AREA-442
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-438
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-441
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-443
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-448
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2870-CHECK-AGE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-453
               INSPECT WS-WORK-AREA-455
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-457
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-455 TO WS-WORK-AREA-462
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-458
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-461
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-463
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-468
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2870-CHECK-AGE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-473
               INSPECT WS-WORK-AREA-475
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-477
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-475 TO WS-WORK-AREA-482
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-478
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-481
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-483
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-488
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2870-CHECK-AGE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-493
               INSPECT WS-WORK-AREA-495
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-497
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-495 TO WS-WORK-AREA-002
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-498
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-001
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-003
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-008
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2870-CHECK-AGE-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-013
               INSPECT WS-WORK-AREA-015
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-017
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-015 TO WS-WORK-AREA-022
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2880-CHECK-GENDER-EDIT.
      *-----------------------------------------------
      * Validate patient gender for procedure
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-315
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-318
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-320
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-325
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2880-CHECK-GENDER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-330
               INSPECT WS-WORK-AREA-332
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-334
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-332 TO WS-WORK-AREA-339
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-335
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-338
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-340
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-345
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2880-CHECK-GENDER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-350
               INSPECT WS-WORK-AREA-352
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-354
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-352 TO WS-WORK-AREA-359
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-355
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-358
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-360
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-365
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2880-CHECK-GENDER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-370
               INSPECT WS-WORK-AREA-372
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-374
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-372 TO WS-WORK-AREA-379
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-375
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-378
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-380
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-385
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2880-CHECK-GENDER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-390
               INSPECT WS-WORK-AREA-392
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-394
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-392 TO WS-WORK-AREA-399
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-395
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-398
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-400
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-405
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2880-CHECK-GENDER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-410
               INSPECT WS-WORK-AREA-412
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-414
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-412 TO WS-WORK-AREA-419
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-415
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-418
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-420
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-425
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2880-CHECK-GENDER-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-430
               INSPECT WS-WORK-AREA-432
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-434
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-432 TO WS-WORK-AREA-439
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       2890-CHECK-FREQ-EDIT.
      *-----------------------------------------------
      * Validate frequency limits for service
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-445
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-448
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-450
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-455
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2890-CHECK-FREQ-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-460
               INSPECT WS-WORK-AREA-462
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-464
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-462 TO WS-WORK-AREA-469
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-465
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-468
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-470
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-475
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2890-CHECK-FREQ-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-480
               INSPECT WS-WORK-AREA-482
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-484
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-482 TO WS-WORK-AREA-489
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-485
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-488
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-490
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-495
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2890-CHECK-FREQ-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-000
               INSPECT WS-WORK-AREA-002
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-004
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-002 TO WS-WORK-AREA-009
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-005
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-008
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-010
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-015
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2890-CHECK-FREQ-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-020
               INSPECT WS-WORK-AREA-022
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-024
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-022 TO WS-WORK-AREA-029
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-025
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-028
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-030
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-035
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2890-CHECK-FREQ-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-040
               INSPECT WS-WORK-AREA-042
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-044
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-042 TO WS-WORK-AREA-049
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-045
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-048
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-050
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-055
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 2890-CHECK-FREQ-EDIT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-060
               INSPECT WS-WORK-AREA-062
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-064
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-062 TO WS-WORK-AREA-069
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       3000-CALCULATE-PAYMENT.
      *-----------------------------------------------
      * Calculate allowed amount and member responsibility
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-284
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-287
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-289
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-294
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3000-CALCULATE-PAYMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-299
               INSPECT WS-WORK-AREA-301
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-303
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-301 TO WS-WORK-AREA-308
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-304
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-307
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-309
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-314
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3000-CALCULATE-PAYMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-319
               INSPECT WS-WORK-AREA-321
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-323
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-321 TO WS-WORK-AREA-328
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-324
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-327
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-329
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-334
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3000-CALCULATE-PAYMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-339
               INSPECT WS-WORK-AREA-341
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-343
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-341 TO WS-WORK-AREA-348
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-344
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-347
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-349
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-354
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3000-CALCULATE-PAYMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-359
               INSPECT WS-WORK-AREA-361
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-363
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-361 TO WS-WORK-AREA-368
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-364
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-367
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-369
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-374
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3000-CALCULATE-PAYMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-379
               INSPECT WS-WORK-AREA-381
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-383
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-381 TO WS-WORK-AREA-388
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-384
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-387
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-389
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-394
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3000-CALCULATE-PAYMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-399
               INSPECT WS-WORK-AREA-401
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-403
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-401 TO WS-WORK-AREA-408
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       3100-LOOKUP-FEE-SCHEDULE.
      *-----------------------------------------------
      * Find allowed amount from fee schedule
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-260
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-263
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-265
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-270
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3100-LOOKUP-FEE-SCHEDULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-275
               INSPECT WS-WORK-AREA-277
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-279
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-277 TO WS-WORK-AREA-284
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-280
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-283
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-285
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-290
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3100-LOOKUP-FEE-SCHEDULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-295
               INSPECT WS-WORK-AREA-297
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-299
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-297 TO WS-WORK-AREA-304
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-300
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-303
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-305
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-310
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3100-LOOKUP-FEE-SCHEDULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-315
               INSPECT WS-WORK-AREA-317
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-319
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-317 TO WS-WORK-AREA-324
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-320
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-323
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-325
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-330
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3100-LOOKUP-FEE-SCHEDULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-335
               INSPECT WS-WORK-AREA-337
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-339
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-337 TO WS-WORK-AREA-344
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-340
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-343
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-345
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-350
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3100-LOOKUP-FEE-SCHEDULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-355
               INSPECT WS-WORK-AREA-357
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-359
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-357 TO WS-WORK-AREA-364
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-360
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-363
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-365
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-370
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3100-LOOKUP-FEE-SCHEDULE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-375
               INSPECT WS-WORK-AREA-377
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-379
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-377 TO WS-WORK-AREA-384
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       3200-APPLY-DEDUCTIBLE.
      *-----------------------------------------------
      * Apply remaining deductible to claim
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-222
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-225
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-227
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-232
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3200-APPLY-DEDUCTIBLE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-237
               INSPECT WS-WORK-AREA-239
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-241
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-239 TO WS-WORK-AREA-246
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-242
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-245
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-247
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-252
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3200-APPLY-DEDUCTIBLE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-257
               INSPECT WS-WORK-AREA-259
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-261
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-259 TO WS-WORK-AREA-266
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-262
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-265
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-267
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-272
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3200-APPLY-DEDUCTIBLE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-277
               INSPECT WS-WORK-AREA-279
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-281
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-279 TO WS-WORK-AREA-286
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-282
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-285
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-287
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-292
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3200-APPLY-DEDUCTIBLE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-297
               INSPECT WS-WORK-AREA-299
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-301
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-299 TO WS-WORK-AREA-306
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-302
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-305
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-307
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-312
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3200-APPLY-DEDUCTIBLE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-317
               INSPECT WS-WORK-AREA-319
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-321
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-319 TO WS-WORK-AREA-326
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-322
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-325
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-327
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-332
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3200-APPLY-DEDUCTIBLE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-337
               INSPECT WS-WORK-AREA-339
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-341
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-339 TO WS-WORK-AREA-346
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       3300-APPLY-COINSURANCE.
      *-----------------------------------------------
      * Calculate coinsurance split
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-155
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-158
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-160
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-165
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3300-APPLY-COINSURANCE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-170
               INSPECT WS-WORK-AREA-172
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-174
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-172 TO WS-WORK-AREA-179
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-175
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-178
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-180
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-185
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3300-APPLY-COINSURANCE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-190
               INSPECT WS-WORK-AREA-192
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-194
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-192 TO WS-WORK-AREA-199
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-195
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-198
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-200
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-205
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3300-APPLY-COINSURANCE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-210
               INSPECT WS-WORK-AREA-212
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-214
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-212 TO WS-WORK-AREA-219
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-215
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-218
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-220
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-225
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3300-APPLY-COINSURANCE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-230
               INSPECT WS-WORK-AREA-232
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-234
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-232 TO WS-WORK-AREA-239
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-235
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-238
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-240
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-245
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3300-APPLY-COINSURANCE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-250
               INSPECT WS-WORK-AREA-252
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-254
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-252 TO WS-WORK-AREA-259
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-255
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-258
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-260
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-265
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3300-APPLY-COINSURANCE: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-270
               INSPECT WS-WORK-AREA-272
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-274
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-272 TO WS-WORK-AREA-279
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       3400-APPLY-COPAY.
      *-----------------------------------------------
      * Apply copay to office visit claims
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-204
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-207
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-209
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-214
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3400-APPLY-COPAY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-219
               INSPECT WS-WORK-AREA-221
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-223
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-221 TO WS-WORK-AREA-228
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-224
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-227
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-229
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-234
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3400-APPLY-COPAY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-239
               INSPECT WS-WORK-AREA-241
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-243
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-241 TO WS-WORK-AREA-248
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-244
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-247
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-249
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-254
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3400-APPLY-COPAY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-259
               INSPECT WS-WORK-AREA-261
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-263
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-261 TO WS-WORK-AREA-268
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-264
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-267
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-269
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-274
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3400-APPLY-COPAY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-279
               INSPECT WS-WORK-AREA-281
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-283
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-281 TO WS-WORK-AREA-288
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-284
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-287
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-289
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-294
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3400-APPLY-COPAY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-299
               INSPECT WS-WORK-AREA-301
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-303
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-301 TO WS-WORK-AREA-308
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-304
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-307
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-309
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-314
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3400-APPLY-COPAY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-319
               INSPECT WS-WORK-AREA-321
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-323
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-321 TO WS-WORK-AREA-328
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       3500-CHECK-OUT-OF-POCKET.
      *-----------------------------------------------
      * Check if OOP maximum has been reached
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-457
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-460
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-462
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-467
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3500-CHECK-OUT-OF-POCKET: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-472
               INSPECT WS-WORK-AREA-474
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-476
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-474 TO WS-WORK-AREA-481
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-477
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-480
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-482
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-487
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3500-CHECK-OUT-OF-POCKET: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-492
               INSPECT WS-WORK-AREA-494
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-496
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-494 TO WS-WORK-AREA-001
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-497
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-000
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-002
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-007
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3500-CHECK-OUT-OF-POCKET: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-012
               INSPECT WS-WORK-AREA-014
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-016
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-014 TO WS-WORK-AREA-021
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-017
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-020
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-022
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-027
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3500-CHECK-OUT-OF-POCKET: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-032
               INSPECT WS-WORK-AREA-034
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-036
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-034 TO WS-WORK-AREA-041
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-037
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-040
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-042
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-047
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3500-CHECK-OUT-OF-POCKET: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-052
               INSPECT WS-WORK-AREA-054
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-056
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-054 TO WS-WORK-AREA-061
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-057
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-060
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-062
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-067
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3500-CHECK-OUT-OF-POCKET: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-072
               INSPECT WS-WORK-AREA-074
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-076
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-074 TO WS-WORK-AREA-081
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       3600-APPLY-COB.
      *-----------------------------------------------
      * Coordinate benefits with other insurance
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-228
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-231
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-233
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-238
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3600-APPLY-COB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-243
               INSPECT WS-WORK-AREA-245
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-247
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-245 TO WS-WORK-AREA-252
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-248
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-251
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-253
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-258
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3600-APPLY-COB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-263
               INSPECT WS-WORK-AREA-265
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-267
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-265 TO WS-WORK-AREA-272
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-268
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-271
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-273
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-278
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3600-APPLY-COB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-283
               INSPECT WS-WORK-AREA-285
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-287
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-285 TO WS-WORK-AREA-292
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-288
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-291
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-293
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-298
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3600-APPLY-COB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-303
               INSPECT WS-WORK-AREA-305
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-307
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-305 TO WS-WORK-AREA-312
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-308
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-311
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-313
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-318
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3600-APPLY-COB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-323
               INSPECT WS-WORK-AREA-325
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-327
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-325 TO WS-WORK-AREA-332
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-328
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-331
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-333
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-338
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3600-APPLY-COB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-343
               INSPECT WS-WORK-AREA-345
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-347
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-345 TO WS-WORK-AREA-352
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       3700-CALCULATE-INTEREST.
      *-----------------------------------------------
      * Calculate interest on delayed payments
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-019
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-022
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-024
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-029
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3700-CALCULATE-INTEREST: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-034
               INSPECT WS-WORK-AREA-036
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-038
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-036 TO WS-WORK-AREA-043
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-039
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-042
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-044
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-049
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3700-CALCULATE-INTEREST: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-054
               INSPECT WS-WORK-AREA-056
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-058
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-056 TO WS-WORK-AREA-063
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-059
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-062
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-064
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-069
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3700-CALCULATE-INTEREST: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-074
               INSPECT WS-WORK-AREA-076
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-078
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-076 TO WS-WORK-AREA-083
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-079
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-082
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-084
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-089
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3700-CALCULATE-INTEREST: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-094
               INSPECT WS-WORK-AREA-096
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-098
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-096 TO WS-WORK-AREA-103
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-099
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-102
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-104
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-109
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3700-CALCULATE-INTEREST: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-114
               INSPECT WS-WORK-AREA-116
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-118
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-116 TO WS-WORK-AREA-123
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-119
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-122
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-124
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-129
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3700-CALCULATE-INTEREST: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-134
               INSPECT WS-WORK-AREA-136
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-138
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-136 TO WS-WORK-AREA-143
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       3800-APPLY-WITHHOLD.
      *-----------------------------------------------
      * Apply provider withhold percentage
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-262
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-265
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-267
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-272
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3800-APPLY-WITHHOLD: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-277
               INSPECT WS-WORK-AREA-279
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-281
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-279 TO WS-WORK-AREA-286
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-282
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-285
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-287
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-292
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3800-APPLY-WITHHOLD: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-297
               INSPECT WS-WORK-AREA-299
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-301
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-299 TO WS-WORK-AREA-306
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-302
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-305
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-307
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-312
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3800-APPLY-WITHHOLD: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-317
               INSPECT WS-WORK-AREA-319
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-321
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-319 TO WS-WORK-AREA-326
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-322
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-325
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-327
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-332
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3800-APPLY-WITHHOLD: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-337
               INSPECT WS-WORK-AREA-339
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-341
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-339 TO WS-WORK-AREA-346
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-342
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-345
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-347
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-352
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3800-APPLY-WITHHOLD: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-357
               INSPECT WS-WORK-AREA-359
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-361
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-359 TO WS-WORK-AREA-366
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-362
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-365
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-367
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-372
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3800-APPLY-WITHHOLD: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-377
               INSPECT WS-WORK-AREA-379
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-381
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-379 TO WS-WORK-AREA-386
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       3900-FINAL-PAYMENT-CALC.
      *-----------------------------------------------
      * Compute final payment after all adjustments
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-092
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-095
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-097
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-102
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3900-FINAL-PAYMENT-CALC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-107
               INSPECT WS-WORK-AREA-109
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-111
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-109 TO WS-WORK-AREA-116
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-112
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-115
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-117
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-122
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3900-FINAL-PAYMENT-CALC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-127
               INSPECT WS-WORK-AREA-129
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-131
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-129 TO WS-WORK-AREA-136
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-132
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-135
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-137
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-142
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3900-FINAL-PAYMENT-CALC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-147
               INSPECT WS-WORK-AREA-149
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-151
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-149 TO WS-WORK-AREA-156
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-152
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-155
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-157
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-162
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3900-FINAL-PAYMENT-CALC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-167
               INSPECT WS-WORK-AREA-169
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-171
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-169 TO WS-WORK-AREA-176
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-172
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-175
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-177
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-182
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3900-FINAL-PAYMENT-CALC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-187
               INSPECT WS-WORK-AREA-189
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-191
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-189 TO WS-WORK-AREA-196
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-192
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-195
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-197
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-202
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 3900-FINAL-PAYMENT-CALC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-207
               INSPECT WS-WORK-AREA-209
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-211
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-209 TO WS-WORK-AREA-216
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       4000-WRITE-APPROVED-CLAIM.
      *-----------------------------------------------
      * Write approved claim to output file
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-162
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-165
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-167
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-172
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4000-WRITE-APPROVED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-177
               INSPECT WS-WORK-AREA-179
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-181
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-179 TO WS-WORK-AREA-186
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-182
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-185
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-187
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-192
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4000-WRITE-APPROVED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-197
               INSPECT WS-WORK-AREA-199
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-201
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-199 TO WS-WORK-AREA-206
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-202
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-205
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-207
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-212
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4000-WRITE-APPROVED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-217
               INSPECT WS-WORK-AREA-219
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-221
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-219 TO WS-WORK-AREA-226
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-222
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-225
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-227
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-232
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4000-WRITE-APPROVED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-237
               INSPECT WS-WORK-AREA-239
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-241
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-239 TO WS-WORK-AREA-246
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-242
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-245
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-247
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-252
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4000-WRITE-APPROVED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-257
               INSPECT WS-WORK-AREA-259
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-261
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-259 TO WS-WORK-AREA-266
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-262
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-265
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-267
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-272
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4000-WRITE-APPROVED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-277
               INSPECT WS-WORK-AREA-279
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-281
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-279 TO WS-WORK-AREA-286
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       4100-FORMAT-APPROVED-REC.
      *-----------------------------------------------
      * Format the approved claim record
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-312
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-315
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-317
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-322
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4100-FORMAT-APPROVED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-327
               INSPECT WS-WORK-AREA-329
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-331
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-329 TO WS-WORK-AREA-336
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-332
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-335
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-337
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-342
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4100-FORMAT-APPROVED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-347
               INSPECT WS-WORK-AREA-349
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-351
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-349 TO WS-WORK-AREA-356
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-352
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-355
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-357
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-362
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4100-FORMAT-APPROVED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-367
               INSPECT WS-WORK-AREA-369
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-371
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-369 TO WS-WORK-AREA-376
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-372
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-375
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-377
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-382
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4100-FORMAT-APPROVED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-387
               INSPECT WS-WORK-AREA-389
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-391
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-389 TO WS-WORK-AREA-396
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-392
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-395
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-397
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-402
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4100-FORMAT-APPROVED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-407
               INSPECT WS-WORK-AREA-409
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-411
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-409 TO WS-WORK-AREA-416
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-412
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-415
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-417
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-422
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4100-FORMAT-APPROVED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-427
               INSPECT WS-WORK-AREA-429
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-431
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-429 TO WS-WORK-AREA-436
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       4200-UPDATE-ACCUMULATORS.
      *-----------------------------------------------
      * Update running totals for approved claims
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-286
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-289
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-291
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-296
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4200-UPDATE-ACCUMULATORS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-301
               INSPECT WS-WORK-AREA-303
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-305
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-303 TO WS-WORK-AREA-310
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-306
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-309
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-311
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-316
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4200-UPDATE-ACCUMULATORS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-321
               INSPECT WS-WORK-AREA-323
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-325
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-323 TO WS-WORK-AREA-330
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-326
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-329
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-331
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-336
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4200-UPDATE-ACCUMULATORS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-341
               INSPECT WS-WORK-AREA-343
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-345
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-343 TO WS-WORK-AREA-350
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-346
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-349
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-351
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-356
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4200-UPDATE-ACCUMULATORS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-361
               INSPECT WS-WORK-AREA-363
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-365
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-363 TO WS-WORK-AREA-370
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-366
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-369
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-371
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-376
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4200-UPDATE-ACCUMULATORS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-381
               INSPECT WS-WORK-AREA-383
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-385
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-383 TO WS-WORK-AREA-390
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-386
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-389
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-391
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-396
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4200-UPDATE-ACCUMULATORS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-401
               INSPECT WS-WORK-AREA-403
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-405
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-403 TO WS-WORK-AREA-410
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       4300-UPDATE-POLICY-DB.
      *-----------------------------------------------
      * Update policy deductible and OOP in DB2
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-282
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-285
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-287
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-292
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4300-UPDATE-POLICY-DB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-297
               INSPECT WS-WORK-AREA-299
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-301
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-299 TO WS-WORK-AREA-306
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-302
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-305
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-307
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-312
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4300-UPDATE-POLICY-DB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-317
               INSPECT WS-WORK-AREA-319
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-321
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-319 TO WS-WORK-AREA-326
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-322
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-325
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-327
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-332
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4300-UPDATE-POLICY-DB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-337
               INSPECT WS-WORK-AREA-339
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-341
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-339 TO WS-WORK-AREA-346
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-342
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-345
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-347
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-352
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4300-UPDATE-POLICY-DB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-357
               INSPECT WS-WORK-AREA-359
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-361
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-359 TO WS-WORK-AREA-366
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-362
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-365
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-367
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-372
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4300-UPDATE-POLICY-DB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-377
               INSPECT WS-WORK-AREA-379
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-381
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-379 TO WS-WORK-AREA-386
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-382
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-385
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-387
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-392
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 4300-UPDATE-POLICY-DB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-397
               INSPECT WS-WORK-AREA-399
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-401
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-399 TO WS-WORK-AREA-406
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       5000-WRITE-DENIED-CLAIM.
      *-----------------------------------------------
      * Write denied claim with reject reasons
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-277
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-280
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-282
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-287
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5000-WRITE-DENIED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-292
               INSPECT WS-WORK-AREA-294
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-296
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-294 TO WS-WORK-AREA-301
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-297
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-300
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-302
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-307
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5000-WRITE-DENIED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-312
               INSPECT WS-WORK-AREA-314
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-316
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-314 TO WS-WORK-AREA-321
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-317
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-320
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-322
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-327
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5000-WRITE-DENIED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-332
               INSPECT WS-WORK-AREA-334
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-336
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-334 TO WS-WORK-AREA-341
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-337
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-340
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-342
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-347
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5000-WRITE-DENIED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-352
               INSPECT WS-WORK-AREA-354
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-356
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-354 TO WS-WORK-AREA-361
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-357
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-360
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-362
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-367
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5000-WRITE-DENIED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-372
               INSPECT WS-WORK-AREA-374
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-376
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-374 TO WS-WORK-AREA-381
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-377
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-380
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-382
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-387
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5000-WRITE-DENIED-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-392
               INSPECT WS-WORK-AREA-394
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-396
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-394 TO WS-WORK-AREA-401
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       5100-FORMAT-DENIED-REC.
      *-----------------------------------------------
      * Format the denied claim record
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-088
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-091
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-093
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-098
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5100-FORMAT-DENIED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-103
               INSPECT WS-WORK-AREA-105
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-107
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-105 TO WS-WORK-AREA-112
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-108
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-111
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-113
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-118
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5100-FORMAT-DENIED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-123
               INSPECT WS-WORK-AREA-125
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-127
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-125 TO WS-WORK-AREA-132
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-128
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-131
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-133
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-138
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5100-FORMAT-DENIED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-143
               INSPECT WS-WORK-AREA-145
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-147
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-145 TO WS-WORK-AREA-152
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-148
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-151
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-153
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-158
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5100-FORMAT-DENIED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-163
               INSPECT WS-WORK-AREA-165
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-167
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-165 TO WS-WORK-AREA-172
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-168
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-171
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-173
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-178
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5100-FORMAT-DENIED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-183
               INSPECT WS-WORK-AREA-185
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-187
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-185 TO WS-WORK-AREA-192
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-188
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-191
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-193
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-198
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5100-FORMAT-DENIED-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-203
               INSPECT WS-WORK-AREA-205
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-207
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-205 TO WS-WORK-AREA-212
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       5200-GENERATE-EOB.
      *-----------------------------------------------
      * Generate Explanation of Benefits data
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-147
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-150
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-152
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-157
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5200-GENERATE-EOB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-162
               INSPECT WS-WORK-AREA-164
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-166
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-164 TO WS-WORK-AREA-171
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-167
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-170
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-172
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-177
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5200-GENERATE-EOB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-182
               INSPECT WS-WORK-AREA-184
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-186
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-184 TO WS-WORK-AREA-191
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-187
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-190
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-192
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-197
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5200-GENERATE-EOB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-202
               INSPECT WS-WORK-AREA-204
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-206
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-204 TO WS-WORK-AREA-211
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-207
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-210
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-212
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-217
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5200-GENERATE-EOB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-222
               INSPECT WS-WORK-AREA-224
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-226
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-224 TO WS-WORK-AREA-231
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-227
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-230
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-232
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-237
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5200-GENERATE-EOB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-242
               INSPECT WS-WORK-AREA-244
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-246
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-244 TO WS-WORK-AREA-251
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-247
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-250
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-252
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-257
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5200-GENERATE-EOB: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-262
               INSPECT WS-WORK-AREA-264
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-266
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-264 TO WS-WORK-AREA-271
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       5300-LOG-DENIAL-REASON.
      *-----------------------------------------------
      * Log denial reason for reporting
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-377
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-380
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-382
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-387
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5300-LOG-DENIAL-REASON: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-392
               INSPECT WS-WORK-AREA-394
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-396
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-394 TO WS-WORK-AREA-401
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-397
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-400
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-402
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-407
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5300-LOG-DENIAL-REASON: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-412
               INSPECT WS-WORK-AREA-414
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-416
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-414 TO WS-WORK-AREA-421
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-417
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-420
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-422
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-427
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5300-LOG-DENIAL-REASON: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-432
               INSPECT WS-WORK-AREA-434
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-436
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-434 TO WS-WORK-AREA-441
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-437
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-440
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-442
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-447
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5300-LOG-DENIAL-REASON: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-452
               INSPECT WS-WORK-AREA-454
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-456
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-454 TO WS-WORK-AREA-461
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-457
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-460
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-462
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-467
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5300-LOG-DENIAL-REASON: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-472
               INSPECT WS-WORK-AREA-474
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-476
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-474 TO WS-WORK-AREA-481
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-477
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-480
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-482
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-487
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 5300-LOG-DENIAL-REASON: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-492
               INSPECT WS-WORK-AREA-494
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-496
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-494 TO WS-WORK-AREA-001
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       6000-WRITE-AUDIT-TRAIL.
      *-----------------------------------------------
      * Write audit trail record for the claim
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-228
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-231
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-233
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-238
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6000-WRITE-AUDIT-TRAIL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-243
               INSPECT WS-WORK-AREA-245
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-247
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-245 TO WS-WORK-AREA-252
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-248
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-251
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-253
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-258
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6000-WRITE-AUDIT-TRAIL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-263
               INSPECT WS-WORK-AREA-265
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-267
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-265 TO WS-WORK-AREA-272
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-268
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-271
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-273
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-278
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6000-WRITE-AUDIT-TRAIL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-283
               INSPECT WS-WORK-AREA-285
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-287
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-285 TO WS-WORK-AREA-292
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-288
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-291
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-293
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-298
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6000-WRITE-AUDIT-TRAIL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-303
               INSPECT WS-WORK-AREA-305
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-307
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-305 TO WS-WORK-AREA-312
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-308
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-311
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-313
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-318
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6000-WRITE-AUDIT-TRAIL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-323
               INSPECT WS-WORK-AREA-325
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-327
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-325 TO WS-WORK-AREA-332
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-328
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-331
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-333
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-338
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6000-WRITE-AUDIT-TRAIL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-343
               INSPECT WS-WORK-AREA-345
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-347
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-345 TO WS-WORK-AREA-352
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       6100-FORMAT-AUDIT-REC.
      *-----------------------------------------------
      * Format the audit trail record
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-224
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-227
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-229
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-234
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6100-FORMAT-AUDIT-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-239
               INSPECT WS-WORK-AREA-241
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-243
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-241 TO WS-WORK-AREA-248
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-244
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-247
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-249
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-254
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6100-FORMAT-AUDIT-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-259
               INSPECT WS-WORK-AREA-261
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-263
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-261 TO WS-WORK-AREA-268
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-264
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-267
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-269
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-274
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6100-FORMAT-AUDIT-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-279
               INSPECT WS-WORK-AREA-281
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-283
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-281 TO WS-WORK-AREA-288
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-284
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-287
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-289
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-294
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6100-FORMAT-AUDIT-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-299
               INSPECT WS-WORK-AREA-301
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-303
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-301 TO WS-WORK-AREA-308
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-304
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-307
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-309
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-314
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6100-FORMAT-AUDIT-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-319
               INSPECT WS-WORK-AREA-321
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-323
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-321 TO WS-WORK-AREA-328
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-324
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-327
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-329
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-334
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6100-FORMAT-AUDIT-REC: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-339
               INSPECT WS-WORK-AREA-341
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-343
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-341 TO WS-WORK-AREA-348
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       6200-WRITE-ERROR-REPORT.
      *-----------------------------------------------
      * Write to error report if applicable
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-351
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-354
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-356
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-361
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6200-WRITE-ERROR-REPORT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-366
               INSPECT WS-WORK-AREA-368
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-370
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-368 TO WS-WORK-AREA-375
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-371
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-374
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-376
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-381
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6200-WRITE-ERROR-REPORT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-386
               INSPECT WS-WORK-AREA-388
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-390
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-388 TO WS-WORK-AREA-395
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-391
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-394
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-396
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-401
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6200-WRITE-ERROR-REPORT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-406
               INSPECT WS-WORK-AREA-408
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-410
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-408 TO WS-WORK-AREA-415
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-411
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-414
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-416
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-421
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6200-WRITE-ERROR-REPORT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-426
               INSPECT WS-WORK-AREA-428
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-430
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-428 TO WS-WORK-AREA-435
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-431
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-434
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-436
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-441
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6200-WRITE-ERROR-REPORT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-446
               INSPECT WS-WORK-AREA-448
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-450
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-448 TO WS-WORK-AREA-455
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-451
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-454
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-456
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-461
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 6200-WRITE-ERROR-REPORT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-466
               INSPECT WS-WORK-AREA-468
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-470
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-468 TO WS-WORK-AREA-475
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       7000-PROCESS-ADJUSTMENT.
      *-----------------------------------------------
      * Process claim adjustment request
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-135
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-138
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-140
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-145
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7000-PROCESS-ADJUSTMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-150
               INSPECT WS-WORK-AREA-152
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-154
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-152 TO WS-WORK-AREA-159
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-155
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-158
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-160
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-165
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7000-PROCESS-ADJUSTMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-170
               INSPECT WS-WORK-AREA-172
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-174
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-172 TO WS-WORK-AREA-179
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-175
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-178
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-180
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-185
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7000-PROCESS-ADJUSTMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-190
               INSPECT WS-WORK-AREA-192
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-194
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-192 TO WS-WORK-AREA-199
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-195
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-198
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-200
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-205
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7000-PROCESS-ADJUSTMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-210
               INSPECT WS-WORK-AREA-212
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-214
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-212 TO WS-WORK-AREA-219
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-215
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-218
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-220
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-225
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7000-PROCESS-ADJUSTMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-230
               INSPECT WS-WORK-AREA-232
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-234
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-232 TO WS-WORK-AREA-239
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-235
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-238
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-240
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-245
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7000-PROCESS-ADJUSTMENT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-250
               INSPECT WS-WORK-AREA-252
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-254
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-252 TO WS-WORK-AREA-259
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       7100-VOID-ORIGINAL-CLAIM.
      *-----------------------------------------------
      * Void the original claim for reprocessing
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-079
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-082
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-084
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-089
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7100-VOID-ORIGINAL-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-094
               INSPECT WS-WORK-AREA-096
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-098
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-096 TO WS-WORK-AREA-103
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-099
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-102
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-104
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-109
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7100-VOID-ORIGINAL-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-114
               INSPECT WS-WORK-AREA-116
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-118
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-116 TO WS-WORK-AREA-123
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-119
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-122
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-124
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-129
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7100-VOID-ORIGINAL-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-134
               INSPECT WS-WORK-AREA-136
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-138
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-136 TO WS-WORK-AREA-143
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-139
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-142
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-144
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-149
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7100-VOID-ORIGINAL-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-154
               INSPECT WS-WORK-AREA-156
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-158
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-156 TO WS-WORK-AREA-163
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-159
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-162
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-164
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-169
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7100-VOID-ORIGINAL-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-174
               INSPECT WS-WORK-AREA-176
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-178
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-176 TO WS-WORK-AREA-183
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-179
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-182
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-184
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-189
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7100-VOID-ORIGINAL-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-194
               INSPECT WS-WORK-AREA-196
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-198
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-196 TO WS-WORK-AREA-203
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       7200-REPROCESS-CLAIM.
      *-----------------------------------------------
      * Reprocess claim with adjustments
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-297
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-300
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-302
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-307
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7200-REPROCESS-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-312
               INSPECT WS-WORK-AREA-314
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-316
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-314 TO WS-WORK-AREA-321
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-317
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-320
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-322
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-327
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7200-REPROCESS-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-332
               INSPECT WS-WORK-AREA-334
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-336
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-334 TO WS-WORK-AREA-341
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-337
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-340
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-342
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-347
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7200-REPROCESS-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-352
               INSPECT WS-WORK-AREA-354
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-356
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-354 TO WS-WORK-AREA-361
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-357
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-360
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-362
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-367
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7200-REPROCESS-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-372
               INSPECT WS-WORK-AREA-374
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-376
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-374 TO WS-WORK-AREA-381
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-377
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-380
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-382
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-387
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7200-REPROCESS-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-392
               INSPECT WS-WORK-AREA-394
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-396
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-394 TO WS-WORK-AREA-401
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-397
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-400
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-402
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-407
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7200-REPROCESS-CLAIM: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-412
               INSPECT WS-WORK-AREA-414
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-416
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-414 TO WS-WORK-AREA-421
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       7300-CALCULATE-REFUND.
      *-----------------------------------------------
      * Calculate refund for overpayment
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-487
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-490
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-492
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-497
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7300-CALCULATE-REFUND: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-002
               INSPECT WS-WORK-AREA-004
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-006
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-004 TO WS-WORK-AREA-011
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-007
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-010
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-012
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-017
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7300-CALCULATE-REFUND: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-022
               INSPECT WS-WORK-AREA-024
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-026
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-024 TO WS-WORK-AREA-031
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-027
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-030
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-032
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-037
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7300-CALCULATE-REFUND: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-042
               INSPECT WS-WORK-AREA-044
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-046
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-044 TO WS-WORK-AREA-051
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-047
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-050
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-052
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-057
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7300-CALCULATE-REFUND: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-062
               INSPECT WS-WORK-AREA-064
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-066
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-064 TO WS-WORK-AREA-071
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-067
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-070
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-072
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-077
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7300-CALCULATE-REFUND: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-082
               INSPECT WS-WORK-AREA-084
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-086
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-084 TO WS-WORK-AREA-091
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-087
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-090
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-092
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-097
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7300-CALCULATE-REFUND: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-102
               INSPECT WS-WORK-AREA-104
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-106
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-104 TO WS-WORK-AREA-111
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       7400-PROCESS-APPEAL.
      *-----------------------------------------------
      * Process appeal of denied claim
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-198
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-201
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-203
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-208
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7400-PROCESS-APPEAL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-213
               INSPECT WS-WORK-AREA-215
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-217
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-215 TO WS-WORK-AREA-222
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-218
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-221
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-223
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-228
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7400-PROCESS-APPEAL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-233
               INSPECT WS-WORK-AREA-235
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-237
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-235 TO WS-WORK-AREA-242
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-238
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-241
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-243
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-248
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7400-PROCESS-APPEAL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-253
               INSPECT WS-WORK-AREA-255
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-257
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-255 TO WS-WORK-AREA-262
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-258
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-261
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-263
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-268
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7400-PROCESS-APPEAL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-273
               INSPECT WS-WORK-AREA-275
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-277
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-275 TO WS-WORK-AREA-282
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-278
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-281
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-283
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-288
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7400-PROCESS-APPEAL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-293
               INSPECT WS-WORK-AREA-295
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-297
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-295 TO WS-WORK-AREA-302
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-298
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-301
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-303
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-308
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7400-PROCESS-APPEAL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-313
               INSPECT WS-WORK-AREA-315
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-317
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-315 TO WS-WORK-AREA-322
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       7500-REVIEW-APPEAL-DOCS.
      *-----------------------------------------------
      * Review supporting documentation for appeal
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-364
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-367
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-369
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-374
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7500-REVIEW-APPEAL-DOCS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-379
               INSPECT WS-WORK-AREA-381
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-383
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-381 TO WS-WORK-AREA-388
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-384
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-387
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-389
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-394
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7500-REVIEW-APPEAL-DOCS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-399
               INSPECT WS-WORK-AREA-401
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-403
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-401 TO WS-WORK-AREA-408
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-404
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-407
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-409
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-414
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7500-REVIEW-APPEAL-DOCS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-419
               INSPECT WS-WORK-AREA-421
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-423
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-421 TO WS-WORK-AREA-428
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-424
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-427
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-429
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-434
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7500-REVIEW-APPEAL-DOCS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-439
               INSPECT WS-WORK-AREA-441
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-443
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-441 TO WS-WORK-AREA-448
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-444
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-447
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-449
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-454
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7500-REVIEW-APPEAL-DOCS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-459
               INSPECT WS-WORK-AREA-461
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-463
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-461 TO WS-WORK-AREA-468
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-464
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-467
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-469
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-474
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7500-REVIEW-APPEAL-DOCS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-479
               INSPECT WS-WORK-AREA-481
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-483
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-481 TO WS-WORK-AREA-488
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       7600-APPEAL-DECISION.
      *-----------------------------------------------
      * Make appeal decision based on review
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-270
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-273
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-275
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-280
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7600-APPEAL-DECISION: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-285
               INSPECT WS-WORK-AREA-287
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-289
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-287 TO WS-WORK-AREA-294
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-290
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-293
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-295
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-300
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7600-APPEAL-DECISION: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-305
               INSPECT WS-WORK-AREA-307
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-309
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-307 TO WS-WORK-AREA-314
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-310
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-313
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-315
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-320
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7600-APPEAL-DECISION: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-325
               INSPECT WS-WORK-AREA-327
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-329
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-327 TO WS-WORK-AREA-334
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-330
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-333
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-335
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-340
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7600-APPEAL-DECISION: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-345
               INSPECT WS-WORK-AREA-347
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-349
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-347 TO WS-WORK-AREA-354
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-350
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-353
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-355
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-360
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7600-APPEAL-DECISION: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-365
               INSPECT WS-WORK-AREA-367
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-369
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-367 TO WS-WORK-AREA-374
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-370
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-373
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-375
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-380
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 7600-APPEAL-DECISION: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-385
               INSPECT WS-WORK-AREA-387
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-389
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-387 TO WS-WORK-AREA-394
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       8000-BATCH-CONTROL.
      *-----------------------------------------------
      * Batch control processing
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-461
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-464
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-466
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-471
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8000-BATCH-CONTROL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-476
               INSPECT WS-WORK-AREA-478
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-480
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-478 TO WS-WORK-AREA-485
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-481
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-484
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-486
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-491
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8000-BATCH-CONTROL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-496
               INSPECT WS-WORK-AREA-498
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-000
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-498 TO WS-WORK-AREA-005
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-001
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-004
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-006
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-011
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8000-BATCH-CONTROL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-016
               INSPECT WS-WORK-AREA-018
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-020
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-018 TO WS-WORK-AREA-025
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-021
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-024
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-026
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-031
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8000-BATCH-CONTROL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-036
               INSPECT WS-WORK-AREA-038
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-040
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-038 TO WS-WORK-AREA-045
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-041
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-044
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-046
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-051
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8000-BATCH-CONTROL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-056
               INSPECT WS-WORK-AREA-058
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-060
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-058 TO WS-WORK-AREA-065
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-061
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-064
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-066
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-071
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8000-BATCH-CONTROL: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-076
               INSPECT WS-WORK-AREA-078
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-080
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-078 TO WS-WORK-AREA-085
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       8100-VERIFY-BATCH-TOTALS.
      *-----------------------------------------------
      * Verify batch control totals
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-310
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-313
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-315
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-320
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8100-VERIFY-BATCH-TOTALS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-325
               INSPECT WS-WORK-AREA-327
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-329
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-327 TO WS-WORK-AREA-334
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-330
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-333
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-335
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-340
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8100-VERIFY-BATCH-TOTALS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-345
               INSPECT WS-WORK-AREA-347
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-349
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-347 TO WS-WORK-AREA-354
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-350
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-353
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-355
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-360
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8100-VERIFY-BATCH-TOTALS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-365
               INSPECT WS-WORK-AREA-367
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-369
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-367 TO WS-WORK-AREA-374
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-370
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-373
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-375
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-380
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8100-VERIFY-BATCH-TOTALS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-385
               INSPECT WS-WORK-AREA-387
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-389
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-387 TO WS-WORK-AREA-394
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-390
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-393
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-395
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-400
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8100-VERIFY-BATCH-TOTALS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-405
               INSPECT WS-WORK-AREA-407
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-409
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-407 TO WS-WORK-AREA-414
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-410
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-413
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-415
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-420
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8100-VERIFY-BATCH-TOTALS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-425
               INSPECT WS-WORK-AREA-427
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-429
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-427 TO WS-WORK-AREA-434
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       8200-RECONCILE-COUNTS.
      *-----------------------------------------------
      * Reconcile claim counts
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-178
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-181
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-183
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-188
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8200-RECONCILE-COUNTS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-193
               INSPECT WS-WORK-AREA-195
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-197
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-195 TO WS-WORK-AREA-202
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-198
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-201
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-203
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-208
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8200-RECONCILE-COUNTS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-213
               INSPECT WS-WORK-AREA-215
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-217
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-215 TO WS-WORK-AREA-222
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-218
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-221
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-223
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-228
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8200-RECONCILE-COUNTS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-233
               INSPECT WS-WORK-AREA-235
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-237
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-235 TO WS-WORK-AREA-242
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-238
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-241
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-243
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-248
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8200-RECONCILE-COUNTS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-253
               INSPECT WS-WORK-AREA-255
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-257
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-255 TO WS-WORK-AREA-262
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-258
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-261
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-263
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-268
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8200-RECONCILE-COUNTS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-273
               INSPECT WS-WORK-AREA-275
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-277
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-275 TO WS-WORK-AREA-282
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-278
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-281
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-283
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-288
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8200-RECONCILE-COUNTS: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-293
               INSPECT WS-WORK-AREA-295
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-297
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-295 TO WS-WORK-AREA-302
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       8300-GENERATE-BATCH-RPT.
      *-----------------------------------------------
      * Generate batch control report
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-256
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-259
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-261
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-266
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8300-GENERATE-BATCH-RPT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-271
               INSPECT WS-WORK-AREA-273
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-275
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-273 TO WS-WORK-AREA-280
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-276
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-279
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-281
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-286
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8300-GENERATE-BATCH-RPT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-291
               INSPECT WS-WORK-AREA-293
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-295
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-293 TO WS-WORK-AREA-300
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-296
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-299
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-301
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-306
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8300-GENERATE-BATCH-RPT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-311
               INSPECT WS-WORK-AREA-313
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-315
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-313 TO WS-WORK-AREA-320
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-316
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-319
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-321
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-326
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8300-GENERATE-BATCH-RPT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-331
               INSPECT WS-WORK-AREA-333
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-335
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-333 TO WS-WORK-AREA-340
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-336
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-339
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-341
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-346
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8300-GENERATE-BATCH-RPT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-351
               INSPECT WS-WORK-AREA-353
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-355
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-353 TO WS-WORK-AREA-360
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-356
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-359
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-361
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-366
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8300-GENERATE-BATCH-RPT: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-371
               INSPECT WS-WORK-AREA-373
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-375
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-373 TO WS-WORK-AREA-380
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       8400-CHECKPOINT-RESTART.
      *-----------------------------------------------
      * Save checkpoint for restartability
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-431
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-434
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-436
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-441
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8400-CHECKPOINT-RESTART: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-446
               INSPECT WS-WORK-AREA-448
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-450
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-448 TO WS-WORK-AREA-455
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-451
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-454
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-456
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-461
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8400-CHECKPOINT-RESTART: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-466
               INSPECT WS-WORK-AREA-468
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-470
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-468 TO WS-WORK-AREA-475
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-471
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-474
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-476
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-481
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8400-CHECKPOINT-RESTART: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-486
               INSPECT WS-WORK-AREA-488
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-490
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-488 TO WS-WORK-AREA-495
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-491
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-494
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-496
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-001
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8400-CHECKPOINT-RESTART: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-006
               INSPECT WS-WORK-AREA-008
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-010
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-008 TO WS-WORK-AREA-015
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-011
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-014
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-016
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-021
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8400-CHECKPOINT-RESTART: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-026
               INSPECT WS-WORK-AREA-028
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-030
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-028 TO WS-WORK-AREA-035
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-031
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-034
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-036
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-041
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8400-CHECKPOINT-RESTART: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-046
               INSPECT WS-WORK-AREA-048
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-050
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-048 TO WS-WORK-AREA-055
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       8500-RESTART-RECOVERY.
      *-----------------------------------------------
      * Recover from checkpoint after restart
      *-----------------------------------------------
      * Step 1 of processing
           MOVE SPACES TO WS-WORK-AREA-306
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-309
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-311
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-316
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8500-RESTART-RECOVERY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-321
               INSPECT WS-WORK-AREA-323
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-325
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 1'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-323 TO WS-WORK-AREA-330
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 2 of processing
           MOVE SPACES TO WS-WORK-AREA-326
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-329
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-331
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-336
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8500-RESTART-RECOVERY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-341
               INSPECT WS-WORK-AREA-343
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-345
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 2'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-343 TO WS-WORK-AREA-350
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 3 of processing
           MOVE SPACES TO WS-WORK-AREA-346
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-349
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-351
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-356
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8500-RESTART-RECOVERY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-361
               INSPECT WS-WORK-AREA-363
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-365
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 3'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-363 TO WS-WORK-AREA-370
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 4 of processing
           MOVE SPACES TO WS-WORK-AREA-366
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-369
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-371
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-376
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8500-RESTART-RECOVERY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-381
               INSPECT WS-WORK-AREA-383
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-385
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 4'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-383 TO WS-WORK-AREA-390
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 5 of processing
           MOVE SPACES TO WS-WORK-AREA-386
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-389
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-391
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-396
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8500-RESTART-RECOVERY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-401
               INSPECT WS-WORK-AREA-403
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-405
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 5'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-403 TO WS-WORK-AREA-410
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
      * Step 6 of processing
           MOVE SPACES TO WS-WORK-AREA-406
           IF WS-VALID-CLAIM-FLAG = 'Y'
               MOVE WS-CLAIM-NUMBER TO WS-WORK-AREA-409
               MOVE WS-MEMBER-ID TO WS-WORK-AREA-411
               COMPUTE WS-TOTAL-BILLED-AMT =
                   WS-TOTAL-BILLED-AMT + WS-BILLED-AMOUNT
               IF WS-BILLED-AMOUNT > 99999
                   SET REVIEW-FLAG-YES TO TRUE
                   DISPLAY 'HIGH DOLLAR CLAIM: '
                       WS-CLAIM-NUMBER
               END-IF
               EVALUATE WS-CLAIM-TYPE
                   WHEN 'PRO'
                       CONTINUE
                   WHEN 'INS'
                       CONTINUE
                   WHEN 'DME'
                       CONTINUE
                   WHEN OTHER
                       SET VALID-CLAIM-NO TO TRUE
               END-EVALUATE
               MOVE WS-SERVICE-DATE TO WS-WORK-AREA-416
               ADD 1 TO WS-BATCH-CLAIM-COUNT
               EXEC SQL
                   UPDATE CLAIM_HISTORY
                   SET PROCESS_DATE = CURRENT DATE,
                       STATUS_CODE = 'P',
                       BATCH_NUM = :WS-BATCH-SEQUENCE-NUM
                   WHERE CLAIM_NO = :WS-CLAIM-NUMBER
               END-EXEC
               IF SQLCODE NOT = 0
                   MOVE SQLCODE TO WS-SQLCODE-SAVE
                   STRING 'DB2 ERROR IN 8500-RESTART-RECOVERY: '
                       WS-SQLCODE-SAVE
                       DELIMITED BY SIZE
                       INTO WS-DB2-ERROR-MSG
                   PERFORM 9400-LOG-ERROR
               END-IF
               MOVE WS-PROVIDER-ID TO WS-WORK-AREA-421
               INSPECT WS-WORK-AREA-423
                   TALLYING WS-BATCH-CLAIM-COUNT
                   FOR ALL SPACES
               CALL 'CLMVALDT' USING
                   WS-CLAIM-RECORD
                   WS-POLICY-RECORD
                   WS-WORK-AREA-425
               DISPLAY 'PROCESSING: ' WS-CLAIM-NUMBER
                   ' STEP 6'
           ELSE
               ADD 1 TO WS-TOTAL-CLAIMS-ERROR
               PERFORM 6200-WRITE-ERROR-REPORT
           END-IF
           MOVE WS-WORK-AREA-423 TO WS-WORK-AREA-430
           IF WS-BATCH-CLAIM-COUNT > 1000
               PERFORM 8400-CHECKPOINT-RESTART
               MOVE ZEROS TO WS-BATCH-CLAIM-COUNT
           END-IF
           CONTINUE
           .
       9000-TERMINATION.
      *-----------------------------------------------
      * Close files and display summary statistics
      *-----------------------------------------------
           DISPLAY '========================================'
           DISPLAY 'CLAIMS PROCESSING SUMMARY'
           DISPLAY '========================================'
           DISPLAY 'TOTAL CLAIMS READ:     '
               WS-TOTAL-CLAIMS-READ
           DISPLAY 'TOTAL CLAIMS APPROVED: '
               WS-TOTAL-CLAIMS-APPROVED
           DISPLAY 'TOTAL CLAIMS DENIED:   '
               WS-TOTAL-CLAIMS-DENIED
           DISPLAY 'TOTAL CLAIMS PENDED:   '
               WS-TOTAL-CLAIMS-PENDED
           DISPLAY 'TOTAL CLAIMS ERRORS:   '
               WS-TOTAL-CLAIMS-ERROR
           DISPLAY '========================================'
           DISPLAY 'TOTAL BILLED AMOUNT:   '
               WS-TOTAL-BILLED-AMT
           DISPLAY 'TOTAL ALLOWED AMOUNT:  '
               WS-TOTAL-ALLOWED-AMT
           DISPLAY 'TOTAL PAID AMOUNT:     '
               WS-TOTAL-PAID-AMT
           DISPLAY '========================================'
           CLOSE CLAIM-INPUT-FILE
                 POLICY-MASTER-FILE
                 APPROVED-OUTPUT-FILE
                 DENIED-OUTPUT-FILE
                 AUDIT-TRAIL-FILE
                 ERROR-REPORT-FILE
           PERFORM 8300-GENERATE-BATCH-RPT.
       9400-LOG-ERROR.
           ADD 1 TO WS-TOTAL-CLAIMS-ERROR
           DISPLAY 'ERROR: ' WS-DB2-ERROR-MSG
           WRITE ERROR-REPORT-REC FROM WS-DB2-ERROR-MSG.
       9500-ABEND-HANDLER.
      *-----------------------------------------------
      * Abend handling - attempt graceful shutdown
      *-----------------------------------------------
           DISPLAY 'ABEND IN CLAIMS-PROCESS'
           DISPLAY 'SQLCODE: ' WS-SQLCODE-SAVE
           DISPLAY 'LAST CLAIM: ' WS-CLAIM-NUMBER
           PERFORM 8400-CHECKPOINT-RESTART
           CLOSE CLAIM-INPUT-FILE
                 POLICY-MASTER-FILE
                 APPROVED-OUTPUT-FILE
                 DENIED-OUTPUT-FILE
                 AUDIT-TRAIL-FILE
                 ERROR-REPORT-FILE
           CALL 'ILBOABN0' USING WS-SQLCODE-SAVE.