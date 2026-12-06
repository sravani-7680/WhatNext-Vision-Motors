public with sharing class DealerDistanceService {

    public class DealerDistanceResult {
        @AuraEnabled public Id dealerId;
        @AuraEnabled public String dealerName;
        @AuraEnabled public String city;
        @AuraEnabled public String address;
        @AuraEnabled public Decimal distanceInKm;
    }

    @AuraEnabled(cacheable=true)
    public static List<DealerDistanceResult> getDealerDistances(Id customerId) {
        List<DealerDistanceResult> results = new List<DealerDistanceResult>();

        if (customerId == null) {
            return results;
        }

        List<Account> customers = [
            SELECT Id,
                   Customer_Location__Latitude__s,
                   Customer_Location__Longitude__s
            FROM Account
            WHERE Id = :customerId
            LIMIT 1
        ];

        if (customers.isEmpty()) {
            return results;
        }

        Account customer = customers[0];
        if (customer.Customer_Location__Latitude__s == null ||
            customer.Customer_Location__Longitude__s == null) {
            return results;
        }

        Location customerLocation = Location.newInstance(
            customer.Customer_Location__Latitude__s,
            customer.Customer_Location__Longitude__s
        );

        List<Dealer__c> dealers = [
            SELECT Id, Name, City__c, Address__c,
                   Dealer_Location__Latitude__s,
                   Dealer_Location__Longitude__s
            FROM Dealer__c
            WHERE Dealer_Location__Latitude__s != null
            AND Dealer_Location__Longitude__s != null
        ];

        for (Dealer__c dealer : dealers) {
            Location dealerLocation = Location.newInstance(
                dealer.Dealer_Location__Latitude__s,
                dealer.Dealer_Location__Longitude__s
            );

            Decimal distance = Location.getDistance(
                customerLocation,
                dealerLocation,
                'km'
            );

            DealerDistanceResult item = new DealerDistanceResult();
            item.dealerId = dealer.Id;
            item.dealerName = dealer.Name;
            item.city = dealer.City__c;
            item.address = dealer.Address__c;
            item.distanceInKm = distance != null ? distance.setScale(2) : null;

            results.add(item);
        }

        results.sort(new DealerDistanceComparator());
        return results;
    }

    public class DealerDistanceComparator implements Comparator<DealerDistanceResult> {
        public Integer compare(DealerDistanceResult a, DealerDistanceResult b) {
            if (a.distanceInKm == b.distanceInKm) {
                return 0;
            }
            if (a.distanceInKm == null) {
                return 1;
            }
            if (b.distanceInKm == null) {
                return -1;
            }
            return a.distanceInKm < b.distanceInKm ? -1 : 1;
        }
    }
}
