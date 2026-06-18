@isTest
private class AppointmentTriggerHandler_Test {
    
    @TestSetup
    static void setup() {
        // Create test patients
        List<Patient__c> patients = new List<Patient__c>();
        for (Integer i = 0; i < 250; i++) {
            patients.add(new Patient__c(
                Name = 'Patient ' + i,
                Email__c = 'patient' + i + '@test.com',
                Phone_Number__c = '555-000-' + String.valueOf(1000 + i).substring(1)
            ));
        }
        insert patients;
        
        // Create test doctors
        List<Doctor__c> doctors = new List<Doctor__c>();
        for (Integer i = 0; i < 10; i++) {
            doctors.add(new Doctor__c(
                Name = 'Dr. Smith ' + i,
                Specialization__c = (i < 5 ? 'Cardiology' : 'Dermatology'),
                Availability_Status__c = (i < 8 ? 'Available' : 'Unavailable'),
                License_Number__c = 'LIC' + String.valueOf(10000 + i)
            ));
        }
        insert doctors;
    }
    
    @isTest
    static void beforeInsert_setsDefaults_bulk() {
        List<Patient__c> patients = [SELECT Id FROM Patient__c LIMIT 220];
        List<Doctor__c> availableDoctors = [SELECT Id FROM Doctor__c WHERE Availability_Status__c = 'Available' LIMIT 8];
        
        List<Appointment__c> appointments = new List<Appointment__c>();
        for (Integer i = 0; i < 220; i++) {
            appointments.add(new Appointment__c(
                Patient__c = patients[i].Id,
                Doctor__c = availableDoctors[Math.mod(i, availableDoctors.size())].Id,
                Appointment_Date__c = Date.today().addDays(i + 1),
                Appointment_Time__c = '09:00'
            ));
        }
        
        Test.startTest();
        insert appointments;
        Test.stopTest();
        
        List<Appointment__c> inserted = [SELECT Id, Status__c FROM Appointment__c];
        Assert.areEqual(220, inserted.size(), 'All appointments should be inserted');
        
        for (Appointment__c apt : inserted) {
            Assert.areEqual('Scheduled', apt.Status__c, 'Default status should be Scheduled');
        }
    }
    
    @isTest
    static void beforeInsert_validatesAvailableDoctor() {
        Patient__c patient = [SELECT Id FROM Patient__c LIMIT 1];
        Doctor__c unavailableDoctor = [SELECT Id FROM Doctor__c WHERE Availability_Status__c = 'Unavailable' LIMIT 1];
        
        Appointment__c appointment = new Appointment__c(
            Patient__c = patient.Id,
            Doctor__c = unavailableDoctor.Id,
            Appointment_Date__c = Date.today().addDays(1)
        );
        
        Test.startTest();
        Database.SaveResult result = Database.insert(appointment, false);
        Test.stopTest();
        
        Assert.isFalse(result.isSuccess(), 'Insert should fail for unavailable doctor');
        Assert.isTrue(result.getErrors()[0].getMessage().contains('not available'), 'Error should mention doctor availability');
    }
    
    @isTest
    static void beforeInsert_validatesFutureDate() {
        Patient__c patient = [SELECT Id FROM Patient__c LIMIT 1];
        Doctor__c doctor = [SELECT Id FROM Doctor__c WHERE Availability_Status__c = 'Available' LIMIT 1];
        
        Appointment__c appointment = new Appointment__c(
            Patient__c = patient.Id,
            Doctor__c = doctor.Id,
            Appointment_Date__c = Date.today().addDays(-1)
        );
        
        Test.startTest();
        Database.SaveResult result = Database.insert(appointment, false);
        Test.stopTest();
        
        Assert.isFalse(result.isSuccess(), 'Insert should fail for past date');
        Assert.isTrue(result.getErrors()[0].getMessage().contains('future'), 'Error should mention future date requirement');
    }
    
    @isTest
    static void beforeUpdate_preventsStatusChangeFromCompleted() {
        Patient__c patient = [SELECT Id FROM Patient__c LIMIT 1];
        Doctor__c doctor = [SELECT Id FROM Doctor__c WHERE Availability_Status__c = 'Available' LIMIT 1];
        
        Appointment__c appointment = new Appointment__c(
            Patient__c = patient.Id,
            Doctor__c = doctor.Id,
            Appointment_Date__c = Date.today().addDays(1),
            Status__c = 'Completed'
        );
        insert appointment;
        
        appointment.Status__c = 'Cancelled';
        
        Test.startTest();
        Database.SaveResult result = Database.update(appointment, false);
        Test.stopTest();
        
        Assert.isFalse(result.isSuccess(), 'Update should fail when changing from Completed');
        Assert.isTrue(result.getErrors()[0].getMessage().contains('Completed'), 'Error should mention completed status');
    }
    
