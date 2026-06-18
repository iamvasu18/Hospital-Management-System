@isTest
private class Patient360Controller_Test {

    @TestSetup
    static void setup() {
        Patient__c patient = new Patient__c(
            Name = 'Test Patient',
            Phone_Number__c = '+10000000001'
        );
        insert patient;

        Doctor__c doctor = new Doctor__c(
            Name = 'Dr 360',
            License_Number__c = 'LIC003',
            Specialization__c = 'Cardiology',
            Availability_Status__c = 'Available'
        );
        insert doctor;

        Appointment__c appt = new Appointment__c(
            Patient__c = patient.Id,
            Doctor__c = doctor.Id,
            Appointment_Date__c = Date.today(),
            Appointment_Time__c = '10:00',
            Status__c = 'Completed',
            Consultation_Type__c = 'OPD'
        );
        insert appt;

        Medical_Record__c mr = new Medical_Record__c(
            Appointment__c = appt.Id,
            Diagnosis__c = 'Hypertension',
            Record_Status__c = 'Completed'
        );
        insert mr;

        Billing__c bill = new Billing__c(
            Patient__c = patient.Id,
            Total_Charges__c = 500,
            Amount_Paid__c = 300,
            Payment_Status__c = 'Partially_Paid'
        );
        insert bill;

        Pharmacy_Order__c pharma = new Pharmacy_Order__c(
            Medical_Record__c = mr.Id,
            Medication_List__c = 'Metformin',
            Order_Status__c = 'Pending'
        );
        insert pharma;
    }

    @isTest
    static void getPatientAppointments_returnsCompletedRecord() {
        Patient__c patient = [SELECT Id FROM Patient__c WHERE Name = 'Test Patient' LIMIT 1];

        Test.startTest();
        List<Appointment__c> results = Patient360Controller.getPatientAppointments(patient.Id);
        Test.stopTest();

        Assert.isTrue(results.size() > 0, 'Should return at least one appointment');
        Assert.areEqual('Completed', results[0].Status__c, 'First appointment status should be Completed');
        Assert.areEqual('OPD', results[0].Consultation_Type__c, 'Consultation type should be OPD');
    }

    @isTest
    static void getPatientMedicalRecords_returnsHypertensionRecord() {
        Patient__c patient = [SELECT Id FROM Patient__c WHERE Name = 'Test Patient' LIMIT 1];

        Test.startTest();
        List<Medical_Record__c> results = Patient360Controller.getPatientMedicalRecords(patient.Id);
        Test.stopTest();

        Assert.isTrue(results.size() > 0, 'Should return at least one medical record');
        Assert.areEqual('Hypertension', results[0].Diagnosis__c, 'Diagnosis should be Hypertension');
        Assert.areEqual('Completed', results[0].Record_Status__c, 'Record status should be Completed');
    }

    @isTest
    static void getPatientBilling_returnsPartiallyPaidRecord() {
        Patient__c patient = [SELECT Id FROM Patient__c WHERE Name = 'Test Patient' LIMIT 1];

        Test.startTest();
        List<Billing__c> results = Patient360Controller.getPatientBilling(patient.Id);
        Test.stopTest();

        Assert.isTrue(results.size() > 0, 'Should return at least one billing record');
        Assert.areEqual(500, results[0].Total_Charges__c, 'Total charges should be 500');
        Assert.areEqual('Partially_Paid', results[0].Payment_Status__c, 'Payment status should be Partially_Paid');
    }

    @isTest
    static void getPatientPrescriptions_returnsMetforminOrder() {
        Patient__c patient = [SELECT Id FROM Patient__c WHERE Name = 'Test Patient' LIMIT 1];

        Test.startTest();
        List<Pharmacy_Order__c> results = Patient360Controller.getPatientPrescriptions(patient.Id);
        Test.stopTest();

        Assert.isTrue(results.size() > 0, 'Should return at least one pharmacy order');
        Assert.areEqual('Metformin', results[0].Medication_List__c, 'Medication should be Metformin');
        Assert.areEqual('Pending', results[0].Order_Status__c, 'Order status should be Pending');
    }
}
