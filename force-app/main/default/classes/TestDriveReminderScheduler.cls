public class TestDriveReminderScheduler implements Schedulable {

    public static final String JOB_NAME = 'Test Drive Reminder - Daily 8 AM';
    // Seconds Minutes Hours DayOfMonth Month DayOfWeek -> every day at 08:00 (scheduling user's time zone)
    public static final String CRON_EXPRESSION = '0 0 8 * * ?';

    /** Schedules the reminder batch to run every day at 8:00 AM. */
    public static Id scheduleDaily() {
        return scheduleDaily(JOB_NAME);
    }

    /** Same schedule under a custom job name (lets unit tests avoid clashing with the real job). */
    public static Id scheduleDaily(String jobName) {
        return System.schedule(jobName, CRON_EXPRESSION, new TestDriveReminderScheduler());
    }

    public void execute(SchedulableContext sc) {

        Database.executeBatch(
            new TestDriveReminderBatch(),
            200
        );

    }
}