    @isTest
    static void afterInsert_sendsConfirmationNotification_bulk() {
        List<Patient__c> patients = [SELECT Id, Name, Email__c FROM Patient__c LIMIT 200];
        List<Doctor__c> doctors = [SELECT Id, Name FROM Doctor__c WHERE Availability_Status__c = 'Available'];
        
        List<Appointment__c> appointments = new List<Appointment__c>();
        for (Integer i = 0; i < 200; i++) {
            appointments.add(new Appointment__c(
                Patient__c = patients[i].Id,
                Doctor__c = doctors[Math.mod(i, doctors.size())].Id,
                Appointment_Date__c = Date.today().addDays(i + 1),
                Appointment_Time__c = '10:00'
            ));
        }
        
        Test.startTest();
        insert appointments;
        Test.stopTest();
        
        List<Task> tasks = [SELECT Id, Subject, WhatId, ActivityDate FROM Task WHERE Subject LIKE '%Appointment confirmation%'];
        Assert.areEqual(200, tasks.size(), 'Should create one confirmation task per appointment');
        
        for (Task t : tasks) {
            Assert.areEqual(Date.today(), t.ActivityDate, 'Task should be due today');
        }
    }
    
    @isTest
    static void afterUpdate_sendsReminderWhenStatusChanged_bulk() {
        List<Patient__c> patients = [SELECT Id FROM Patient__c LIMIT 150];
        List<Doctor__c> doctors = [SELECT Id FROM Doctor__c WHERE Availability_Status__c = 'Available'];
        
        List<Appointment__c> appointments = new List<Appointment__c>();
        for (Integer i = 0; i < 150; i++) {
            appointments.add(new Appointment__c(
                Patient__c = patients[i].Id,
                Doctor__c = doctors[Math.mod(i, doctors.size())].Id,
                Appointment_Date__c = Date.today().addDays(2),
                Status__c = 'Scheduled'
            ));
        }
        insert appointments;
        
        for (Appointment__c apt : appointments) {
            apt.Status__c = 'Confirmed';
        }
        
        Test.startTest();
        update appointments;
        Test.stopTest();
        
        List<Task> reminderTasks = [SELECT Id, Subject, WhatId FROM Task WHERE Subject LIKE '%status changed%'];
        Assert.areEqual(150, reminderTasks.size(), 'Should create reminder task for each status change');
    }
    
    @isTest
    static void bulkProcessing_governorLimitCompliance() {
        List<Patient__c> patients = [SELECT Id FROM Patient__c];
        List<Doctor__c> doctors = [SELECT Id FROM Doctor__c WHERE Availability_Status__c = 'Available'];
        
        List<Appointment__c> appointments = new List<Appointment__c>();
        for (Integer i = 0; i < 250; i++) {
            appointments.add(new Appointment__c(
                Patient__c = patients[i].Id,
                Doctor__c = doctors[Math.mod(i, doctors.size())].Id,
                Appointment_Date__c = Date.today().addDays(i + 1)
            ));
        }
        
        Test.startTest();
        Integer queriesBefore = Limits.getQueries();
        Integer dmlBefore = Limits.getDmlStatements();
        
        insert appointments;
        
        Integer queriesAfter = Limits.getQueries();
        Integer dmlAfter = Limits.getDmlStatements();
        Test.stopTest();
        
        Integer queriesUsed = queriesAfter - queriesBefore;
        Integer dmlUsed = dmlAfter - dmlBefore;
        
        Assert.isTrue(queriesUsed <= 5, 'Should use minimal SOQL queries: ' + queriesUsed);
        Assert.isTrue(dmlUsed <= 3, 'Should use minimal DML statements: ' + dmlUsed);
    }
    
    @isTest
    static void recursionPrevention_worksCorrectly() {
        Patient__c patient = [SELECT Id FROM Patient__c LIMIT 1];
        Doctor__c doctor = [SELECT Id FROM Doctor__c WHERE Availability_Status__c = 'Available' LIMIT 1];
        
        Appointment__c appointment = new Appointment__c(
            Patient__c = patient.Id,
            Doctor__c = doctor.Id,
            Appointment_Date__c = Date.today().addDays(1)
        );
        insert appointment;
        
        // Simulate multiple updates that could cause recursion
        Test.startTest();
        appointment.Notes__c = 'First update';
        update appointment;
        
        appointment.Notes__c = 'Second update';
        update appointment;
        Test.stopTest();
        
        // Should complete without recursion errors
        Appointment__c finalRecord = [SELECT Notes__c FROM Appointment__c WHERE Id = :appointment.Id];
        Assert.areEqual('Second update', finalRecord.Notes__c, 'Final update should be preserved');
    }
    
    @isTest
    static void edgeCases_nullValues() {
        Patient__c patient = [SELECT Id FROM Patient__c LIMIT 1];
        Doctor__c doctor = [SELECT Id FROM Doctor__c WHERE Availability_Status__c = 'Available' LIMIT 1];
        
        Appointment__c appointment = new Appointment__c(
            Patient__c = patient.Id,
            Doctor__c = doctor.Id,
            Appointment_Date__c = Date.today().addDays(1),
            Appointment_Time__c = null
        );
        
        Test.startTest();
        insert appointment;
        Test.stopTest();
        
        Appointment__c inserted = [SELECT Status__c FROM Appointment__c WHERE Id = :appointment.Id];
        Assert.areEqual('Scheduled', inserted.Status__c, 'Should set default status even with null values');
    }
}
