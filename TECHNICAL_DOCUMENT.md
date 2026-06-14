# EDMO Enrollment Intelligence Integration - Technical Approach

## Overview
This solution receives Enrollment Readiness Scores from EDMO, stores them historically in Salesforce, updates Contact priority, and displays the latest score on the Contact record page through an LWC.

## Data Model
`Enrollment_Score__c` is used as a child history object for Contact. Each score stores the Contact lookup, score value, recommended action, source system, and scored timestamp. `Contact.Enrollment_Priority__c` stores the latest derived priority for quick visibility in record pages, list views, and reporting.

## REST Integration
`EnrollmentScoreRestResource` exposes `/services/apexrest/enrollment-scores/`. It accepts batched JSON payloads, looks up Contacts by email in bulk, creates score records for matched Contacts, and returns per-record success or error results without failing the entire batch.

## Trigger Design
`EnrollmentScoreTrigger` delegates to `EnrollmentScoreTriggerHandler`. The handler is bulkified, performs no SOQL or DML inside loops, and recalculates Contact priority using the latest `Scored_At__c` score so late-arriving older scores do not overwrite the current priority.

## LWC Design
`enrollmentScoreCard` is exposed for Contact record pages. It uses `@wire` with `EnrollmentScoreCardController.getLatestScore` to display the latest score, recommended action, source system, scored date, and a Hot/Warm/Cold visual status. It also handles no-data and error states gracefully.

## Security
All Apex classes use `with sharing`. The LWC controller performs explicit object and field accessibility checks before returning score data. `EDMO Enrollment Access` permission set provides the custom object and field permissions needed by counselors.

## Testing
`EnrollmentScoreIntegrationTest` covers REST success, missing Contact email, invalid score validation, 5+ record bulk processing, trigger priority updates, latest score precedence, LWC controller response, and empty-state behavior.

## Reviewer Testing Notes
For UI verification, open the Contact record for `Josh Davis` in the submitted Salesforce org. A sample `Enrollment_Score__c` record has been inserted for this Contact with score `85`, recommended action `Schedule Call`, source system `EDMO Bot v2`, and priority `Hot`.

Reviewer users should have the `EDMO Enrollment Access` permission set assigned so the LWC can read the custom score fields. The component is intended to be placed on the Contact Lightning Record Page.

