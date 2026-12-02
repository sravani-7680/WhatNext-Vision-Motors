public class VehicleStockAlertBatch
    implements Database.Batchable<SObject> {

    public Database.QueryLocator start(
        Database.BatchableContext bc
    ) {
        return Database.getQueryLocator([
            SELECT Id, Name, Brand__c, Model__c,
                   Stock_Quantity__c,
                   Low_Stock_Threshold__c,
                   Low_Stock_Alert_Sent__c
            FROM Vehicle__c
            WHERE Low_Stock_Threshold__c != null
            AND Low_Stock_Alert_Sent__c = false
        ]);
    }

    public void execute(
        Database.BatchableContext bc,
        List<SObject> scope
    ) {
        List<String> vehicleDetails = new List<String>();
        List<Vehicle__c> alertedVehicles =
            new List<Vehicle__c>();

        for (SObject record : scope) {

            Vehicle__c vehicle = (Vehicle__c) record;

            Decimal stock = vehicle.Stock_Quantity__c;
            Decimal threshold = vehicle.Low_Stock_Threshold__c;

            if (stock == null || stock <= threshold) {

                vehicleDetails.add(
                    vehicle.Name +
                    ' | Brand: ' + vehicle.Brand__c +
                    ' | Model: ' + vehicle.Model__c +
                    ' | Current Stock: ' + String.valueOf(stock) +
                    ' | Threshold: ' + String.valueOf(threshold)
                );

                alertedVehicles.add(vehicle);
            }
        }

        if (!vehicleDetails.isEmpty()) {

            Messaging.SingleEmailMessage email =
                new Messaging.SingleEmailMessage();

            email.setToAddresses(
                new List<String>{UserInfo.getUserEmail()}
            );

            email.setSubject(
                'WhatNext Vision Motors - Low Stock Alert'
            );

            email.setPlainTextBody(
                'The following vehicles need replenishment:\n\n' +
                String.join(vehicleDetails, '\n\n')
            );

            Messaging.SendEmailResult[] results =
                Messaging.sendEmail(
                    new List<Messaging.SingleEmailMessage>{email}
                );

            if (results[0].isSuccess()) {

                for (Vehicle__c vehicle : alertedVehicles) {
                    vehicle.Low_Stock_Alert_Sent__c = true;
                }

                update alertedVehicles;
            }
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Vehicle Stock Alert Batch Completed');
    }
}