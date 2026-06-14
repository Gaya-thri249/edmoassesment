# EDMO Enrollment Intelligence Integration

This project implements an Apex REST endpoint at `/services/apexrest/enrollment-scores/` that accepts batched EDMO readiness scores and returns per-record success or error results.
`Enrollment_Score__c` stores score history against Contact, while `Contact.Enrollment_Priority__c` is denormalized for fast counselor visibility.
The `EnrollmentScoreTrigger` delegates to a handler and updates Contact priority in bulk, using the latest `Scored_At__c` score when multiple records exist.
`enrollmentScoreCard` is a Contact record-page LWC that displays the latest score, source, action, scored date, and a Hot/Warm/Cold badge.
`EnrollmentScoreCardController` uses `with sharing`, a cacheable `@AuraEnabled` method, and explicit FLS checks before returning a DTO to the LWC.
`EDMO Enrollment Access` grants the custom object and field permissions needed by counselors and the score card.
`EnrollmentScoreIntegrationTest` covers REST positive, missing-email, 5+ record bulk, validation, trigger priority, latest-score precedence, and controller empty/latest states.
