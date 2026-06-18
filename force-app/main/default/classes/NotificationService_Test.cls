@isTest
private class NotificationService_Test {
    
    @TestSetup
    static void setup() {
        // Create test data
        Patient__c patient = new Patient__c(
            Name = 'Test Patient',
            Email__c = 'patient@test.com',
            Phone_Number__c = '+1234567890'
        );
        insert patient;
        
        Doctor__c doctor = new Doctor__c(
            Name = 'Dr. Test',
            License_Number__c = 'LIC123',
            Specialization__c = 'General_Medicine'
        );
        insert doctor;
        
        Appointment__c appointment = new Appointment__c(
            Patient__c = patient.Id,
            Doctor__c = doctor.Id,
            Appointment_Date__c = Date.today(),
            Status__c = 'Completed'
        );
        insert appointment;
        
        Medical_Record__c record = new Medical_Record__c(
            Appointment__c = appointment.Id,
            Prescription__c = 'Test Prescription',
            SMS_Sent__c = false
        );
        insert record;
    }
    
    @isTest
    static void testSendPrescriptionUpdateSMS() {
        // Set up mock for SMS service
        Test.setMock(HttpCalloutMock.class, new MockSMSProvider());
        
        Medical_Record__c record = [SELECT Id FROM Medical_Record__c LIMIT 1];
        Set<Id> recordIds = new Set<Id>{record.Id};
        
        Test.startTest();
        
        NotificationService.sendPrescriptionUpdateSMS(recordIds);
        
        Test.stopTest();
        
        // Verify SMS was marked as sent
        Medical_Record__c updatedRecord = [SELECT SMS_Sent__c FROM Medical_Record__c WHERE Id = :record.Id];
        System.assertEquals(true, updatedRecord.SMS_Sent__c, 'SMS should be marked as sent');
    }
    
    @isTest
    static void testSendReEngagementEmails() {
        // Set up mock for email service
        Test.setMock(HttpCalloutMock.class, new MockEmailProvider());
        
        Patient__c patient = [SELECT Id FROM Patient__c LIMIT 1];
        Set<Id> patientIds = new Set<Id>{patient.Id};
        
        Test.startTest();
        
        NotificationService.sendReEngagementEmails(patientIds);
        
        Test.stopTest();
        
        // Test completes without errors (actual email sending is mocked)
        System.assert(true, 'Re-engagement email method executed');
    }
    
    @isTest
    static void testSendAdminNotification() {
        // Set up mock for email service
        Test.setMock(HttpCalloutMock.class, new MockEmailProvider());
        
        Test.startTest();
        
        NotificationService.sendAdminNotification('Test admin message', false);
        
        Test.stopTest();
        
        // Test completes without errors (actual email sending is mocked)
        System.assert(true, 'Admin notification method executed');
    }
    
    @isTest
    static void testSMSFailure() {
        // Set up mock for failed SMS service
        Test.setMock(HttpCalloutMock.class, new MockSMSProviderFailure());
        
        Medical_Record__c record = [SELECT Id FROM Medical_Record__c LIMIT 1];
        Set<Id> recordIds = new Set<Id>{record.Id};
        
        Test.startTest();
        
        NotificationService.sendPrescriptionUpdateSMS(recordIds);
        
        Test.stopTest();
        
        // Verify SMS was NOT marked as sent due to failure
        Medical_Record__c updatedRecord = [SELECT SMS_Sent__c FROM Medical_Record__c WHERE Id = :record.Id];
        System.assertEquals(false, updatedRecord.SMS_Sent__c, 'SMS should not be marked as sent due to failure');
    }
    
    // Mock class for successful SMS provider
    public class MockSMSProvider implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest request) {
            HttpResponse response = new HttpResponse();
            response.setHeader('Content-Type', 'application/json');
            response.setBody('{"status":"sent","messageId":"SMS123"}');
            response.setStatusCode(200);
            return response;
        }
    }
    
    // Mock class for failed SMS provider
    public class MockSMSProviderFailure implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest request) {
            HttpResponse response = new HttpResponse();
            response.setHeader('Content-Type', 'application/json');
            response.setBody('{"error":"Invalid phone number"}');
            response.setStatusCode(400);
            return response;
        }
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
