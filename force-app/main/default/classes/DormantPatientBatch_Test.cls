@isTest
private class DormantPatientBatch_Test {
    
    @TestSetup
    static void setup() {
        // Create test patients
        List<Patient__c> patients = new List<Patient__c>();
        for (Integer i = 0; i < 10; i++) {
            patients.add(new Patient__c(
                Name = 'Test Patient ' + i,
                Status__c = 'Active',
                Email__c = 'patient' + i + '@test.com',
                Phone_Number__c = '+1234567890' + i
            ));
        }
        insert patients;
        
        // Create test doctors
        List<Doctor__c> doctors = new List<Doctor__c>();
        doctors.add(new Doctor__c(
            Name = 'Dr. Test',
            License_Number__c = 'LIC123',
            Specialization__c = 'General_Medicine'
        ));
        insert doctors;
        
        // Create appointments - some recent, some old
        List<Appointment__c> appointments = new List<Appointment__c>();
        
        // Recent appointments for first 5 patients
        for (Integer i = 0; i < 5; i++) {
            appointments.add(new Appointment__c(
                Patient__c = patients[i].Id,
                Doctor__c = doctors[0].Id,
                Appointment_Date__c = Date.today().addDays(-30), // 1 month ago
                Status__c = 'Completed'
            ));
        }
        
        // Old appointments for next 3 patients (should be marked dormant)
        for (Integer i = 5; i < 8; i++) {
            appointments.add(new Appointment__c(
                Patient__c = patients[i].Id,
                Doctor__c = doctors[0].Id,
                Appointment_Date__c = Date.today().addMonths(-8), // 8 months ago
                Status__c = 'Completed'
            ));
        }
        
        // No appointments for last 2 patients (should be marked dormant)
        
        insert appointments;
    }
    
    @isTest
    static void testDormantPatientBatch() {
        Test.startTest();
        
        // Execute the batch
        DormantPatientBatch batchJob = new DormantPatientBatch();
        Database.executeBatch(batchJob, 200);
        
        Test.stopTest();
        
        // Verify results
        List<Patient__c> activePatients = [SELECT Id, Name, Status__c, Last_Appointment_Date__c 
                                         FROM Patient__c 
                                         WHERE Status__c = 'Active'];
        
        List<Patient__c> dormantPatients = [SELECT Id, Name, Status__c, Last_Appointment_Date__c 
                                          FROM Patient__c 
                                          WHERE Status__c = 'Dormant'];
        
        // Should have 5 active patients (with recent appointments)
        System.assertEquals(5, activePatients.size(), 'Should have 5 active patients');
        
        // Should have 5 dormant patients (3 with old appointments + 2 with no appointments)
        System.assertEquals(5, dormantPatients.size(), 'Should have 5 dormant patients');
        
        // Verify last appointment dates were populated
        for (Patient__c patient : activePatients) {
            System.assertNotEquals(null, patient.Last_Appointment_Date__c, 'Active patient should have last appointment date');
        }
    }
    
    @isTest
    static void testBatchWithErrors() {
        Test.startTest();
        
        // Create a patient with invalid data to trigger an error
        Patient__c invalidPatient = new Patient__c(
            Name = null, // This should cause an error if Name is required
            Status__c = 'Active'
        );
        insert invalidPatient;
        
        DormantPatientBatch batchJob = new DormantPatientBatch();
        Database.executeBatch(batchJob, 200);
        
        Test.stopTest();
        
        // Batch should complete even with errors
        List<AsyncApexJob> jobs = [SELECT Status, NumberOfErrors FROM AsyncApexJob 
                                 WHERE ApexClass.Name = 'DormantPatientBatch' 
                                 AND JobType = 'BatchApex'];
        
        System.assertEquals(1, jobs.size(), 'Should have one batch job');
        System.assertEquals('Completed', jobs[0].Status, 'Batch should complete');
    }
}
