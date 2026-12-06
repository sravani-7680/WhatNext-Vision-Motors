trigger VehicleStockTrigger on Vehicle__c (before insert, before update) {
    for (Vehicle__c vehicle : Trigger.new) {
        // Update vehicle availability based on stock
        if (vehicle.Stock_Quantity__c != null) {
            if (vehicle.Stock_Quantity__c > 0) {
                vehicle.Availability__c = 'Available';
            } else {
                vehicle.Availability__c = 'Out of Stock';
            }
        }

        // Reset low-stock alert when stock is replenished above threshold
        if (vehicle.Stock_Quantity__c != null &&
            vehicle.Low_Stock_Threshold__c != null &&
            vehicle.Stock_Quantity__c > vehicle.Low_Stock_Threshold__c) {
            vehicle.Low_Stock_Alert_Sent__c = false;
        }
    }
}
