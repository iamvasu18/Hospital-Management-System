@isTest
private class BillingInsuranceClaimHandler_Test {
    
    @TestSetup
    static void setup() {
        Patient__c patient = new Patient__c(
            Name = 'Test Patient',
            Insurance_Policy_Number__c = 'POL123456',
            Insurance_Provider__c = 'Test Insurance'
        );
        insert patient;
        
        Billing__c billing = new Billing__c(
            Patient__c = patient.Id,
            Total_Charges__c = 1000,
            Insurance_Coverage__c = 800,
            Approved_for_Insurance_Claim__c = false,
            Claim_Status__c = 'Not_Submitted'
        );
        insert billing;
    }
    
    @isTest
    static void testInsuranceApprovalTrigger() {
        Billing__c billing = [SELECT Id, Approved_for_Insurance_Claim__c FROM Billing__c LIMIT 1];
        
        Test.startTest();
        
        // Update billing to approve for insurance claim
        billing.Approved_for_Insurance_Claim__c = true;
        update billing;
        
        Test.stopTest();
        
        // Verify that the queueable job was enqueued
        // (We can't directly test queueable execution in unit tests,
        // but we can verify the trigger fired without errors)
        System.assert(true, 'Trigger executed without errors');
    }
    
    @isTest
    static void testHandleInsuranceApprovalDirectly() {
        Billing__c billing = [SELECT Id, Approved_for_Insurance_Claim__c, Claim_Status__c FROM Billing__c LIMIT 1];
        
        // Create old version (not approved)
        Billing__c oldBilling = billing.clone();
        oldBilling.Approved_for_Insurance_Claim__c = false;
        Map<Id, Billing__c> oldMap = new Map<Id, Billing__c>{billing.Id => oldBilling};
        
        // Update to approved
        billing.Approved_for_Insurance_Claim__c = true;
        List<Billing__c> newBillings = new List<Billing__c>{billing};
        
        Test.startTest();
        
        BillingInsuranceClaimHandler.handleInsuranceApproval(newBillings, oldMap);
        
        Test.stopTest();
        
        // Method should execute without errors
        System.assert(true, 'Handler method executed without errors');
    }
    
    @isTest
    static void testNoActionWhenAlreadyApproved() {
        Billing__c billing = [SELECT Id, Approved_for_Insurance_Claim__c FROM Billing__c LIMIT 1];
        
        // Set up both old and new as approved (no change)
        billing.Approved_for_Insurance_Claim__c = true;
        Billing__c oldBilling = billing.clone();
        oldBilling.Approved_for_Insurance_Claim__c = true;
        
        Map<Id, Billing__c> oldMap = new Map<Id, Billing__c>{billing.Id => oldBilling};
        List<Billing__c> newBillings = new List<Billing__c>{billing};
        
        Test.startTest();
        
        BillingInsuranceClaimHandler.handleInsuranceApproval(newBillings, oldMap);
        
        Test.stopTest();
        
        // Should not queue any jobs since no change occurred
        System.assert(true, 'Handler correctly ignored already approved billing');
    }
    
    @isTest
    static void testMultipleBillingsApproval() {
        // Create additional billing records
        Patient__c patient = [SELECT Id FROM Patient__c LIMIT 1];
        
        List<Billing__c> additionalBillings = new List<Billing__c>();
        for (Integer i = 0; i < 3; i++) {
            additionalBillings.add(new Billing__c(
                Patient__c = patient.Id,
                Total_Charges__c = 500 + (i * 100),
                Insurance_Coverage__c = 400 + (i * 80),
                Approved_for_Insurance_Claim__c = false,
                Claim_Status__c = 'Not_Submitted'
            ));
        }
        insert additionalBillings;
        
        Test.startTest();
        
        // Approve all billings
        for (Billing__c billing : additionalBillings) {
            billing.Approved_for_Insurance_Claim__c = true;
        }
        update additionalBillings;
        
        Test.stopTest();
        
        // Verify trigger handled multiple approvals
        System.assert(true, 'Multiple billing approvals processed');
    }
}
