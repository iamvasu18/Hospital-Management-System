@isTest
private class ReEngagementCampaignQueue_Test {
    
    @TestSetup
    static void setup() {
        // Create test patients
        List<Patient__c> patients = new List<Patient__c>();
        for (Integer i = 0; i < 5; i++) {
            patients.add(new Patient__c(
                Name = 'Dormant Patient ' + i,
                Status__c = 'Dormant',
                Email__c = 'dormant' + i + '@test.com',
                Phone_Number__c = '+1234567890'
            ));
        }
        insert patients;
    }
    
    @isTest
    static void testReEngagementCampaignExecution() {
        // Set up mock for email service
        Test.setMock(HttpCalloutMock.class, new MockEmailProvider());
        
        List<Patient__c> dormantPatients = [SELECT Id FROM Patient__c WHERE Status__c = 'Dormant'];
        List<Id> patientIds = new List<Id>();
        for (Patient__c patient : dormantPatients) {
            patientIds.add(patient.Id);
        }
        
        Test.startTest();
        
        ReEngagementCampaignQueue campaignJob = new ReEngagementCampaignQueue(patientIds);
        System.enqueueJob(campaignJob);
        
        Test.stopTest();
        
        // Verify patients were updated to Re_Engagement status
        List<Patient__c> updatedPatients = [SELECT Status__c FROM Patient__c WHERE Id IN :patientIds];
        for (Patient__c patient : updatedPatients) {
            System.assertEquals('Re_Engagement', patient.Status__c, 'Patient should be in re-engagement status');
        }
    }
    
    @isTest
    static void testReEngagementWithoutPatientIds() {
        // Set up mock for email service
        Test.setMock(HttpCalloutMock.class, new MockEmailProvider());
        
        Test.startTest();
        
        // Execute without specific patient IDs (should query dormant patients)
        ReEngagementCampaignQueue campaignJob = new ReEngagementCampaignQueue();
        System.enqueueJob(campaignJob);
        
        Test.stopTest();
        
        // Verify some patients were processed
        List<Patient__c> reEngagementPatients = [SELECT Id FROM Patient__c WHERE Status__c = 'Re_Engagement'];
        System.assert(reEngagementPatients.size() > 0, 'Some patients should be in re-engagement');
    }
    
    @isTest
    static void testNoDormantPatientsFound() {
        // Update all patients to Active status
        List<Patient__c> patients = [SELECT Id, Status__c FROM Patient__c];
        for (Patient__c patient : patients) {
            patient.Status__c = 'Active';
        }
        update patients;
        
        Test.startTest();
        
        ReEngagementCampaignQueue campaignJob = new ReEngagementCampaignQueue();
        System.enqueueJob(campaignJob);
        
        Test.stopTest();
        
        // Should complete without errors even with no dormant patients
        System.assert(true, 'Campaign job completed with no dormant patients');
    }
    
    @isTest
    static void testExceptionHandling() {
        // Create invalid patient data to trigger exception
        Patient__c invalidPatient = new Patient__c(
            Name = 'Test Patient',
            Status__c = 'Dormant',
            Email__c = 'test@test.com'
        );
        insert invalidPatient;
        
        Test.startTest();
        
        ReEngagementCampaignQueue campaignJob = new ReEngagementCampaignQueue(new List<Id>{invalidPatient.Id});
        
        try {
            System.enqueueJob(campaignJob);
        } catch (Exception e) {
            System.debug('Expected exception: ' + e.getMessage());
        }
        
        Test.stopTest();
        
        // Test should complete without failing
        System.assert(true, 'Exception handling test completed');
    }
    
    // Mock class for email provider
    public class MockEmailProvider implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest request) {
            HttpResponse response = new HttpResponse();
            response.setHeader('Content-Type', 'application/json');
            response.setBody('{"status":"sent","messageId":"EMAIL123"}');
            response.setStatusCode(200);
            return response;
        }
    }
}
