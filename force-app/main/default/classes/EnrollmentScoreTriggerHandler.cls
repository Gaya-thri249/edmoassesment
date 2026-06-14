public with sharing class EnrollmentScoreTriggerHandler {
    public static void afterInsert(List<Enrollment_Score__c> newScores) {
        Set<Id> contactIds = new Set<Id>();

        for (Enrollment_Score__c score : newScores) {
            if (score.Contact__c != null) {
                contactIds.add(score.Contact__c);
            }
        }

        if (contactIds.isEmpty()) {
            return;
        }

        Map<Id, Enrollment_Score__c> latestScoreByContactId = new Map<Id, Enrollment_Score__c>();
        for (Enrollment_Score__c score : [
            SELECT Contact__c, Score__c, Scored_At__c, CreatedDate
            FROM Enrollment_Score__c
            WHERE Contact__c IN :contactIds
            ORDER BY Contact__c, Scored_At__c DESC NULLS LAST, CreatedDate DESC
        ]) {
            if (!latestScoreByContactId.containsKey(score.Contact__c)) {
                latestScoreByContactId.put(score.Contact__c, score);
            }
        }

        List<Contact> contactsToUpdate = new List<Contact>();
        for (Id contactId : latestScoreByContactId.keySet()) {
            Enrollment_Score__c latestScore = latestScoreByContactId.get(contactId);
            contactsToUpdate.add(new Contact(
                Id = contactId,
                Enrollment_Priority__c = priorityForScore(latestScore.Score__c)
            ));
        }

        if (!contactsToUpdate.isEmpty()) {
            update contactsToUpdate;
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
}
