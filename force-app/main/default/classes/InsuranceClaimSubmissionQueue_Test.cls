@isTest
private class InsuranceClaimSubmissionQueue_Test {
    
    @TestSetup
    static void setup() {
        // Create test patient
        Patient__c patient = new Patient__c(
            Name = 'Test Patient',
            Insurance_Policy_Number__c = 'POL123456',
            Insurance_Provider__c = 'Test Insurance Co'
        );
        insert patient;
        
        // Create test billing records
        List<Billing__c> billings = new List<Billing__c>();
        for (Integer i = 0; i < 3; i++) {
            billings.add(new Billing__c(
                Patient__c = patient.Id,
                Total_Charges__c = 1000 + (i * 500),
                Insurance_Coverage__c = 800 + (i * 400),
                Approved_for_Insurance_Claim__c = true,
                Claim_Status__c = 'Not_Submitted'
            ));
        }
        insert billings;
    }
    
    @isTest
    static void testSuccessfulClaimSubmission() {
        // Set up mock response for successful submission
        Test.setMock(HttpCalloutMock.class, new MockInsuranceProviderSuccess());
        
        List<Billing__c> billings = [SELECT Id FROM Billing__c];
        List<Id> billingIds = new List<Id>();
        for (Billing__c billing : billings) {
            billingIds.add(billing.Id);
        }
        
        Test.startTest();
        
        InsuranceClaimSubmissionQueue queueJob = new InsuranceClaimSubmissionQueue(billingIds);
        System.enqueueJob(queueJob);
        
        Test.stopTest();
        
        // Verify claims were submitted successfully
        List<Billing__c> updatedBillings = [SELECT Claim_Status__c, Claim_Reference_Number__c 
                                           FROM Billing__c];
        
        for (Billing__c billing : updatedBillings) {
            System.assertEquals('Submitted', billing.Claim_Status__c, 'Claim should be submitted');
            System.assertNotEquals(null, billing.Claim_Reference_Number__c, 'Should have reference number');
        }
    }
    
    @isTest
    static void testFailedClaimSubmission() {
        // Set up mock response for failed submission
        Test.setMock(HttpCalloutMock.class, new MockInsuranceProviderFailure());
        
        List<Billing__c> billings = [SELECT Id FROM Billing__c LIMIT 1];
        List<Id> billingIds = new List<Id>{billings[0].Id};
        
        Test.startTest();
        
        InsuranceClaimSubmissionQueue queueJob = new InsuranceClaimSubmissionQueue(billingIds);
        System.enqueueJob(queueJob);
        
        Test.stopTest();
        
        // Verify claim status shows error
        Billing__c updatedBilling = [SELECT Claim_Status__c FROM Billing__c WHERE Id = :billings[0].Id];
        System.assertEquals('Error', updatedBilling.Claim_Status__c, 'Claim should show error status');
    }
    
    @isTest
    static void testRetryLogic() {
        // Set up mock response for failure (to trigger retry)
        Test.setMock(HttpCalloutMock.class, new MockInsuranceProviderFailure());
        
        List<Billing__c> billings = [SELECT Id FROM Billing__c LIMIT 1];
        List<Id> billingIds = new List<Id>{billings[0].Id};
        
        Test.startTest();
        
        // Test with retry count
        InsuranceClaimSubmissionQueue queueJob = new InsuranceClaimSubmissionQueue(billingIds, 2);
        System.enqueueJob(queueJob);
        
        Test.stopTest();
        
        // Should update status to error
        Billing__c updatedBilling = [SELECT Claim_Status__c FROM Billing__c WHERE Id = :billings[0].Id];
        System.assertEquals('Error', updatedBilling.Claim_Status__c);
    }
    
    // Mock class for successful insurance provider responses
    public class MockInsuranceProviderSuccess implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest request) {
            HttpResponse response = new HttpResponse();
            response.setHeader('Content-Type', 'application/json');
            response.setBody('{"claimReferenceNumber":"CLM123456789","status":"submitted"}');
            response.setStatusCode(200);
            return response;
        }
    }
    
    // Mock class for failed insurance provider responses
    public class MockInsuranceProviderFailure implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest request) {
            HttpResponse response = new HttpResponse();
            response.setHeader('Content-Type', 'application/json');
            response.setBody('{"error":"Invalid policy number"}');
            response.setStatusCode(400);
            return response;
        }
    }
}
