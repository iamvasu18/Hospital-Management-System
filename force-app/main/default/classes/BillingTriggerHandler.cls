public with sharing class BillingTriggerHandler extends TriggerHandler {
    
    protected override void beforeUpdate() {
        handlePaymentStatusChanges((List<Billing__c>) Trigger.new, (Map<Id, Billing__c>) Trigger.oldMap);
    }
    
    private static void handlePaymentStatusChanges(List<Billing__c> newBillings, Map<Id, Billing__c> oldMap) {
        Set<Id> fullyPaidBillingIds = new Set<Id>();
        
        // Collect billings that changed to Fully_Paid
        for (Billing__c billing : newBillings) {
            Billing__c oldBilling = oldMap.get(billing.Id);
            if (billing.Payment_Status__c == 'Fully_Paid' && 
                oldBilling.Payment_Status__c != 'Fully_Paid') {
                fullyPaidBillingIds.add(billing.Id);
            }
        }
        
        if (fullyPaidBillingIds.isEmpty()) return;
        
        // Query related billing line items
        Map<Id, List<Billing_Line_Item__c>> billingLineItemsMap = new Map<Id, List<Billing_Line_Item__c>>();
        for (Billing_Line_Item__c lineItem : [
            SELECT Id, Billing__c, Unit_Price__c, Quantity__c, GST_Rate__c
            FROM Billing_Line_Item__c 
            WHERE Billing__c IN :fullyPaidBillingIds
        ]) {
            if (!billingLineItemsMap.containsKey(lineItem.Billing__c)) {
                billingLineItemsMap.put(lineItem.Billing__c, new List<Billing_Line_Item__c>());
            }
            billingLineItemsMap.get(lineItem.Billing__c).add(lineItem);
        }
        
        // Validate and calculate totals for each billing
        for (Billing__c billing : newBillings) {
            if (!fullyPaidBillingIds.contains(billing.Id)) continue;
            
            List<Billing_Line_Item__c> lineItems = billingLineItemsMap.get(billing.Id);
            
            // Validate line items exist
            if (lineItems == null || lineItems.isEmpty()) {
                billing.addError('Cannot mark billing as Fully Paid - no billing line items found.');
                continue;
            }
            
            // Calculate subtotal and GST
            Decimal calculatedSubtotal = 0;
            Decimal calculatedGST = 0;
            
            for (Billing_Line_Item__c lineItem : lineItems) {
                Decimal unitPrice = lineItem.Unit_Price__c ?? 0;
                Decimal quantity = lineItem.Quantity__c ?? 0;
                Decimal gstRate = lineItem.GST_Rate__c ?? 0;
                
                Decimal lineSubtotal = unitPrice * quantity;
                Decimal lineGST = lineSubtotal * (gstRate / 100);
                
                calculatedSubtotal += lineSubtotal;
                calculatedGST += lineGST;
            }
            
            // Update calculated values
            billing.Subtotal__c = calculatedSubtotal;
            billing.GST_Amount__c = calculatedGST;
            billing.Total_Charges__c = calculatedSubtotal + calculatedGST;
            
            // Optional: Validate against existing total if it was previously set
            // This can be uncommented if business requires strict validation
            /*
            if (billing.Total_Charges__c != null && 
                Math.abs((billing.Total_Charges__c) - (calculatedSubtotal + calculatedGST)) > 0.01) {
                billing.addError('Calculated total charges (' + (calculatedSubtotal + calculatedGST) + 
                    ') do not match existing total charges (' + billing.Total_Charges__c + ')');
            }
            */
        }
    }
}
