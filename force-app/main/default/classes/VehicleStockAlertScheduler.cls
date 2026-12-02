public class VehicleStockAlertScheduler implements Schedulable {

    public void execute(SchedulableContext sc) {

        Database.executeBatch(
            new VehicleStockAlertBatch(),
            200
        );
    }
}