public with sharing class PatientVitalsController {

    @AuraEnabled(cacheable=true)
    public static Medical_Record__c getExistingMedicalRecord(Id appointmentId) {
        List<Medical_Record__c> records = [
            SELECT Id, Diagnosis__c, Prescription__c, Lab_Results__c,
                   Treatment_History__c, Record_Status__c
            FROM Medical_Record__c
            WHERE Appointment__c = :appointmentId
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        return records.isEmpty() ? null : records[0];
    }

    @AuraEnabled
    public static Id saveMedicalRecord(
        Id appointmentId,
        String diagnosis,
        String prescription,
        String labResults,
        String treatmentHistory,
        String recordStatus
    ) {
        Medical_Record__c record;

        List<Medical_Record__c> existing = [
            SELECT Id
            FROM Medical_Record__c
            WHERE Appointment__c = :appointmentId
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];

        if (existing.isEmpty()) {
            record = new Medical_Record__c(
                Appointment__c = appointmentId,
                Diagnosis__c = diagnosis,
                Prescription__c = prescription,
                Lab_Results__c = labResults,
                Treatment_History__c = treatmentHistory,
                Record_Status__c = recordStatus
            );
        } else {
            record = new Medical_Record__c(
                Id = existing[0].Id,
                Diagnosis__c = diagnosis,
                Prescription__c = prescription,
                Lab_Results__c = labResults,
                Treatment_History__c = treatmentHistory,
                Record_Status__c = recordStatus
            );
        }

        try {
            upsert record;
        } catch (DmlException e) {
            throw new AuraHandledException(e.getDmlMessage(0));
        }

        return record.Id;
    }

    @AuraEnabled(cacheable=true)
    public static String getPatientPhone(Id appointmentId) {
        if (appointmentId == null) return null;

        List<Appointment__c> appts = [
            SELECT Patient__r.Phone_Number__c
            FROM Appointment__c
            WHERE Id = :appointmentId
            LIMIT 1
        ];

        if (appts.isEmpty() || appts[0].Patient__r == null) return null;

        return appts[0].Patient__r.Phone_Number__c;
    }

    @AuraEnabled
    public static void updatePatientPhone(Id appointmentId, String phoneNumber) {
        if (appointmentId == null) {
            throw new AuraHandledException('Appointment ID is required.');
        }

        List<Appointment__c> appts = [
            SELECT Patient__c
            FROM Appointment__c
            WHERE Id = :appointmentId
            LIMIT 1
        ];

        if (appts.isEmpty() || appts[0].Patient__c == null) {
            throw new AuraHandledException('No patient found for this appointment.');
        }

        Patient__c patient = new Patient__c(
            Id = appts[0].Patient__c,
            Phone_Number__c = phoneNumber
        );

        try {
            update patient;
        } catch (DmlException e) {
            throw new AuraHandledException(e.getDmlMessage(0));
        }
    }
}
