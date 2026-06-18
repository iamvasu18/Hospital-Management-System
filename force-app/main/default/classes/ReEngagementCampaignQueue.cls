public with sharing class ReEngagementCampaignQueue implements Queueable {
    private List<Id> patientIds;
    private Integer batchSize;
    
    public ReEngagementCampaignQueue() {
        this.batchSize = 50;
    }
    
    public ReEngagementCampaignQueue(List<Id> patientIds) {
        this.patientIds = patientIds;
        this.batchSize = 50;
    }
    
    public void execute(QueueableContext context) {
        try {
            List<Patient__c> dormantPatients;
            
            if (patientIds != null && !patientIds.isEmpty()) {
                dormantPatients = [SELECT Id, Name, Email__c, Phone_Number__c
                                 FROM Patient__c 
                                 WHERE Id IN :patientIds
                                 LIMIT :batchSize];
            } else {
                dormantPatients = [SELECT Id, Name, Email__c, Phone_Number__c
                                 FROM Patient__c
                                 LIMIT :batchSize];
            }
            
            if (dormantPatients.isEmpty()) {
                System.debug('No patients found for re-engagement campaign');
                return;
            }
            
            // Process re-engagement for each patient
            Integer emailCount = 0;
            for (Patient__c patient : dormantPatients) {
                if (String.isNotBlank(patient.Email__c)) {
                    System.debug('Processing re-engagement for patient: ' + patient.Name + ' (' + patient.Email__c + ')');
                    emailCount++;
                }
            }
            
            System.debug('Re-engagement campaign processed ' + dormantPatients.size() + ' patients, ' + emailCount + ' with valid emails');
            
            // Check if more patients need processing and chain if necessary
            List<Patient__c> remainingPatients = [SELECT Id FROM Patient__c 
                                                WHERE Id NOT IN :new Map<Id, Patient__c>(dormantPatients).keySet()
                                                LIMIT 1];
            
            if (!remainingPatients.isEmpty()) {
                System.debug('Chaining queueable job to process remaining patients');
                ReEngagementCampaignQueue nextJob = new ReEngagementCampaignQueue();
                System.enqueueJob(nextJob);
            }
            
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'ReEngagementCampaignQueue error: ' + e.getMessage());
            System.debug(LoggingLevel.ERROR, 'Stack trace: ' + e.getStackTraceString());
        }
    }
}
