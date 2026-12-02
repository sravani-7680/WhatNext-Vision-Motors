public class TestDriveReminderScheduler implements Schedulable {

    public void execute(SchedulableContext sc) {

        Database.executeBatch(
            new TestDriveReminderBatch(),
            200
        );

    }
}