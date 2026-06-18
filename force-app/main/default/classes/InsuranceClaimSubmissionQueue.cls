public with sharing class InsuranceClaimSubmissionQueue implements Queueable, Database.AllowsCallouts {
    private List<Id> billingIds;
    private Integer retryCount;
    private final Integer MAX_RETRIES = 3;
    
    public InsuranceClaimSubmissionQueue(List<Id> billingIds) {
        this.billingIds = billingIds;
        this.retryCount = 0;
    }
    
    public InsuranceClaimSubmissionQueue(List<Id> billingIds, Integer retryCount) {
        this.billingIds = billingIds;
        this.retryCount = retryCount;
    }
    
    public void execute(QueueableContext context) {
        List<Billing__c> billingsToUpdate = new List<Billing__c>();
        List<Id> failedBillingIds = new List<Id>();
        
        try {
            // Query billing records that are approved for insurance claims
            List<Billing__c> billings = [SELECT Id, Patient__c, Total_Charges__c, Insurance_Coverage__c, 
                                               Claim_Status__c, Claim_Reference_Number__c,
                                               Patient__r.Name
                                        FROM Billing__c 
                                        WHERE Id IN :billingIds 
                                        AND Approved_for_Insurance_Claim__c = true 
                                        AND Claim_Status__c IN ('Not_Submitted', 'Error')];
            
            for (Billing__c billing : billings) {
                try {
                    // Submit claim to insurance provider API
                    InsuranceClaimResponse response = submitClaimToInsurance(billing);
                    
                    if (response.isSuccess) {
                        billing.Claim_Status__c = 'Submitted';
                        billing.Claim_Reference_Number__c = response.claimReferenceNumber;
                        System.debug('Successfully submitted claim for billing: ' + billing.Id + ', Reference: ' + response.claimReferenceNumber);
                    } else {
                        billing.Claim_Status__c = 'Error';
                        failedBillingIds.add(billing.Id);
                        System.debug(LoggingLevel.ERROR, 'Failed to submit claim for billing: ' + billing.Id + ', Error: ' + response.errorMessage);
                    }
                    
                    billingsToUpdate.add(billing);
                    
                } catch (Exception e) {
                    billing.Claim_Status__c = 'Error';
                    failedBillingIds.add(billing.Id);
                    billingsToUpdate.add(billing);
                    System.debug(LoggingLevel.ERROR, 'Exception submitting claim for billing ' + billing.Id + ': ' + e.getMessage());
                }
            }
            
            // Update billing records
            if (!billingsToUpdate.isEmpty()) {
                update billingsToUpdate;
            }
            
            // Retry failed claims if under retry limit
            if (!failedBillingIds.isEmpty() && retryCount < MAX_RETRIES) {
                System.debug('Retrying ' + failedBillingIds.size() + ' failed claims. Retry count: ' + (retryCount + 1));
                InsuranceClaimSubmissionQueue retryJob = new InsuranceClaimSubmissionQueue(failedBillingIds, retryCount + 1);
                System.enqueueJob(retryJob);
            } else if (!failedBillingIds.isEmpty()) {
                System.debug(LoggingLevel.ERROR, 'Max retries exceeded for ' + failedBillingIds.size() + ' claims');
                System.debug(LoggingLevel.ERROR, 'Admin notification: Insurance claim submission failed for ' + failedBillingIds.size() + ' claims after ' + MAX_RETRIES + ' retries.');
            }
            
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'InsuranceClaimSubmissionQueue error: ' + e.getMessage());
            System.debug(LoggingLevel.ERROR, 'Stack trace: ' + e.getStackTraceString());
            System.debug(LoggingLevel.ERROR, 'Admin notification: Insurance claim submission queue failed: ' + e.getMessage());
        }
    }
    
    private InsuranceClaimResponse submitClaimToInsurance(Billing__c billing) {
        try {
            // Create the claim payload
            Map<String, Object> claimData = new Map<String, Object>{
                'patientName' => billing.Patient__r.Name,
                'totalCharges' => billing.Total_Charges__c,
                'coverageAmount' => billing.Insurance_Coverage__c,
                'billingId' => billing.Id
            };
            
            // Make HTTP callout to insurance provider API
            HttpRequest request = new HttpRequest();
            request.setEndpoint('callout:Insurance_Provider_API/claims/submit');
            request.setMethod('POST');
            request.setHeader('Content-Type', 'application/json');
            request.setHeader('Authorization', 'Bearer {!$Credential.Insurance_API_Token}');
            request.setBody(JSON.serialize(claimData));
            request.setTimeout(30000); // 30 second timeout
            
            Http http = new Http();
            HttpResponse response = http.send(request);
            
            // Parse response
            if (response.getStatusCode() == 200 || response.getStatusCode() == 201) {
                Map<String, Object> responseData = (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
                
                return new InsuranceClaimResponse(
                    true,
                    (String) responseData.get('claimReferenceNumber'),
                    null
                );
            } else {
                return new InsuranceClaimResponse(
                    false,
                    null,
                    'HTTP ' + response.getStatusCode() + ': ' + response.getBody()
                );
            }
            
        } catch (Exception e) {
            return new InsuranceClaimResponse(
                false,
                null,
                'Callout exception: ' + e.getMessage()
            );
        }
    }
    
    public class InsuranceClaimResponse {
        public Boolean isSuccess;
        public String claimReferenceNumber;
        public String errorMessage;
        
        public InsuranceClaimResponse(Boolean isSuccess, String claimReferenceNumber, String errorMessage) {
            this.isSuccess = isSuccess;
            this.claimReferenceNumber = claimReferenceNumber;
            this.errorMessage = errorMessage;
        }
    }
}
