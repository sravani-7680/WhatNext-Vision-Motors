public class VehicleOrderStatusScheduler implements Schedulable {

    public void execute(SchedulableContext sc) {

        Database.executeBatch(
            new VehicleOrderStatusBatch(),
            200
        );

    }
}