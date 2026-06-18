public with sharing class DormantPatientScheduler implements Schedulable {
    
    public void execute(SchedulableContext sc) {
        try {
            System.debug('Starting scheduled dormant patient batch job');
            
            // Execute the batch job with batch size of 200
            DormantPatientBatch batchJob = new DormantPatientBatch();
            Database.executeBatch(batchJob, 200);
            
            System.debug('DormantPatientBatch job queued successfully');
            
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Error starting DormantPatientBatch: ' + e.getMessage());
            System.debug(LoggingLevel.ERROR, 'Stack trace: ' + e.getStackTraceString());
            
            // Send error notification to administrators
            NotificationService.sendAdminNotification(
                'Failed to start scheduled dormant patient batch job: ' + e.getMessage(),
                true
            );
        }
    }
    
    // Utility method to schedule the job (can be called from anonymous Apex or setup)
    public static String scheduleJob() {
        // CRON expression for 11 PM daily: '0 0 23 * * ?'
        // Format: Seconds Minutes Hours Day_of_month Month Day_of_week Optional_year
        String cronExpression = '0 0 23 * * ?';
        String jobName = 'Nightly Dormant Patient Check ' + DateTime.now().format('yyyy-MM-dd HH:mm:ss');
        
        DormantPatientScheduler scheduler = new DormantPatientScheduler();
        String jobId = System.schedule(jobName, cronExpression, scheduler);
        
        System.debug('Scheduled dormant patient job with ID: ' + jobId);
        System.debug('Job will run daily at 11 PM');
        
        return jobId;
    }
    
    // Utility method to abort existing scheduled jobs
    public static void abortScheduledJobs() {
        List<CronTrigger> scheduledJobs = [SELECT Id, CronJobDetail.Name 
                                         FROM CronTrigger 
                                         WHERE CronJobDetail.Name LIKE 'Nightly Dormant Patient Check%'];
        
        for (CronTrigger job : scheduledJobs) {
            System.abortJob(job.Id);
            System.debug('Aborted scheduled job: ' + job.CronJobDetail.Name);
        }
    }
}
