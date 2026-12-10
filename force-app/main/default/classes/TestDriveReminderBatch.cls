/**
 * Daily reminder for test drives happening on the NEXT CALENDAR DAY.
 *  - Intended to run once a day at 8:00 AM (see TestDriveReminderScheduler.scheduleDaily()).
 *  - Window = [tomorrow 00:00:00, day-after-tomorrow 00:00:00) in the running user's time zone,
 *    i.e. the time zone of the user who scheduled the job.
 *  - Reminder_Sent__c prevents duplicates; it is only set after the e-mail was accepted.
 *  - Contacts without an e-mail address are skipped (and not flagged as reminded).
 */
public class TestDriveReminderBatch
    implements Database.Batchable<SObject> {

    private final Date baseDate;

    public TestDriveReminderBatch() {
        this(null);
    }

    /** baseDate = "today" for the run (null = Date.today()); mainly useful for tests / re-runs. */
    public TestDriveReminderBatch(Date baseDate) {
        this.baseDate = baseDate;
    }

    public Database.QueryLocator start(
        Database.BatchableContext bc
    ) {
        Date today = baseDate != null ? baseDate : Date.today();
        // Datetime.newInstance(Date, Time) is interpreted in the running user's time zone
        Datetime windowStart = Datetime.newInstance(today.addDays(1), Time.newInstance(0, 0, 0, 0));
        Datetime windowEnd = Datetime.newInstance(today.addDays(2), Time.newInstance(0, 0, 0, 0));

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
            AND Scheduled_Date__c >= :windowStart
            AND Scheduled_Date__c < :windowEnd
            AND Customer__c != null
        ]);
    }

    public void execute(
        Database.BatchableContext bc,
        List<SObject> scope
    ) {
        // Lock the records and drop any that were reminded / cancelled since start() (duplicate protection)
        Set<Id> candidateIds = new Map<Id, SObject>(scope).keySet();
        Set<Id> stillEligible = new Map<Id, Test_Drive__c>([
            SELECT Id
            FROM Test_Drive__c
            WHERE Id IN :candidateIds
            AND Reminder_Sent__c = false
            AND Status__c = 'Scheduled'
            FOR UPDATE
        ]).keySet();

        List<Messaging.SingleEmailMessage> emails =
            new List<Messaging.SingleEmailMessage>();

        List<Test_Drive__c> relatedRecords =
            new List<Test_Drive__c>();

        for (SObject record : scope) {

            Test_Drive__c testDrive =
                (Test_Drive__c) record;

            if (!stillEligible.contains(testDrive.Id)) {
                continue;
            }

            if (testDrive.Customer__r == null
                || String.isBlank(testDrive.Customer__r.Email)) {
                System.debug(LoggingLevel.WARN,
                    'Reminder skipped, customer has no e-mail: ' + testDrive.Id);
                continue;
            }

            String vehicleName = testDrive.Vehicle__r != null
                ? testDrive.Vehicle__r.Name
                : 'your selected vehicle';
            // format() renders in the running user's time zone
            String whenText = testDrive.Scheduled_Date__c.format('EEEE, d MMM yyyy h:mm a z');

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
                ',\n\nThis is a reminder for your vehicle test drive tomorrow.' +
                '\nVehicle: ' + vehicleName +
                '\nScheduled Date: ' + whenText +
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