/**
 * Confirms Pending orders only as far as stock allows.
 *  - Only Pending orders are touched. Confirmed / Cancelled (and any other status) are never modified.
 *  - A Pending order that already holds a unit (Inventory_Reserved__c = true) is confirmed without
 *    consuming more stock.
 *  - A waitlisted Pending order (Inventory_Reserved__c = false) is confirmed only while stock remains;
 *    oldest orders (Order_Date__c, then CreatedDate) are served first. Remaining orders stay Pending.
 *  - The batch only changes the status. The unit is deducted by VehicleOrderTrigger ->
 *    VehicleInventoryService, so stock can never be deducted twice.
 *  - Order-processing notification: when the run processed at least one Pending order, finish() sends
 *    ONE summary e-mail (confirmed / still pending) to the user who scheduled the job.
 */
public class VehicleOrderStatusBatch implements Database.Batchable<SObject>, Database.Stateful {

    private static final Integer MAX_LISTED_ORDERS = 50;

    // Totals kept across all execute() chunks (Database.Stateful)
    private Integer confirmedCount = 0;
    private Integer stillPendingCount = 0;
    private List<String> confirmedOrderNames = new List<String>();

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id
            FROM Vehicle_Order__c
            WHERE Vehicle__c != null
            AND Order_Status__c = 'Pending'
            ORDER BY Vehicle__c, Order_Date__c ASC NULLS LAST, CreatedDate ASC, Id ASC
        ]);
    }

    public void execute(Database.BatchableContext bc, List<SObject> scope) {
        Set<Id> orderIds = new Map<Id, SObject>(scope).keySet();

        // Allocation order (FOR UPDATE cannot be combined with ORDER BY, so this is a separate query)
        List<Vehicle_Order__c> ordered = [
            SELECT Id
            FROM Vehicle_Order__c
            WHERE Id IN :orderIds
            ORDER BY Vehicle__c, Order_Date__c ASC NULLS LAST, CreatedDate ASC, Id ASC
        ];

        // Lock the orders and re-read their current state (they may have changed since start())
        Map<Id, Vehicle_Order__c> current = new Map<Id, Vehicle_Order__c>([
            SELECT Id, Name, Order_Status__c, Vehicle__c, Inventory_Reserved__c
            FROM Vehicle_Order__c
            WHERE Id IN :orderIds
            FOR UPDATE
        ]);

        Set<Id> vehicleIds = new Set<Id>();
        for (Vehicle_Order__c ord : current.values()) {
            if (ord.Vehicle__c != null) {
                vehicleIds.add(ord.Vehicle__c);
            }
        }
        Map<Id, Vehicle__c> vehicles = VehicleInventoryService.lockVehicles(vehicleIds);

        Map<Id, Decimal> available = new Map<Id, Decimal>();
        for (Vehicle__c vehicle : vehicles.values()) {
            Decimal stock = vehicle.Stock_Quantity__c;
            if (stock == null) {
                stock = 0;
            }
            available.put(vehicle.Id, stock);
        }

        List<Vehicle_Order__c> toConfirm = new List<Vehicle_Order__c>();
        Map<Id, String> namesById = new Map<Id, String>();
        Integer eligibleCount = 0;
        for (Vehicle_Order__c snapshot : ordered) {
            Vehicle_Order__c ord = current.get(snapshot.Id);
            if (ord == null
                || ord.Vehicle__c == null
                || ord.Order_Status__c != VehicleInventoryService.STATUS_PENDING) {
                continue; // no longer an eligible Pending order
            }
            eligibleCount++;
            namesById.put(ord.Id, ord.Name);

            Boolean canConfirm = false;
            if (ord.Inventory_Reserved__c == true) {
                canConfirm = true; // unit already held, nothing more to allocate
            } else {
                Decimal remaining = available.get(ord.Vehicle__c);
                if (remaining != null && remaining >= 1) {
                    available.put(ord.Vehicle__c, remaining - 1);
                    canConfirm = true;
                }
            }

            if (canConfirm) {
                toConfirm.add(new Vehicle_Order__c(
                    Id = ord.Id,
                    Order_Status__c = VehicleInventoryService.STATUS_CONFIRMED
                ));
            }
        }

        Integer confirmedInChunk = 0;
        if (!toConfirm.isEmpty()) {
            // Partial success: an order the trigger refuses simply stays Pending
            List<Database.SaveResult> results = Database.update(toConfirm, false);
            for (Integer i = 0; i < results.size(); i++) {
                if (results[i].isSuccess()) {
                    confirmedInChunk++;
                    if (confirmedOrderNames.size() < MAX_LISTED_ORDERS) {
                        confirmedOrderNames.add(namesById.get(toConfirm[i].Id));
                    }
                } else {
                    System.debug(LoggingLevel.WARN, 'Order ' + toConfirm[i].Id
                        + ' left Pending: ' + results[i].getErrors()[0].getMessage());
                }
            }
        }

        confirmedCount += confirmedInChunk;
        stillPendingCount += (eligibleCount - confirmedInChunk);
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Vehicle Order Status Batch Completed');
        sendSummary(confirmedCount, stillPendingCount, confirmedOrderNames);
    }

    /**
     * Order-processing notification. Returns true when an e-mail was accepted for delivery.
     * Nothing is sent when the run had no Pending orders to process (avoids a daily empty e-mail).
     * Never throws: a mail problem must not fail the batch.
     */
    @TestVisible
    private static Boolean sendSummary(Integer confirmed, Integer stillPending, List<String> confirmedNames) {
        if (confirmed + stillPending == 0) {
            return false;
        }

        String body = 'Vehicle order processing summary\n\n'
            + 'Orders confirmed (stock available): ' + confirmed + '\n'
            + 'Orders still Pending (waiting for stock): ' + stillPending + '\n';

        if (confirmedNames != null && !confirmedNames.isEmpty()) {
            body += '\nConfirmed orders:\n' + String.join(confirmedNames, '\n');
            if (confirmed > confirmedNames.size()) {
                body += '\n... and ' + (confirmed - confirmedNames.size()) + ' more';
            }
        }
        body += '\n\nWhatNext Vision Motors';

        Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
        email.setToAddresses(new List<String>{ UserInfo.getUserEmail() });
        email.setSubject('WhatNext Vision Motors - Order Processing Summary');
        email.setPlainTextBody(body);

        try {
            List<Messaging.SendEmailResult> results =
                Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ email }, false);
            return !results.isEmpty() && results[0].isSuccess();
        } catch (Exception ex) {
            System.debug(LoggingLevel.WARN, 'Order summary e-mail failed: ' + ex.getMessage());
            return false;
        }
    }
}
