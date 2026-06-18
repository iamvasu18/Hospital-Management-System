public with sharing class MedicalRecordTriggerHandler extends TriggerHandler {
    
    protected override void afterInsert() {
        handleChronicDiseaseFollowUp((List<Medical_Record__c>) Trigger.new);
    }
    
    private static void handleChronicDiseaseFollowUp(List<Medical_Record__c> medicalRecords) {
        // Step 1: Collect Medical Records that need follow-up
        Set<Id> appointmentIds = new Set<Id>();
        List<Medical_Record__c> chronicRecords = new List<Medical_Record__c>();
        
        for (Medical_Record__c record : medicalRecords) {
            if (record.Treatment_Type__c == 'Chronic_Disease_Management' && 
                record.Follow_Up_Created__c == false && 
                record.Appointment__c != null) {
                chronicRecords.add(record);
                appointmentIds.add(record.Appointment__c);
            }
        }
        
        if (chronicRecords.isEmpty()) {
            return;
        }
        
        // Step 2: Query related Appointments for Patient and Doctor info
        Map<Id, Appointment__c> appointmentMap = new Map<Id, Appointment__c>(
            [SELECT Id, Patient__c, Doctor__c 
             FROM Appointment__c 
             WHERE Id IN :appointmentIds]
        );
        
        // Step 3: Build follow-up appointments and update records
        List<Appointment__c> followUpAppointments = new List<Appointment__c>();
        List<Medical_Record__c> recordsToUpdate = new List<Medical_Record__c>();
        
        Date followUpDate = Date.today().addDays(7);
        
        for (Medical_Record__c record : chronicRecords) {
            Appointment__c originalAppt = appointmentMap.get(record.Appointment__c);
            if (originalAppt != null) {
                // Create follow-up appointment
                followUpAppointments.add(new Appointment__c(
                    Patient__c = originalAppt.Patient__c,
                    Doctor__c = originalAppt.Doctor__c,
                    Appointment_Date__c = followUpDate,
                    Status__c = 'Scheduled',
                    Consultation_Type__c = 'Follow-up - Chronic Disease'
                ));
                
                // Mark record as having follow-up created
                record.Follow_Up_Created__c = true;
                recordsToUpdate.add(record);
            }
        }
        
        // Step 4: Bulk DML operations
        if (!followUpAppointments.isEmpty()) {
            insert followUpAppointments;
        }
        
        if (!recordsToUpdate.isEmpty()) {
            update recordsToUpdate;
        }
    }
}
