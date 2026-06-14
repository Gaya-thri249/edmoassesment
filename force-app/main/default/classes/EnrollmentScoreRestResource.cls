@RestResource(urlMapping='/enrollment-scores/*')
global with sharing class EnrollmentScoreRestResource {
    @HttpPost
    global static EnrollmentScoreResponse doPost() {
        EnrollmentScoreResponse response = new EnrollmentScoreResponse();

        try {
            EnrollmentScoreRequest request = (EnrollmentScoreRequest) JSON.deserialize(
                RestContext.request.requestBody.toString(),
                EnrollmentScoreRequest.class
            );

            if (request == null || request.scores == null || request.scores.isEmpty()) {
                addError(response, null, 'Request must include at least one score.');
                setStatus(400);
                return response;
            }

            processScores(request.scores, response);
            setStatus(200);
            return response;
        } catch (Exception ex) {
            addError(response, null, 'Invalid request: ' + ex.getMessage());
            setStatus(400);
            return response;
        }
    }

    private static void processScores(List<EnrollmentScoreInput> inputs, EnrollmentScoreResponse response) {
        Set<String> emails = new Set<String>();
        for (EnrollmentScoreInput input : inputs) {
            if (input != null && !String.isBlank(input.contactEmail)) {
                emails.add(input.contactEmail.trim().toLowerCase());
            }
        }

        Map<String, Contact> contactsByEmail = new Map<String, Contact>();
        for (Contact contactRecord : [
            SELECT Id, Email
            FROM Contact
            WHERE Email IN :emails
        ]) {
            if (!String.isBlank(contactRecord.Email) && !contactsByEmail.containsKey(contactRecord.Email.toLowerCase())) {
                contactsByEmail.put(contactRecord.Email.toLowerCase(), contactRecord);
            }
        }

        List<Enrollment_Score__c> recordsToInsert = new List<Enrollment_Score__c>();
        List<Integer> resultIndexesForInsert = new List<Integer>();

        for (EnrollmentScoreInput input : inputs) {
            EnrollmentScoreResult result = new EnrollmentScoreResult();
            result.contactEmail = input == null ? null : input.contactEmail;
            response.results.add(result);

            String validationError = validateInput(input, contactsByEmail);
            if (validationError != null) {
                result.success = false;
                result.error = validationError;
                continue;
            }

            Contact matchedContact = contactsByEmail.get(input.contactEmail.trim().toLowerCase());
            recordsToInsert.add(new Enrollment_Score__c(
                Contact__c = matchedContact.Id,
                Score__c = input.score,
                Recommended_Action__c = input.recommendedAction,
                Source_System__c = input.sourceSystem,
                Scored_At__c = input.scoredAt
            ));
            resultIndexesForInsert.add(response.results.size() - 1);
        }

        if (recordsToInsert.isEmpty()) {
            return;
        }

        Database.SaveResult[] saveResults = Database.insert(recordsToInsert, false);
        for (Integer index = 0; index < saveResults.size(); index++) {
            EnrollmentScoreResult result = response.results[resultIndexesForInsert[index]];
            if (saveResults[index].isSuccess()) {
                result.success = true;
                result.enrollmentScoreId = saveResults[index].getId();
            } else {
                result.success = false;
                result.error = saveResults[index].getErrors()[0].getMessage();
            }
        }
    }

    private static String validateInput(EnrollmentScoreInput input, Map<String, Contact> contactsByEmail) {
        if (input == null) {
            return 'Score item is required.';
        }

        if (String.isBlank(input.contactEmail)) {
            return 'contactEmail is required.';
        }

        if (!contactsByEmail.containsKey(input.contactEmail.trim().toLowerCase())) {
            return 'No Contact found for email.';
        }

        if (input.score == null || input.score < 0 || input.score > 100) {
            return 'score must be between 0 and 100.';
        }

        if (String.isBlank(input.recommendedAction)) {
            return 'recommendedAction is required.';
        }

        if (input.scoredAt == null) {
            return 'scoredAt is required.';
        }

        return null;
    }

    private static void addError(EnrollmentScoreResponse response, String contactEmail, String message) {
        EnrollmentScoreResult result = new EnrollmentScoreResult();
        result.contactEmail = contactEmail;
        result.success = false;
        result.error = message;
        response.results.add(result);
    }

    private static void setStatus(Integer statusCode) {
        if (RestContext.response != null) {
            RestContext.response.statusCode = statusCode;
        }
    }

    global class EnrollmentScoreRequest {
        global List<EnrollmentScoreInput> scores;
    }

    global class EnrollmentScoreInput {
        global String contactEmail;
        global Decimal score;
        global String recommendedAction;
        global String sourceSystem;
        global Datetime scoredAt;
    }

    global class EnrollmentScoreResponse {
        global List<EnrollmentScoreResult> results = new List<EnrollmentScoreResult>();
    }

    global class EnrollmentScoreResult {
        global String contactEmail;
        global Boolean success = false;
        global Id enrollmentScoreId;
        global String error;
    }
}
