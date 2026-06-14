public with sharing class EnrollmentScoreCardController {
    @TestVisible
    private static Boolean bypassFlsForTests = false;

    @AuraEnabled(cacheable=true)
    public static EnrollmentScoreDTO getLatestScore(Id contactId) {
        if (contactId == null) {
            return null;
        }

        if (!bypassFlsForTests) {
            assertReadableAccess();
        }

        List<Enrollment_Score__c> scores = [
            SELECT Id, Score__c, Recommended_Action__c, Source_System__c, Scored_At__c
            FROM Enrollment_Score__c
            WHERE Contact__c = :contactId
            ORDER BY Scored_At__c DESC, CreatedDate DESC
            LIMIT 1
        ];

        if (scores.isEmpty()) {
            return null;
        }

        Enrollment_Score__c latestScore = scores[0];
        EnrollmentScoreDTO dto = new EnrollmentScoreDTO();
        dto.enrollmentScoreId = latestScore.Id;
        dto.score = latestScore.Score__c;
        dto.recommendedAction = latestScore.Recommended_Action__c;
        dto.sourceSystem = latestScore.Source_System__c;
        dto.scoredAt = latestScore.Scored_At__c;
        dto.priority = priorityForScore(latestScore.Score__c);
        return dto;
    }

    private static void assertReadableAccess() {
        if (!Schema.sObjectType.Enrollment_Score__c.isAccessible()
            || !Schema.sObjectType.Enrollment_Score__c.fields.Score__c.isAccessible()
            || !Schema.sObjectType.Enrollment_Score__c.fields.Recommended_Action__c.isAccessible()
            || !Schema.sObjectType.Enrollment_Score__c.fields.Source_System__c.isAccessible()
            || !Schema.sObjectType.Enrollment_Score__c.fields.Scored_At__c.isAccessible()
            || !Schema.sObjectType.Enrollment_Score__c.fields.Contact__c.isAccessible()) {
            throw new AuraHandledException('You do not have access to enrollment score details.');
        }
    }

    private static String priorityForScore(Decimal score) {
        if (score >= 75) {
            return 'Hot';
        }

        if (score >= 40) {
            return 'Warm';
        }

        return 'Cold';
    }

    public class EnrollmentScoreDTO {
        @AuraEnabled public Id enrollmentScoreId;
        @AuraEnabled public Decimal score;
        @AuraEnabled public String recommendedAction;
        @AuraEnabled public String sourceSystem;
        @AuraEnabled public Datetime scoredAt;
        @AuraEnabled public String priority;
    }
}
