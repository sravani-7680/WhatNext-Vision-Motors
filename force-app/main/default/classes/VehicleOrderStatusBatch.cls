public class VehicleOrderStatusBatch
    implements Database.Batchable<SObject> {

    public Database.QueryLocator start(
        Database.BatchableContext bc
    ) {
        return Database.getQueryLocator([
            SELECT Id,
                   Order_Status__c,
                   Vehicle__c,
                   Vehicle__r.Stock_Quantity__c
            FROM Vehicle_Order__c
            WHERE Vehicle__c != null
        ]);
    }

    public void execute(
        Database.BatchableContext bc,
        List<SObject> scope
    ) {
        List<Vehicle_Order__c> ordersToUpdate =
            new List<Vehicle_Order__c>();

        for (SObject record : scope) {
            Vehicle_Order__c ord =
                (Vehicle_Order__c) record;

            Decimal stock =
                ord.Vehicle__r.Stock_Quantity__c;

            String newStatus;

            if (stock != null && stock > 0) {
                newStatus = 'Confirmed';
            } else {
                newStatus = 'Pending';
            }

            if (ord.Order_Status__c != newStatus) {
                ordersToUpdate.add(
                    new Vehicle_Order__c(
                        Id = ord.Id,
                        Order_Status__c = newStatus
                    )
                );
            }
        }

        if (!ordersToUpdate.isEmpty()) {
            update ordersToUpdate;
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Vehicle Order Status Batch Completed');
    }
}