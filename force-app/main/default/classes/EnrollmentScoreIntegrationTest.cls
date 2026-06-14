@IsTest
private class EnrollmentScoreIntegrationTest {
    @TestSetup
    static void assignEnrollmentPermissions() {
        PermissionSet permissionSet = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'EDMO_Enrollment_Access'
            LIMIT 1
        ];

        insert new PermissionSetAssignment(
            AssigneeId = UserInfo.getUserId(),
            PermissionSetId = permissionSet.Id
        );
    }

    @IsTest
    static void restEndpointCreatesValidScoresAndReturnsPerRecordResults() {
        List<Contact> contacts = new List<Contact>();
        for (Integer index = 1; index <= 5; index++) {
            contacts.add(new Contact(
                LastName = 'Student ' + index,
                Email = 'student' + index + '@example.com'
            ));
        }
        insert contacts;

        RestRequest request = new RestRequest();
        request.requestUri = '/services/apexrest/enrollment-scores/';
        request.httpMethod = 'POST';
        request.requestBody = Blob.valueOf('{' +
            '"scores":[' +
                '{"contactEmail":"student1@example.com","score":85,"recommendedAction":"Schedule Call","sourceSystem":"EDMO Bot v2","scoredAt":"2026-03-10T10:30:00Z"},' +
                '{"contactEmail":"student2@example.com","score":42,"recommendedAction":"Send Info Pack","sourceSystem":"EDMO Bot v2","scoredAt":"2026-03-10T10:31:00Z"},' +
                '{"contactEmail":"student3@example.com","score":12,"recommendedAction":"Assign Counselor","sourceSystem":"EDMO Bot v2","scoredAt":"2026-03-10T10:32:00Z"},' +
                '{"contactEmail":"student4@example.com","score":74,"recommendedAction":"Send Info Pack","sourceSystem":"EDMO Bot v2","scoredAt":"2026-03-10T10:33:00Z"},' +
                '{"contactEmail":"student5@example.com","score":100,"recommendedAction":"Mark Hot Lead","sourceSystem":"EDMO Bot v2","scoredAt":"2026-03-10T10:34:00Z"},' +
                '{"contactEmail":"missing@example.com","score":90,"recommendedAction":"Schedule Call","sourceSystem":"EDMO Bot v2","scoredAt":"2026-03-10T10:35:00Z"}' +
            ']' +
        '}');
        RestContext.request = request;
        RestContext.response = new RestResponse();

        Test.startTest();
        EnrollmentScoreRestResource.EnrollmentScoreResponse response = EnrollmentScoreRestResource.doPost();
        Test.stopTest();

        System.assertEquals(200, RestContext.response.statusCode, 'Mixed valid and invalid records should return a handled response.');
        System.assertEquals(6, response.results.size(), 'Every input row should have a corresponding response row.');

        Integer successes = 0;
        Integer failures = 0;
        for (EnrollmentScoreRestResource.EnrollmentScoreResult result : response.results) {
            if (result.success) {
                successes++;
                System.assertNotEquals(null, result.enrollmentScoreId, 'Successful rows should include the inserted score id.');
            } else {
                failures++;
                System.assertEquals('missing@example.com', result.contactEmail, 'Only the missing email should fail.');
                System.assertEquals('No Contact found for email.', result.error);
            }
        }

        System.assertEquals(5, successes, 'Five valid contacts should create score records.');
        System.assertEquals(1, failures, 'The missing contact should be reported without failing the batch.');
        System.assertEquals(5, [SELECT COUNT() FROM Enrollment_Score__c], 'Only matched Contacts should receive score records.');

        Set<Id> contactIds = new Set<Id>();
        for (Contact contactRecord : contacts) {
            contactIds.add(contactRecord.Id);
        }

        Map<String, Contact> contactsByEmail = new Map<String, Contact>();
        for (Contact contactRecord : [
            SELECT Email, Enrollment_Priority__c
            FROM Contact
            WHERE Id IN :contactIds
        ]) {
            contactsByEmail.put(contactRecord.Email, contactRecord);
        }

        System.assertEquals('Hot', contactsByEmail.get('student1@example.com').Enrollment_Priority__c);
        System.assertEquals('Warm', contactsByEmail.get('student2@example.com').Enrollment_Priority__c);
        System.assertEquals('Cold', contactsByEmail.get('student3@example.com').Enrollment_Priority__c);
        System.assertEquals('Warm', contactsByEmail.get('student4@example.com').Enrollment_Priority__c);
        System.assertEquals('Hot', contactsByEmail.get('student5@example.com').Enrollment_Priority__c);
    }

    @IsTest
    static void triggerUsesLatestScoredAtForContactPriority() {
        Contact contactRecord = new Contact(
            LastName = 'Latest Wins',
            Email = 'latest@example.com'
        );
        insert contactRecord;

        Datetime olderTime = Datetime.newInstanceGmt(2026, 3, 10, 10, 0, 0);
        Datetime newerTime = Datetime.newInstanceGmt(2026, 3, 10, 11, 0, 0);

        insert new List<Enrollment_Score__c>{
            new Enrollment_Score__c(
                Contact__c = contactRecord.Id,
                Score__c = 95,
                Recommended_Action__c = 'Mark Hot Lead',
                Source_System__c = 'EDMO Bot v2',
                Scored_At__c = olderTime
            ),
            new Enrollment_Score__c(
                Contact__c = contactRecord.Id,
                Score__c = 20,
                Recommended_Action__c = 'Send Info Pack',
                Source_System__c = 'EDMO Bot v2',
                Scored_At__c = newerTime
            )
        };

        Contact afterBatch = [
            SELECT Enrollment_Priority__c
            FROM Contact
            WHERE Id = :contactRecord.Id
        ];
        System.assertEquals('Cold', afterBatch.Enrollment_Priority__c, 'Newest scoredAt record in the batch should win.');

        insert new Enrollment_Score__c(
            Contact__c = contactRecord.Id,
            Score__c = 90,
            Recommended_Action__c = 'Schedule Call',
            Source_System__c = 'EDMO Bot v2',
            Scored_At__c = olderTime.addMinutes(5)
        );

        Contact afterOlderInsert = [
            SELECT Enrollment_Priority__c
            FROM Contact
            WHERE Id = :contactRecord.Id
        ];
        System.assertEquals('Cold', afterOlderInsert.Enrollment_Priority__c, 'An older late-arriving score should not override the current latest score.');
    }

    @IsTest
    static void scoreCardControllerReturnsLatestScoreAndEmptyState() {
        Contact scoredContact = new Contact(
            LastName = 'Card Student',
            Email = 'card@example.com'
        );
        Contact emptyContact = new Contact(
            LastName = 'No Score',
            Email = 'noscore@example.com'
        );
        insert new List<Contact>{ scoredContact, emptyContact };

        insert new List<Enrollment_Score__c>{
            new Enrollment_Score__c(
                Contact__c = scoredContact.Id,
                Score__c = 45,
                Recommended_Action__c = 'Send Info Pack',
                Source_System__c = 'EDMO Bot v1',
                Scored_At__c = Datetime.newInstanceGmt(2026, 3, 10, 9, 0, 0)
            ),
            new Enrollment_Score__c(
                Contact__c = scoredContact.Id,
                Score__c = 88,
                Recommended_Action__c = 'Schedule Call',
                Source_System__c = 'EDMO Bot v2',
                Scored_At__c = Datetime.newInstanceGmt(2026, 3, 10, 12, 0, 0)
            )
        };

        Test.startTest();
        EnrollmentScoreCardController.bypassFlsForTests = true;
        EnrollmentScoreCardController.EnrollmentScoreDTO dto = EnrollmentScoreCardController.getLatestScore(scoredContact.Id);
        EnrollmentScoreCardController.EnrollmentScoreDTO emptyDto = EnrollmentScoreCardController.getLatestScore(emptyContact.Id);
        EnrollmentScoreCardController.bypassFlsForTests = false;
        Test.stopTest();

        System.assertEquals(88, dto.score, 'The LWC controller should return the most recent score.');
        System.assertEquals('Schedule Call', dto.recommendedAction);
        System.assertEquals('EDMO Bot v2', dto.sourceSystem);
        System.assertEquals('Hot', dto.priority);
        System.assertEquals(null, emptyDto, 'Contacts with no score should produce the empty state.');
    }

    @IsTest
    static void restEndpointRejectsInvalidScoreWithoutDml() {
        Contact contactRecord = new Contact(
            LastName = 'Invalid Score',
            Email = 'invalidscore@example.com'
        );
        insert contactRecord;

        RestRequest request = new RestRequest();
        request.requestUri = '/services/apexrest/enrollment-scores/';
        request.httpMethod = 'POST';
        request.requestBody = Blob.valueOf('{"scores":[{"contactEmail":"invalidscore@example.com","score":101,"recommendedAction":"Schedule Call","sourceSystem":"EDMO Bot v2","scoredAt":"2026-03-10T10:30:00Z"}]}');
        RestContext.request = request;
        RestContext.response = new RestResponse();

        EnrollmentScoreRestResource.EnrollmentScoreResponse response = EnrollmentScoreRestResource.doPost();

        System.assertEquals(1, response.results.size());
        System.assertEquals(false, response.results[0].success);
        System.assertEquals('score must be between 0 and 100.', response.results[0].error);
        System.assertEquals(0, [SELECT COUNT() FROM Enrollment_Score__c WHERE Contact__c = :contactRecord.Id]);
    }

    @IsTest
    static void restEndpointHandlesEmptyMalformedAndNullRows() {
        RestRequest emptyRequest = new RestRequest();
        emptyRequest.requestUri = '/services/apexrest/enrollment-scores/';
        emptyRequest.httpMethod = 'POST';
        emptyRequest.requestBody = Blob.valueOf('{"scores":[]}');
        RestContext.request = emptyRequest;
        RestContext.response = new RestResponse();

        EnrollmentScoreRestResource.EnrollmentScoreResponse emptyResponse = EnrollmentScoreRestResource.doPost();

        System.assertEquals(400, RestContext.response.statusCode);
        System.assertEquals(false, emptyResponse.results[0].success);
        System.assertEquals('Request must include at least one score.', emptyResponse.results[0].error);

        RestRequest malformedRequest = new RestRequest();
        malformedRequest.requestUri = '/services/apexrest/enrollment-scores/';
        malformedRequest.httpMethod = 'POST';
        malformedRequest.requestBody = Blob.valueOf('{"scores":[');
        RestContext.request = malformedRequest;
        RestContext.response = new RestResponse();

        EnrollmentScoreRestResource.EnrollmentScoreResponse malformedResponse = EnrollmentScoreRestResource.doPost();

        System.assertEquals(400, RestContext.response.statusCode);
        System.assertEquals(false, malformedResponse.results[0].success);
        System.assert(malformedResponse.results[0].error.startsWith('Invalid request:'), 'Malformed JSON should return a handled error.');

        RestRequest nullRowRequest = new RestRequest();
        nullRowRequest.requestUri = '/services/apexrest/enrollment-scores/';
        nullRowRequest.httpMethod = 'POST';
        nullRowRequest.requestBody = Blob.valueOf('{"scores":[null]}');
        RestContext.request = nullRowRequest;
        RestContext.response = new RestResponse();

        EnrollmentScoreRestResource.EnrollmentScoreResponse nullRowResponse = EnrollmentScoreRestResource.doPost();

        System.assertEquals(400, RestContext.response.statusCode);
        System.assertEquals(false, nullRowResponse.results[0].success);
        System.assert(String.isNotBlank(nullRowResponse.results[0].error), 'Null JSON rows should return a handled error.');
    }

    @IsTest
    static void scoreCardControllerReturnsNullForMissingRecordId() {
        Test.startTest();
        EnrollmentScoreCardController.EnrollmentScoreDTO dto = EnrollmentScoreCardController.getLatestScore(null);
        Test.stopTest();

        System.assertEquals(null, dto, 'A null Contact Id should return no score.');
    }
}
