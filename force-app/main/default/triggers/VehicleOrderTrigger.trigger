trigger VehicleOrderTrigger on Vehicle_Order__c (before insert, before update, after insert, after update) {
    if (Trigger.isBefore) {
        if (Trigger.isInsert) {
            // Total requested per vehicle vs. locked stock; excess orders are rejected
            VehicleInventoryService.reserveOnInsert(Trigger.new);
            VehicleOrderTriggerHandler.assignNearestDealer(Trigger.new);
        } else if (Trigger.isUpdate) {
            // Cancellation, reactivation and vehicle reassignment
            VehicleInventoryService.reserveOnUpdate(Trigger.new, Trigger.oldMap);

            List<Vehicle_Order__c> customerChanged = new List<Vehicle_Order__c>();
            for (Vehicle_Order__c ord : Trigger.new) {
                Vehicle_Order__c oldOrd = Trigger.oldMap.get(ord.Id);
                if (ord.Customer__c != oldOrd.Customer__c && ord.Dealer__c == null) {
                    customerChanged.add(ord);
                }
            }
            if (!customerChanged.isEmpty()) {
                VehicleOrderTriggerHandler.assignNearestDealer(customerChanged);
            }
        }
    } else if (Trigger.isAfter) {
        if (Trigger.isInsert) {
            VehicleInventoryService.applyStockChangesOnInsert(Trigger.new);
        } else if (Trigger.isUpdate) {
            VehicleInventoryService.applyStockChangesOnUpdate(Trigger.new, Trigger.oldMap);
        }
    }
}