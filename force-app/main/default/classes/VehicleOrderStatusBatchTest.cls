@isTest
public class VehicleOrderStatusBatchTest {

    @isTest
    static void testOrderStatusUpdateAndCancelledPreserved() {
        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Batch Test Vehicle',
            Model__c = 'Test Model',
            Stock_Quantity__c = 5
        );
        insert vehicle;

        Vehicle_Order__c pendingOrder = new Vehicle_Order__c(
            Vehicle__c = vehicle.Id,
            Order_Date__c = Date.today(),
            Order_Status__c = 'Pending'
        );

        Vehicle_Order__c cancelledOrder = new Vehicle_Order__c(
            Vehicle__c = vehicle.Id,
            Order_Date__c = Date.today(),
            Order_Status__c = 'Cancelled'
        );

        insert new List<Vehicle_Order__c>{ pendingOrder, cancelledOrder };

        Test.startTest();
        Database.executeBatch(new VehicleOrderStatusBatch(), 200);
        Test.stopTest();

        Map<Id, Vehicle_Order__c> updatedOrders = new Map<Id, Vehicle_Order__c>([
            SELECT Id, Order_Status__c
            FROM Vehicle_Order__c
            WHERE Id IN :new List<Id>{ pendingOrder.Id, cancelledOrder.Id }
        ]);

