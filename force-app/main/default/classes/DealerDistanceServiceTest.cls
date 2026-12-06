@isTest
public class DealerDistanceServiceTest {

    @isTest
    static void testNullCustomerId() {
        List<DealerDistanceService.DealerDistanceResult> results =
            DealerDistanceService.getDealerDistances(null);
        System.assertEquals(0, results.size(), 'Null customerId should return an empty list.');
    }

    @isTest
    static void testCustomerWithoutLocation() {
        Account customer = new Account(Name = 'Test Customer');
        insert customer;

        List<DealerDistanceService.DealerDistanceResult> results =
            DealerDistanceService.getDealerDistances(customer.Id);

        System.assertEquals(0, results.size());
    }

    @isTest
    static void testDealerDistancesWithLocation() {
        Account customer = new Account(
            Name = 'Customer With Location',
            Customer_Location__Latitude__s = 14.6810,
            Customer_Location__Longitude__s = 77.6000
        );
        insert customer;

        Dealer__c dealer1 = new Dealer__c(
            Name = 'Nearby Dealer',
            City__c = 'Anantapur',
            Address__c = 'Main Road',
            Dealer_Location__Latitude__s = 14.6819,
            Dealer_Location__Longitude__s = 77.6006
        );

        Dealer__c dealer2 = new Dealer__c(
            Name = 'Far Dealer',
            City__c = 'Bangalore',
            Address__c = 'Central Road',
            Dealer_Location__Latitude__s = 15.0000,
            Dealer_Location__Longitude__s = 78.0000
        );

        insert new List<Dealer__c>{ dealer1, dealer2 };

        Test.startTest();
        List<DealerDistanceService.DealerDistanceResult> results =
            DealerDistanceService.getDealerDistances(customer.Id);
        Test.stopTest();

        System.assertEquals(2, results.size());
        System.assertEquals('Nearby Dealer', results[0].dealerName, 'The nearest dealer should appear first.');
        System.assert(results[0].distanceInKm >= 0, 'Distance should not be negative.');
        System.assertNotEquals(null, results[1].distanceInKm);
    }
}
