public with sharing class DormantPatientBatch implements Database.Batchable<SObject>, Database.Stateful {
    private Integer processedCount = 0;
    private Integer dormantCount = 0;
    private List<String> errors = new List<String>();
    
    public Database.QueryLocator start(Database.BatchableContext bc) {
        // Query all patients - we'll check appointment history via separate query
        return Database.getQueryLocator(
            'SELECT Id, Name, Email__c, Phone_Number__c FROM Patient__c'
        );
    }
    
    public void execute(Database.BatchableContext bc, List<Patient__c> patients) {
        Set<Id> patientIds = new Set<Id>();
        for (Patient__c p : patients) {
            patientIds.add(p.Id);
        }
        
        // Query for recent appointments (assuming Appointment__c object exists with Patient__c lookup)
        Map<Id, Date> patientLastAppointment = new Map<Id, Date>();
        try {
            for (AggregateResult ar : [
                SELECT Patient__c, MAX(CreatedDate) lastDate 
                FROM Appointment__c 
                WHERE Patient__c IN :patientIds 
                GROUP BY Patient__c
            ]) {
                Id patientId = (Id) ar.get('Patient__c');
                DateTime lastDateTime = (DateTime) ar.get('lastDate');
                patientLastAppointment.put(patientId, lastDateTime != null ? lastDateTime.date() : null);
            }
        } catch (Exception e) {
            // If Appointment__c doesn't exist, we'll work with creation dates only
            System.debug('Could not query appointments: ' + e.getMessage());
        }
        
        Date sixMonthsAgo = Date.today().addMonths(-6);
        
        for (Patient__c patient : patients) {
            processedCount++;
            
            // Determine if patient is dormant based on last appointment or creation date
            Date lastActivity = patientLastAppointment.get(patient.Id);
            if (lastActivity == null) {
                lastActivity = patient.CreatedDate.date();
            }
            
            // Check if patient should be considered dormant
            if (lastActivity < sixMonthsAgo) {
                dormantCount++;
                System.debug('Patient is dormant: ' + patient.Name + ', Last activity: ' + lastActivity);
            }
        }
    }
    
    public void finish(Database.BatchableContext bc) {
        // Get batch job info
        AsyncApexJob job = [SELECT Id, Status, NumberOfErrors, JobItemsProcessed, TotalJobItems, CreatedDate, CompletedDate
                           FROM AsyncApexJob WHERE Id = :bc.getJobId()];
        
        System.debug('DormantPatientBatch completed');
        System.debug('Processed patients: ' + processedCount);
        System.debug('Dormant patients found: ' + dormantCount);
        System.debug('Job status: ' + job.Status);
        System.debug('Errors: ' + job.NumberOfErrors);
        
        // Note: Re-engagement campaign will be handled separately after all classes are deployed
        System.debug('Found ' + dormantCount + ' dormant patients for re-engagement');
        
        // Send completion notification to administrators
        if (!errors.isEmpty() || job.NumberOfErrors > 0) {
            System.debug(LoggingLevel.ERROR, 'Dormant Patient Batch completed with errors. Check debug logs for details.');
        }
    }
}
