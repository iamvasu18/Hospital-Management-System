public with sharing class BillingInsuranceClaimHandler {
    
    public static void handleInsuranceApproval(List<Billing__c> newBillings, Map<Id, Billing__c> oldBillingMap) {
        List<Id> approvedBillingIds = new List<Id>();
        
        for (Billing__c billing : newBillings) {
            Billing__c oldBilling = oldBillingMap.get(billing.Id);
            
            // Check if billing was just approved for insurance claim
            if (billing.Approved_for_Insurance_Claim__c && 
                !oldBilling.Approved_for_Insurance_Claim__c &&
                billing.Claim_Status__c == 'Not_Submitted') {
                
                approvedBillingIds.add(billing.Id);
                System.debug('Billing approved for insurance claim: ' + billing.Id);
            }
        }
        
        // Queue insurance claim submissions for approved billings
        if (!approvedBillingIds.isEmpty()) {
            try {
                InsuranceClaimSubmissionQueue claimJob = new InsuranceClaimSubmissionQueue(approvedBillingIds);
                System.enqueueJob(claimJob);
                System.debug('Queued insurance claim submission for ' + approvedBillingIds.size() + ' billings');
            } catch (Exception e) {
                System.debug(LoggingLevel.ERROR, 'Failed to queue insurance claim job: ' + e.getMessage());
            }
        }
    }
}
