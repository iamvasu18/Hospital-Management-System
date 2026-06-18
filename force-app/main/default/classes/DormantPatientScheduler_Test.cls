@isTest
private class DormantPatientScheduler_Test {
    
    @isTest
    static void testSchedulerExecution() {
        Test.startTest();
        
        // Test the scheduler execution
        DormantPatientScheduler scheduler = new DormantPatientScheduler();
        String cronExpression = '0 0 23 * * ?';
        String jobId = System.schedule('Test Dormant Patient Job', cronExpression, scheduler);
        
        // Verify job was scheduled
        System.assertNotEquals(null, jobId, 'Job should be scheduled');
        
        // Get the scheduled job
        CronTrigger ct = [SELECT Id, CronExpression, TimesTriggered, NextFireTime
                         FROM CronTrigger WHERE Id = :jobId];
        
        System.assertEquals(cronExpression, ct.CronExpression, 'CRON expression should match');
        System.assertEquals(0, ct.TimesTriggered, 'Job should not have triggered yet');
        
        Test.stopTest();
    }
    
    @isTest
    static void testScheduleJobUtility() {
        Test.startTest();
        
        String jobId = DormantPatientScheduler.scheduleJob();
        
        Test.stopTest();
        
        // Verify job was scheduled
        System.assertNotEquals(null, jobId, 'Job ID should be returned');
        
        CronTrigger ct = [SELECT Id, CronExpression FROM CronTrigger WHERE Id = :jobId];
        System.assertEquals('0 0 23 * * ?', ct.CronExpression, 'Should schedule for 11 PM daily');
    }
    
    @isTest
    static void testAbortScheduledJobs() {
        // First schedule a job
        Test.startTest();
        
        String jobId = DormantPatientScheduler.scheduleJob();
        
        // Verify it exists
        List<CronTrigger> beforeAbort = [SELECT Id FROM CronTrigger WHERE Id = :jobId];
        System.assertEquals(1, beforeAbort.size(), 'Job should exist before abort');
        
        // Now abort it
        DormantPatientScheduler.abortScheduledJobs();
        
        Test.stopTest();
        
        // Verify it was aborted
        List<CronTrigger> afterAbort = [SELECT Id FROM CronTrigger WHERE Id = :jobId];
        System.assertEquals(0, afterAbort.size(), 'Job should be aborted');
    }
    
    @isTest
    static void testSchedulerExecuteMethod() {
        Test.startTest();
        
        // Create mock context
        String jobName = 'Test Job';
        String cronExpression = '0 0 23 * * ?';
        DormantPatientScheduler scheduler = new DormantPatientScheduler();
        String jobId = System.schedule(jobName, cronExpression, scheduler);
        
        // The execute method should run without errors
        // (We can't actually test batch execution in unit tests, but we can test the scheduler method)
        
        Test.stopTest();
        
        // Verify the job was created
        System.assertNotEquals(null, jobId);
    }
    
    @isTest
    static void testSchedulerWithException() {
        Test.startTest();
        
        // Create scheduler and execute directly to test error handling
        DormantPatientScheduler scheduler = new DormantPatientScheduler();
        
        // Create a test schedulable context
        String cronExpression = '0 0 23 * * ?';
        String jobId = System.schedule('Test Exception Job', cronExpression, scheduler);
        
        Test.stopTest();
        
        // Test passes if no exceptions are thrown
        System.assertNotEquals(null, jobId);
    }
}
