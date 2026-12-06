trigger VehicleOrderTrigger on Vehicle_Order__c (before insert, before update, after insert) {
    if (Trigger.isBefore) {
        if (Trigger.isInsert) {
            VehicleOrderTriggerHandler.validateStock(Trigger.new);
            VehicleOrderTriggerHandler.assignNearestDealer(Trigger.new);
        } else if (Trigger.isUpdate) {
            List<Vehicle_Order__c> vehicleChanged = new List<Vehicle_Order__c>();
            List<Vehicle_Order__c> customerChanged = new List<Vehicle_Order__c>();

            for (Vehicle_Order__c ord : Trigger.new) {
                Vehicle_Order__c oldOrd = Trigger.oldMap.get(ord.Id);
                if (ord.Vehicle__c != oldOrd.Vehicle__c) {
                    vehicleChanged.add(ord);
                }
                if (ord.Customer__c != oldOrd.Customer__c && ord.Dealer__c == null) {
                    customerChanged.add(ord);
                }
            }

            if (!vehicleChanged.isEmpty()) {
                VehicleOrderTriggerHandler.validateStock(vehicleChanged);
            }
            if (!customerChanged.isEmpty()) {
                VehicleOrderTriggerHandler.assignNearestDealer(customerChanged);
            }
        }
    } else if (Trigger.isAfter && Trigger.isInsert) {
        VehicleOrderTriggerHandler.decrementStockOnOrder(Trigger.new);
    }
}
