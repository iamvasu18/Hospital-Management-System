public with sharing class NotificationService {
    
    // Future method for sending SMS notifications
    @future(callout=true)
    public static void sendPrescriptionUpdateSMS(Set<Id> medicalRecordIds) {
        try {
            List<Medical_Record__c> records = [SELECT Id, Prescription__c, SMS_Sent__c
                                             FROM Medical_Record__c 
                                             WHERE Id IN :medicalRecordIds 
                                             AND SMS_Sent__c = false];
            
            List<Medical_Record__c> recordsToUpdate = new List<Medical_Record__c>();
            
            for (Medical_Record__c record : records) {
                if (String.isNotBlank(record.Prescription__c)) {
                    // Note: In a real implementation, you would need to establish proper relationships
                    // or query Patient__c separately using a Patient ID field on Medical_Record__c
                    String message = 'Your prescription has been updated. Please check your patient portal for details.';
                    
                    Boolean smsSuccess = sendSMS('555-0100', message); // Placeholder phone number
                    
                    if (smsSuccess) {
                        record.SMS_Sent__c = true;
                        recordsToUpdate.add(record);
                    }
                }
            }
            
            if (!recordsToUpdate.isEmpty()) {
                update recordsToUpdate;
                System.debug('SMS notifications sent for ' + recordsToUpdate.size() + ' prescription updates');
            }
            
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Error sending prescription SMS: ' + e.getMessage());
        }
    }
    
    // Future method for sending re-engagement emails
    @future(callout=true)
    public static void sendReEngagementEmails(Set<Id> patientIds) {
        try {
            List<Patient__c> patients = [SELECT Id, Name, Email__c
                                       FROM Patient__c 
                                       WHERE Id IN :patientIds 
                                       AND Email__c != null];
            
            for (Patient__c patient : patients) {
                String emailSubject = 'We miss you! Schedule your next appointment';
                String emailBody = 'Dear ' + patient.Name + ',\n\n' +
                                 'We noticed it\'s been a while since your last visit. Your health is important to us, ' +
                                 'and we\'d love to help you stay on track with your wellness goals.\n\n' +
                                 'Please call us or use our online portal to schedule your next appointment.\n\n' +
                                 'Best regards,\nYour Healthcare Team';
                
                sendEmail(patient.Email__c, emailSubject, emailBody);
            }
            
            System.debug('Re-engagement emails sent to ' + patients.size() + ' dormant patients');
            
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Error sending re-engagement emails: ' + e.getMessage());
        }
    }
    
    // Future method for sending admin notifications
    @future(callout=true)
    public static void sendAdminNotification(String message, Boolean isUrgent) {
        try {
            // Get admin email from custom settings or metadata
            String adminEmail = 'admin@healthcare.com'; // This would come from custom settings in real implementation
            
            String subject = isUrgent ? 'URGENT: Healthcare System Alert' : 'Healthcare System Notification';
            String body = 'Healthcare System Notification:\n\n' + message + '\n\nTimestamp: ' + DateTime.now();
            
            sendEmail(adminEmail, subject, body);
            
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Error sending admin notification: ' + e.getMessage());
        }
    }
    
    // Helper method for sending SMS (would integrate with SMS provider API)
    private static Boolean sendSMS(String phoneNumber, String message) {
        try {
            HttpRequest request = new HttpRequest();
            request.setEndpoint('callout:SMS_Provider/send');
            request.setMethod('POST');
            request.setHeader('Content-Type', 'application/json');
            request.setHeader('Authorization', 'Bearer {!$Credential.SMS_API_Token}');
            
            Map<String, String> smsData = new Map<String, String>{
                'to' => phoneNumber,
                'message' => message
            };
            request.setBody(JSON.serialize(smsData));
            request.setTimeout(10000);
            
            Http http = new Http();
            HttpResponse response = http.send(request);
            
            return response.getStatusCode() == 200;
            
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'SMS send error: ' + e.getMessage());
            return false;
        }
    }
    
    // Helper method for sending emails (would integrate with email service)
    private static Boolean sendEmail(String toEmail, String subject, String body) {
        try {
            HttpRequest request = new HttpRequest();
            request.setEndpoint('callout:Email_Provider/send');
            request.setMethod('POST');
            request.setHeader('Content-Type', 'application/json');
            request.setHeader('Authorization', 'Bearer {!$Credential.Email_API_Token}');
            
            Map<String, Object> emailData = new Map<String, Object>{
                'to' => toEmail,
                'subject' => subject,
                'body' => body,
                'from' => 'noreply@healthcare.com'
            };
            request.setBody(JSON.serialize(emailData));
            request.setTimeout(10000);
            
            Http http = new Http();
            HttpResponse response = http.send(request);
            
            return response.getStatusCode() == 200;
            
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Email send error: ' + e.getMessage());
            return false;
        }
    }
}
