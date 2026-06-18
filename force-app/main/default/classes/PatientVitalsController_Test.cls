@isTest
private class PatientVitalsController_Test {

    @TestSetup
    static void setup() {
        Patient__c patient = new Patient__c(
            Name = 'Test Patient',
            Phone_Number__c = '+10000000001'
        );
        insert patient;

        Doctor__c doctor = new Doctor__c(
            Name = 'Dr Test',
            License_Number__c = 'LIC001',
            Specialization__c = 'General_Medicine',
            Availability_Status__c = 'Available'
        );
        insert doctor;

        Appointment__c appt = new Appointment__c(
            Doctor__c = doctor.Id,
            Patient__c = patient.Id,
            Appointment_Date__c = Date.today().addDays(1),
            Appointment_Time__c = '09:00',
            Status__c = 'Scheduled',
            Consultation_Type__c = 'OPD'
        );
        insert appt;
    }

    @isTest
    static void getExistingMedicalRecord_returnsNull() {
        Appointment__c appt = [SELECT Id FROM Appointment__c LIMIT 1];

        Test.startTest();
        Medical_Record__c result = PatientVitalsController.getExistingMedicalRecord(appt.Id);
        Test.stopTest();

        System.assertEquals(null, result, 'Should return null when no Medical_Record__c exists for the appointment');
    }

    @isTest
    static void saveMedicalRecord_insertsRecord() {
        Appointment__c appt = [SELECT Id FROM Appointment__c LIMIT 1];

        Test.startTest();
        PatientVitalsController.saveMedicalRecord(
            appt.Id,
            'Test Diagnosis',
            'Test Rx',
            'Normal',
            'None',
            'In_Progress'
        );
        Test.stopTest();

        List<Medical_Record__c> records = [
            SELECT Id, Diagnosis__c
            FROM Medical_Record__c
            WHERE Appointment__c = :appt.Id
        ];
        System.assertEquals(1, records.size(), 'Exactly one Medical_Record__c should have been inserted');
        System.assertEquals('Test Diagnosis', records[0].Diagnosis__c, 'Diagnosis should match the value passed to saveMedicalRecord');
    }

    @isTest
    static void getPatientPhone_returnsPhone() {
        Appointment__c appt = [SELECT Id FROM Appointment__c LIMIT 1];

        Test.startTest();
        String phone = PatientVitalsController.getPatientPhone(appt.Id);
        Test.stopTest();

        System.assertEquals('+10000000001', phone, 'getPatientPhone should return the Patient phone number linked to the appointment');
    }

    @isTest
    static void updatePatientPhone_updatesRecord() {
        Appointment__c appt = [SELECT Id, Patient__c FROM Appointment__c LIMIT 1];

        Test.startTest();
        PatientVitalsController.updatePatientPhone(appt.Id, '+19999999999');
        Test.stopTest();

        Patient__c patient = [SELECT Phone_Number__c FROM Patient__c WHERE Id = :appt.Patient__c LIMIT 1];
        System.assertEquals('+19999999999', patient.Phone_Number__c, 'updatePatientPhone should update the Patient phone number');
    }
}
