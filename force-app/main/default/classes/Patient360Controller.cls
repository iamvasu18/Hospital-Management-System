public with sharing class Patient360Controller {

    @AuraEnabled(cacheable=true)
    public static List<Appointment__c> getPatientAppointments(Id patientId) {
        try {
            return [
                SELECT Id, Appointment_Date__c, Appointment_Time__c, Status__c,
                       Consultation_Type__c, Doctor__r.Name, Notes__c
                FROM Appointment__c
                WHERE Patient__c = :patientId
                ORDER BY Appointment_Date__c DESC
                LIMIT 50
            ];
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Medical_Record__c> getPatientMedicalRecords(Id patientId) {
        try {
            return [
                SELECT Id, Diagnosis__c, Prescription__c, Lab_Results__c,
                       Treatment_History__c, Record_Status__c, CreatedDate
                FROM Medical_Record__c
                WHERE Appointment__r.Patient__c = :patientId
                ORDER BY CreatedDate DESC
                LIMIT 50
            ];
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Billing__c> getPatientBilling(Id patientId) {
        try {
            return [
                SELECT Id, Total_Charges__c, Amount_Paid__c, Outstanding_Amount__c,
                       Payment_Status__c, Insurance_Coverage__c, CreatedDate
                FROM Billing__c
                WHERE Patient__c = :patientId
                ORDER BY CreatedDate DESC
                LIMIT 50
            ];
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static List<Pharmacy_Order__c> getPatientPrescriptions(Id patientId) {
        try {
            return [
                SELECT Id, Medication_List__c, Order_Status__c, Dispensed_Date__c, CreatedDate
                FROM Pharmacy_Order__c
                WHERE Medical_Record__r.Appointment__r.Patient__c = :patientId
                AND Order_Status__c NOT IN ('Dispensed', 'Cancelled')
                ORDER BY CreatedDate DESC
                LIMIT 50
            ];
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
}
