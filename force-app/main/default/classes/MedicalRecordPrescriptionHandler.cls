public with sharing class MedicalRecordPrescriptionHandler {
    
    public static void handlePrescriptionUpdates(List<Medical_Record__c> newRecords, Map<Id, Medical_Record__c> oldRecordMap) {
        Set<Id> prescriptionUpdateIds = new Set<Id>();
        
        for (Medical_Record__c record : newRecords) {
            Medical_Record__c oldRecord = oldRecordMap.get(record.Id);
            
            // Check if prescription was updated by a doctor
            if (String.isNotBlank(record.Prescription__c) && 
                record.Prescription__c != oldRecord.Prescription__c &&
                !record.SMS_Sent__c) {
                
                prescriptionUpdateIds.add(record.Id);
                System.debug('Prescription updated for medical record: ' + record.Id);
            }
        }
        
        // Send SMS notifications for prescription updates
        if (!prescriptionUpdateIds.isEmpty()) {
            try {
                NotificationService.sendPrescriptionUpdateSMS(prescriptionUpdateIds);
                System.debug('Queued SMS notifications for ' + prescriptionUpdateIds.size() + ' prescription updates');
            } catch (Exception e) {
                System.debug(LoggingLevel.ERROR, 'Failed to queue SMS notifications: ' + e.getMessage());
            }
        }
    }
}
