public class TestDriveReminderBatch
    implements Database.Batchable<SObject> {

    public Database.QueryLocator start(
        Database.BatchableContext bc
    ) {
        DateTime startTime = System.now();
        DateTime endTime = startTime.addHours(24);

        return Database.getQueryLocator([
            SELECT Id,
                   Name,
                   Scheduled_Date__c,
                   Status__c,
                   Reminder_Sent__c,
                   Customer__c,
                   Customer__r.Name,
                   Customer__r.Email,
                   Vehicle__r.Name
            FROM Test_Drive__c
            WHERE Status__c = 'Scheduled'
            AND Reminder_Sent__c = false
            AND Scheduled_Date__c >= :startTime
            AND Scheduled_Date__c <= :endTime
            AND Customer__c != null
        ]);
    }

    public void execute(
        Database.BatchableContext bc,
        List<SObject> scope
    ) {
        List<Messaging.SingleEmailMessage> emails =
            new List<Messaging.SingleEmailMessage>();

        List<Test_Drive__c> relatedRecords =
            new List<Test_Drive__c>();

        for (SObject record : scope) {

            Test_Drive__c testDrive =
                (Test_Drive__c) record;

            if (String.isBlank(testDrive.Customer__r.Email)) {
                continue;
            }

            Messaging.SingleEmailMessage email =
                new Messaging.SingleEmailMessage();

            email.setToAddresses(
                new List<String>{testDrive.Customer__r.Email}
            );

            email.setSubject(
                'Your Vehicle Test Drive Reminder'
            );

            email.setPlainTextBody(
                'Hello ' + testDrive.Customer__r.Name +
                ',\n\nThis is a reminder for your vehicle test drive.' +
                '\nVehicle: ' + testDrive.Vehicle__r.Name +
                '\nScheduled Date: ' +
                String.valueOf(testDrive.Scheduled_Date__c) +
                '\n\nThank you,\nWhatNext Vision Motors'
            );

            emails.add(email);
            relatedRecords.add(testDrive);
        }

        if (!emails.isEmpty()) {

            Messaging.SendEmailResult[] results =
                Messaging.sendEmail(emails, false);

            List<Test_Drive__c> recordsToUpdate =
                new List<Test_Drive__c>();

            for (Integer i = 0; i < results.size(); i++) {

                if (results[i].isSuccess()) {

                    recordsToUpdate.add(
                        new Test_Drive__c(
                            Id = relatedRecords[i].Id,
                            Reminder_Sent__c = true
                        )
                    );
                }
            }

            if (!recordsToUpdate.isEmpty()) {
                update recordsToUpdate;
            }
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Test Drive Reminder Batch Completed');
    }
}