        System.assertEquals(
            'Confirmed',
            updatedOrders.get(pendingOrder.Id).Order_Status__c,
            'Pending order should be confirmed when vehicle stock is available.'
        );
        System.assertEquals(
            'Cancelled',
            updatedOrders.get(cancelledOrder.Id).Order_Status__c,
            'Cancelled order status should remain Cancelled.'
        );
        // The unit was reserved at insert: confirming must not deduct again (5 - 1 = 4)
        System.assertEquals(
            4,
            [SELECT Stock_Quantity__c FROM Vehicle__c WHERE Id = :vehicle.Id].Stock_Quantity__c,
            'Batch confirmation must not deduct stock a second time.'
        );
    }

    // 3. Stock 1, 10 waitlisted Pending orders -> exactly 1 confirmed, 9 stay Pending
    @isTest
    static void testStock1With10PendingConfirmsOnlyOne() {
        Vehicle__c vehicle = new Vehicle__c(Name = 'Scarce', Model__c = 'S1', Stock_Quantity__c = 10);
        insert vehicle;

        List<Vehicle_Order__c> orders = new List<Vehicle_Order__c>();
        for (Integer i = 0; i < 10; i++) {
            orders.add(new Vehicle_Order__c(
                Vehicle__c = vehicle.Id,
                Order_Date__c = Date.today().addDays(-i), // i = 9 is the oldest order
                Order_Status__c = 'Pending'
            ));
        }
        insert orders;

        // Put the orders on the waitlist (no unit held) and leave only 1 unit in stock
        for (Vehicle_Order__c ord : orders) {
            ord.Inventory_Reserved__c = false;
        }
        update orders;
        update new Vehicle__c(Id = vehicle.Id, Stock_Quantity__c = 1);

        Test.startTest();
        Database.executeBatch(new VehicleOrderStatusBatch(), 200);
        Test.stopTest();

        List<Vehicle_Order__c> afterOrders = [
            SELECT Id, Order_Status__c, Inventory_Reserved__c
            FROM Vehicle_Order__c
            WHERE Vehicle__c = :vehicle.Id
        ];
        Integer confirmed = 0;
        Integer pending = 0;
        for (Vehicle_Order__c ord : afterOrders) {
            if (ord.Order_Status__c == 'Confirmed') {
                confirmed++;
                System.assertEquals(true, ord.Inventory_Reserved__c, 'A confirmed order must hold its unit.');
            } else if (ord.Order_Status__c == 'Pending') {
                pending++;
                System.assertEquals(false, ord.Inventory_Reserved__c);
            }
        }
        System.assertEquals(1, confirmed, 'Only one order can be confirmed with stock = 1.');
        System.assertEquals(9, pending, 'The other 9 orders must stay Pending.');
        System.assertEquals(
            'Confirmed',
            [SELECT Order_Status__c FROM Vehicle_Order__c WHERE Id = :orders[9].Id].Order_Status__c,
            'The oldest order must be served first.'
        );
        System.assertEquals(0, [SELECT Stock_Quantity__c FROM Vehicle__c WHERE Id = :vehicle.Id].Stock_Quantity__c);

        // Running the job again must change nothing (no double confirmation, no double deduction).
        // A test method may call Test.startTest() only once, so execute() is called directly.
        List<Vehicle_Order__c> stillPending = [
            SELECT Id FROM Vehicle_Order__c
            WHERE Vehicle__c = :vehicle.Id AND Order_Status__c = 'Pending'
        ];
        new VehicleOrderStatusBatch().execute(null, stillPending);

        System.assertEquals(1, [SELECT COUNT() FROM Vehicle_Order__c WHERE Vehicle__c = :vehicle.Id AND Order_Status__c = 'Confirmed']);
        System.assertEquals(0, [SELECT Stock_Quantity__c FROM Vehicle__c WHERE Id = :vehicle.Id].Stock_Quantity__c);
    }

    // 10. Confirmed and Cancelled orders are never modified by the batch
    @isTest
    static void testTerminalAndConfirmedOrdersRemainUnchanged() {
        Vehicle__c vehicle = new Vehicle__c(Name = 'Terminal', Model__c = 'T1', Stock_Quantity__c = 5);
        insert vehicle;

        Vehicle_Order__c confirmed = new Vehicle_Order__c(Vehicle__c = vehicle.Id, Order_Date__c = Date.today(), Order_Status__c = 'Confirmed');
        Vehicle_Order__c cancelled = new Vehicle_Order__c(Vehicle__c = vehicle.Id, Order_Date__c = Date.today(), Order_Status__c = 'Cancelled');
        insert new List<Vehicle_Order__c>{ confirmed, cancelled };
        // Confirmed holds 1 unit -> stock 4. Make stock 0 to prove the batch no longer demotes Confirmed orders.
        update new Vehicle__c(Id = vehicle.Id, Stock_Quantity__c = 0);

        Test.startTest();
        Database.executeBatch(new VehicleOrderStatusBatch(), 200);
        Test.stopTest();

        System.assertEquals('Confirmed', [SELECT Order_Status__c FROM Vehicle_Order__c WHERE Id = :confirmed.Id].Order_Status__c);
        System.assertEquals('Cancelled', [SELECT Order_Status__c FROM Vehicle_Order__c WHERE Id = :cancelled.Id].Order_Status__c);
        System.assertEquals(0, [SELECT Stock_Quantity__c FROM Vehicle__c WHERE Id = :vehicle.Id].Stock_Quantity__c);
    }

    // Order-processing notification: a summary e-mail is sent when orders were processed
    @isTest
    static void testSummaryEmailIsSent() {
        Test.startTest();
        Boolean sent = VehicleOrderStatusBatch.sendSummary(2, 1, new List<String>{ 'VO-0001', 'VO-0002' });
        Integer emailInvocations = Limits.getEmailInvocations();
        Test.stopTest();

        System.assertEquals(true, sent, 'A summary e-mail should be accepted for delivery.');
        System.assertEquals(1, emailInvocations, 'Exactly one summary e-mail should be sent.');
    }

    // ... and nothing is sent when there was nothing to process
    @isTest
    static void testNoSummaryEmailWhenNothingProcessed() {
        Test.startTest();
        Boolean sent = VehicleOrderStatusBatch.sendSummary(0, 0, new List<String>());
        Integer emailInvocations = Limits.getEmailInvocations();
        Test.stopTest();

        System.assertEquals(false, sent);
        System.assertEquals(0, emailInvocations, 'No e-mail when no Pending orders were processed.');
    }

    @isTest
    static void testSchedulerRunsBatch() {
        Test.startTest();
        String jobId = System.schedule('VehicleOrderStatusSchedulerTest', '0 0 1 * * ?', new VehicleOrderStatusScheduler());
        Test.stopTest();
        System.assertNotEquals(null, jobId);
    }
}
