public with sharing class AppointmentTriggerHandler extends TriggerHandler {

    protected override void beforeInsert() {
        validateAppointmentData((List<Appointment__c>) Trigger.new);
        setDefaultValues((List<Appointment__c>) Trigger.new);
        preventDoubleBooking((List<Appointment__c>) Trigger.new, null);
    }

    protected override void beforeUpdate() {
        validateAppointmentData((List<Appointment__c>) Trigger.new);
        preventPastAppointmentUpdates((List<Appointment__c>) Trigger.new, (Map<Id, Appointment__c>) Trigger.oldMap);
        preventDoubleBooking((List<Appointment__c>) Trigger.new, (Map<Id, Appointment__c>) Trigger.oldMap);
    }

    protected override void afterInsert() {
        sendConfirmationNotifications((List<Appointment__c>) Trigger.new);
        updateDoctorSchedule((List<Appointment__c>) Trigger.new);
    }

    protected override void afterUpdate() {
        handleStatusChanges((List<Appointment__c>) Trigger.new, (Map<Id, Appointment__c>) Trigger.oldMap);
        updateDoctorSchedule((List<Appointment__c>) Trigger.new);
    }

    private static void validateAppointmentData(List<Appointment__c> appointments) {
        for (Appointment__c apt : appointments) {
            // Validate appointment is in the future
            if (apt.Appointment_Date__c != null && apt.Appointment_Date__c < Date.today()) {
                apt.Appointment_Date__c.addError('Appointment must be scheduled for a future date.');
            }

            // Validate appointment time is provided
            if (apt.Appointment_Time__c != null) {
                // Basic time validation - ensure it's during business hours (9 AM - 5 PM)
                String timeStr = apt.Appointment_Time__c;
                if (timeStr.length() >= 2) {
                    try {
                        Integer hour = Integer.valueOf(timeStr.substring(0, 2));
                        if (hour < 9 || hour > 17) {
                            apt.Appointment_Time__c.addError('Appointments can only be scheduled between 9:00 AM and 5:00 PM.');
                        }
                    } catch (Exception e) {
                        apt.Appointment_Time__c.addError('Please provide a valid time format.');
                    }
                }
            }

            // Validate required fields
            if (apt.Patient__c == null) {
                apt.Patient__c.addError('Patient is required for all appointments.');
            }
            if (apt.Doctor__c == null) {
                apt.Doctor__c.addError('Doctor is required for all appointments.');
            }
        }
    }

    private static void setDefaultValues(List<Appointment__c> appointments) {
        for (Appointment__c apt : appointments) {
            if (String.isBlank(apt.Status__c)) {
                apt.Status__c = 'Scheduled';
            }

            // Auto-calculate End_Time__c based on Start_Time__c and Duration_Minutes__c
            if (apt.Start_Time__c != null && apt.Duration_Minutes__c != null) {
                try {
                    Time startTime = apt.Start_Time__c.time();
                    Integer durationMinutes = Integer.valueOf(apt.Duration_Minutes__c);

                    Integer startTotalSeconds = (startTime.hour() * 3600) + (startTime.minute() * 60) + startTime.second();
                    Integer endTotalSeconds   = startTotalSeconds + (durationMinutes * 60);

                    Integer endHours   = Math.mod(endTotalSeconds / 3600, 24);
                    Integer endMinutes = Math.mod(endTotalSeconds, 3600) / 60;
                    Integer endSeconds = Math.mod(endTotalSeconds, 60);

                    Date baseDate = apt.Appointment_Date__c != null ? apt.Appointment_Date__c : Date.today();
                    apt.End_Time__c = DateTime.newInstance(baseDate, Time.newInstance(endHours, endMinutes, endSeconds, 0));
                } catch (Exception e) {
                    System.debug('Error calculating end time: ' + e.getMessage());
                }
            }
        }
    }

    private static void preventDoubleBooking(List<Appointment__c> newAppointments, Map<Id, Appointment__c> oldMap) {
        // Collect doctor IDs and appointment details for bulk query
        Set<Id> doctorIds = new Set<Id>();
        List<Appointment__c> appointmentsToCheck = new List<Appointment__c>();

        for (Appointment__c apt : newAppointments) {
            // Skip if missing required fields or if it's an update with no relevant changes
            if (apt.Doctor__c == null || apt.Appointment_Date__c == null || apt.Start_Time__c == null || apt.Duration_Minutes__c == null) {
                continue;
            }

            // For updates, skip if date, time, or doctor hasn't changed
            if (oldMap != null) {
                Appointment__c oldApt = oldMap.get(apt.Id);
                if (oldApt != null &&
                    apt.Doctor__c == oldApt.Doctor__c &&
                    apt.Appointment_Date__c == oldApt.Appointment_Date__c &&
                    apt.Start_Time__c == oldApt.Start_Time__c &&
                    apt.Duration_Minutes__c == oldApt.Duration_Minutes__c) {
                    continue;
                }
            }

            doctorIds.add(apt.Doctor__c);
            appointmentsToCheck.add(apt);
        }

        if (appointmentsToCheck.isEmpty()) {
            return;
        }

        // Query existing appointments for the same doctors
        List<Appointment__c> existingAppointments = [
            SELECT Id, Doctor__c, Appointment_Date__c, Start_Time__c, End_Time__c, Duration_Minutes__c
            FROM Appointment__c
            WHERE Doctor__c IN :doctorIds
            AND Status__c IN ('Scheduled', 'In Progress')
            AND Appointment_Date__c != null
            AND Start_Time__c != null
        ];

        // Group existing appointments by doctor and date for efficient lookup
        Map<String, List<Appointment__c>> existingByDoctorDate = new Map<String, List<Appointment__c>>();
        for (Appointment__c existing : existingAppointments) {
            String key = existing.Doctor__c + '_' + existing.Appointment_Date__c.format();
            if (!existingByDoctorDate.containsKey(key)) {
                existingByDoctorDate.put(key, new List<Appointment__c>());
            }
            existingByDoctorDate.get(key).add(existing);
        }

        // Check each new appointment for conflicts
        for (Appointment__c newApt : appointmentsToCheck) {
            String lookupKey = newApt.Doctor__c + '_' + newApt.Appointment_Date__c.format();
            List<Appointment__c> sameDocDate = existingByDoctorDate.get(lookupKey);

            if (sameDocDate == null) {
                continue;
            }

            // Calculate new appointment's end time
            Time newStart = newApt.Start_Time__c.time();
            Integer newDurationMinutes = Integer.valueOf(newApt.Duration_Minutes__c);
            Time newEnd = calculateEndTime(newStart, newDurationMinutes);

            // Check for overlaps with existing appointments
            for (Appointment__c existing : sameDocDate) {
                // Skip checking against itself for updates
                if (oldMap != null && existing.Id == newApt.Id) {
                    continue;
                }

                Time existingStart = existing.Start_Time__c.time();
                Time existingEnd;

                if (existing.End_Time__c != null) {
                    existingEnd = existing.End_Time__c.time();
                } else if (existing.Duration_Minutes__c != null) {
                    existingEnd = calculateEndTime(existingStart, Integer.valueOf(existing.Duration_Minutes__c));
                } else {
                    // Default 30 minutes if no end time or duration
                    existingEnd = calculateEndTime(existingStart, 30);
                }

                // Check for time overlap
                if (timesOverlap(newStart, newEnd, existingStart, existingEnd)) {
                    String errorMsg = 'Double booking detected. Doctor already has an appointment from ' +
                                    formatTime(existingStart) + ' to ' + formatTime(existingEnd) + ' on this date.';
                    newApt.Start_Time__c.addError(errorMsg);
                    break;
                }
            }
        }
    }

    private static String formatTime(Time t) {
        Integer h = t.hour();
        Integer m = t.minute();
        String period = h >= 12 ? 'PM' : 'AM';
        Integer displayHour = Math.mod(h, 12);
        if (displayHour == 0) {
            displayHour = 12;
        }
        String minuteStr = m < 10 ? '0' + m : String.valueOf(m);
        return displayHour + ':' + minuteStr + ' ' + period;
    }

    private static Time calculateEndTime(Time startTime, Integer durationMinutes) {
        try {
            Integer startTotalSeconds = (startTime.hour() * 3600) + (startTime.minute() * 60) + startTime.second();
            Integer endTotalSeconds   = startTotalSeconds + (durationMinutes * 60);

            Integer endHours   = Math.mod(endTotalSeconds / 3600, 24);
            Integer endMinutes = Math.mod(endTotalSeconds, 3600) / 60;
            Integer endSeconds = Math.mod(endTotalSeconds, 60);

            return Time.newInstance(endHours, endMinutes, endSeconds, 0);
        } catch (Exception e) {
            return Time.newInstance(startTime.hour(), startTime.minute() + 30, 0, 0);
        }
    }

    private static Boolean timesOverlap(Time start1, Time end1, Time start2, Time end2) {
        // Convert times to comparable integers (minutes since midnight)
        Integer start1Minutes = start1.hour() * 60 + start1.minute();
        Integer end1Minutes   = end1.hour() * 60 + end1.minute();
        Integer start2Minutes = start2.hour() * 60 + start2.minute();
        Integer end2Minutes   = end2.hour() * 60 + end2.minute();

        // Handle overnight appointments (end time less than start time)
        if (end1Minutes < start1Minutes) {
            end1Minutes += 24 * 60;
        }
        if (end2Minutes < start2Minutes) {
            end2Minutes += 24 * 60;
        }

        // Check for overlap: start1 < end2 AND start2 < end1
        return start1Minutes < end2Minutes && start2Minutes < end1Minutes;
    }

    private static void preventPastAppointmentUpdates(List<Appointment__c> newAppointments, Map<Id, Appointment__c> oldMap) {
        for (Appointment__c apt : newAppointments) {
            Appointment__c oldApt = oldMap.get(apt.Id);
            if (oldApt.Appointment_Date__c != null && oldApt.Appointment_Date__c < Date.today()) {
                if (apt.Status__c != oldApt.Status__c && apt.Status__c == 'Cancelled') {
                    // Allow cancellation of past appointments
                    continue;
                }
                apt.addError('Cannot modify past appointments except to cancel them.');
            }
        }
    }

    private static void sendConfirmationNotifications(List<Appointment__c> appointments) {
        List<Id> patientIds = new List<Id>();
        for (Appointment__c apt : appointments) {
            if (apt.Patient__c != null) {
                patientIds.add(apt.Patient__c);
            }
        }

        if (!patientIds.isEmpty()) {
            Map<Id, Contact> patientsMap = new Map<Id, Contact>(
                [SELECT Id, Name FROM Contact WHERE Id IN :patientIds]
            );

            List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
            for (Appointment__c apt : appointments) {
                Contact patient = patientsMap.get(apt.Patient__c);
                if (patient != null) {
                    Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
                    email.setToAddresses(new String[]{'patient@example.com'});
                    email.setSubject('Appointment Confirmation');
                    String appointmentDetails = 'Date: ' + (apt.Appointment_Date__c != null ? apt.Appointment_Date__c.format() : 'TBD');
                    if (apt.Appointment_Time__c != null) {
                        appointmentDetails += ', Time: ' + apt.Appointment_Time__c;
                    }
                    email.setPlainTextBody('Your appointment has been scheduled. ' + appointmentDetails);
                    emails.add(email);
                }
            }

            if (!emails.isEmpty() && Limits.getEmailInvocations() < Limits.getLimitEmailInvocations()) {
                try {
                    Messaging.sendEmail(emails);
                } catch (Exception e) {
                    System.debug('Failed to send appointment confirmations: ' + e.getMessage());
                }
            }
        }
    }

    private static void updateDoctorSchedule(List<Appointment__c> appointments) {
        Set<Id> doctorIds = new Set<Id>();
        for (Appointment__c apt : appointments) {
            if (apt.Doctor__c != null) {
                doctorIds.add(apt.Doctor__c);
            }
        }

        if (!doctorIds.isEmpty()) {
            System.debug('Doctor schedules updated for ' + doctorIds.size() + ' doctors at ' + DateTime.now());
        }
    }

    private static void handleStatusChanges(List<Appointment__c> newAppointments, Map<Id, Appointment__c> oldMap) {
        List<Task> tasksToCreate = new List<Task>();

        for (Appointment__c apt : newAppointments) {
            Appointment__c oldApt = oldMap.get(apt.Id);

            // Create follow-up task when appointment is completed
            if (apt.Status__c != oldApt.Status__c && apt.Status__c == 'Completed') {
                String appointmentDetails = 'Date: ' + (apt.Appointment_Date__c != null ? apt.Appointment_Date__c.format() : 'TBD');
                if (apt.Appointment_Time__c != null) {
                    appointmentDetails += ', Time: ' + apt.Appointment_Time__c;
                }

                tasksToCreate.add(new Task(
                    WhatId = apt.Id,
                    Subject = 'Follow up on completed appointment',
                    Description = 'Follow up with patient regarding appointment on ' + appointmentDetails,
                    OwnerId = apt.Doctor__c,
                    ActivityDate = Date.today().addDays(1),
                    Priority = 'Normal',
                    Status = 'Not Started'
                ));
            }

            // Create rescheduling task when appointment is cancelled
            if (apt.Status__c != oldApt.Status__c && apt.Status__c == 'Cancelled') {
                tasksToCreate.add(new Task(
                    WhatId = apt.Id,
                    Subject = 'Reschedule cancelled appointment',
                    Description = 'Contact patient to reschedule cancelled appointment',
                    OwnerId = apt.Doctor__c,
                    ActivityDate = Date.today(),
                    Priority = 'High',
                    Status = 'Not Started'
                ));
            }
        }

        if (!tasksToCreate.isEmpty()) {
            try {
                insert tasksToCreate;
            } catch (DmlException e) {
                System.debug('Failed to create follow-up tasks: ' + e.getMessage());
            }
        }
    }
}
