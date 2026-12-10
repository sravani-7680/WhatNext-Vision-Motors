/**
 * Central place for every stock reservation / release performed on behalf of Vehicle_Order__c.
 *
 * Business model
 *  - A non-cancelled order with a vehicle holds ONE unit of Vehicle__c.Stock_Quantity__c.
 *  - Vehicle_Order__c.Inventory_Reserved__c records whether that unit is currently held. It is the
 *    single source of truth, which is what prevents double deduction / double restoration.
 *  - BEFORE triggers decide (and validate) the flag. AFTER triggers apply the stock delta that is implied
 *    by the flag / vehicle transition (Trigger.oldMap vs Trigger.new). Stock is therefore only touched for
 *    records that were actually saved.
 *  - Vehicles are locked with SELECT ... FOR UPDATE so concurrent transactions cannot reserve the same units.
 *
 * Runs without sharing on purpose: inventory must be accurate regardless of who edits the order.
 */
public without sharing class VehicleInventoryService {

    public static final String STATUS_PENDING   = 'Pending';
    public static final String STATUS_CONFIRMED = 'Confirmed';
    public static final String STATUS_CANCELLED = 'Cancelled';

    public static final String MSG_OUT_OF_STOCK =
        'Order cannot be placed. This vehicle is out of stock.';
    public static final String MSG_INSUFFICIENT_STOCK =
        'Order cannot be placed. Requested quantity exceeds the available stock for this vehicle.';

    /**
     * Set to true ONLY for data-fix scripts (e.g. backfilling Inventory_Reserved__c) so the trigger
     * does not touch stock. Static, so it only lives for the current transaction.
     */
    public static Boolean bypass = false;

    // Last state applied per order in this transaction: protects against workflow / flow field-update
    // re-fires, where Trigger.oldMap still holds the ORIGINAL values and the delta would be applied twice.
    private static Map<Id, String> lastAppliedState = new Map<Id, String>();

    /** An order holds inventory when it has a vehicle and is not cancelled. */
    public static Boolean isReserving(Vehicle_Order__c ord) {
        return ord != null
            && ord.Vehicle__c != null
            && ord.Order_Status__c != STATUS_CANCELLED;
    }

    /** Locks the vehicles for the rest of the transaction and returns them with current stock. */
    public static Map<Id, Vehicle__c> lockVehicles(Set<Id> vehicleIds) {
        if (vehicleIds == null || vehicleIds.isEmpty()) {
            return new Map<Id, Vehicle__c>();
        }
        return new Map<Id, Vehicle__c>([
            SELECT Id, Stock_Quantity__c
            FROM Vehicle__c
            WHERE Id IN :vehicleIds
            FOR UPDATE
        ]);
    }

    // ---------------------------------------------------------------------------------------------
    // BEFORE INSERT : total requested per vehicle vs. locked available stock; reject the excess
    // ---------------------------------------------------------------------------------------------
    public static void reserveOnInsert(List<Vehicle_Order__c> newOrders) {
        if (bypass || newOrders == null || newOrders.isEmpty()) {
            return;
        }

        Set<Id> vehicleIds = new Set<Id>();
        for (Vehicle_Order__c ord : newOrders) {
            if (isReserving(ord)) {
                vehicleIds.add(ord.Vehicle__c);
            }
        }

        StockPool pool = new StockPool(lockVehicles(vehicleIds));

        // Orders are served in list order; the first N (N = stock) win, the rest are rejected.
        for (Vehicle_Order__c ord : newOrders) {
            ord.Inventory_Reserved__c = false;
            if (!isReserving(ord)) {
                continue;
            }
            if (pool.take(ord.Vehicle__c)) {
                ord.Inventory_Reserved__c = true;
            } else {
                ord.addError(pool.failureMessage(ord.Vehicle__c));
            }
        }
    }

    // ---------------------------------------------------------------------------------------------
    // BEFORE UPDATE : decide / validate reservation changes
    // ---------------------------------------------------------------------------------------------
    public static void reserveOnUpdate(List<Vehicle_Order__c> newOrders, Map<Id, Vehicle_Order__c> oldMap) {
        if (bypass || newOrders == null || newOrders.isEmpty() || oldMap == null) {
            return;
        }

        List<Vehicle_Order__c> needReservation = new List<Vehicle_Order__c>();
        Set<Id> vehicleIds = new Set<Id>();

        for (Vehicle_Order__c ord : newOrders) {
            Vehicle_Order__c oldOrd = oldMap.get(ord.Id);
            if (oldOrd == null) {
                continue;
            }

            // Cancelled (or vehicle removed): must not hold stock. The release is applied in AFTER UPDATE.
            if (!isReserving(ord)) {
                ord.Inventory_Reserved__c = false;
                continue;
            }

            Boolean wasHolding = oldOrd.Inventory_Reserved__c == true;
            Boolean vehicleChanged = ord.Vehicle__c != oldOrd.Vehicle__c;
            Boolean needs;

            if (wasHolding) {
                // Already holds a unit: only a vehicle reassignment needs a new reservation.
                needs = vehicleChanged;
            } else {
                // Not holding a unit: reserve only on an explicit event (reactivation, vehicle first set,
                // manual confirmation, or flag switched on). Unrelated edits of a waitlisted order are untouched.
                needs = ord.Inventory_Reserved__c == true
                    || !isReserving(oldOrd)
                    || (ord.Order_Status__c == STATUS_CONFIRMED && oldOrd.Order_Status__c != STATUS_CONFIRMED);
            }

            if (needs) {
                needReservation.add(ord);
                vehicleIds.add(ord.Vehicle__c);
            }
        }

        if (needReservation.isEmpty()) {
            return;
        }

        StockPool pool = new StockPool(lockVehicles(vehicleIds));
        for (Vehicle_Order__c ord : needReservation) {
            if (pool.take(ord.Vehicle__c)) {
                ord.Inventory_Reserved__c = true;
            } else {
                ord.Inventory_Reserved__c = false;
                ord.addError(pool.failureMessage(ord.Vehicle__c));
            }
        }
    }

    // ---------------------------------------------------------------------------------------------
    // AFTER INSERT : deduct one unit for every order that was granted a reservation
    // ---------------------------------------------------------------------------------------------
    public static void applyStockChangesOnInsert(List<Vehicle_Order__c> newOrders) {
        if (bypass || newOrders == null || newOrders.isEmpty()) {
            return;
        }

        Map<Id, Integer> deltas = new Map<Id, Integer>();
        for (Vehicle_Order__c ord : newOrders) {
            if (ord.Inventory_Reserved__c == true && ord.Vehicle__c != null) {
                addDelta(deltas, ord.Vehicle__c, -1);
            }
            lastAppliedState.put(ord.Id, stateKey(ord));
        }
        applyDeltas(deltas);
    }

    // ---------------------------------------------------------------------------------------------
    // AFTER UPDATE : Trigger.oldMap vs Trigger.new -> release / reserve exactly once
    // ---------------------------------------------------------------------------------------------
    public static void applyStockChangesOnUpdate(List<Vehicle_Order__c> newOrders, Map<Id, Vehicle_Order__c> oldMap) {
        if (bypass || newOrders == null || newOrders.isEmpty() || oldMap == null) {
            return;
        }

        Map<Id, Integer> deltas = new Map<Id, Integer>();
        for (Vehicle_Order__c ord : newOrders) {
            Vehicle_Order__c oldOrd = oldMap.get(ord.Id);
            if (oldOrd == null) {
                continue;
            }

            String key = stateKey(ord);
            if (lastAppliedState.get(ord.Id) == key) {
                continue; // this exact state was already applied in this transaction (re-fire)
            }
            lastAppliedState.put(ord.Id, key);

            Boolean wasHolding = oldOrd.Inventory_Reserved__c == true && oldOrd.Vehicle__c != null;
            Boolean isHolding = ord.Inventory_Reserved__c == true && ord.Vehicle__c != null;
            Boolean vehicleChanged = ord.Vehicle__c != oldOrd.Vehicle__c;

            if (wasHolding && (!isHolding || vehicleChanged)) {
                addDelta(deltas, oldOrd.Vehicle__c, 1);   // restore to the vehicle that held the unit
            }
            if (isHolding && (!wasHolding || vehicleChanged)) {
                addDelta(deltas, ord.Vehicle__c, -1);     // reserve on the (new) vehicle
            }
        }
        applyDeltas(deltas);
    }

    // ---------------------------------------------------------------------------------------------
    // helpers
    // ---------------------------------------------------------------------------------------------
    private static String stateKey(Vehicle_Order__c ord) {
        return String.valueOf(ord.Inventory_Reserved__c == true) + '|' + String.valueOf(ord.Vehicle__c);
    }

    private static void addDelta(Map<Id, Integer> deltas, Id vehicleId, Integer amount) {
        Integer current = deltas.get(vehicleId);
        deltas.put(vehicleId, (current == null ? 0 : current) + amount);
    }

    private static void applyDeltas(Map<Id, Integer> deltas) {
        Set<Id> vehicleIds = new Set<Id>();
        for (Id vehicleId : deltas.keySet()) {
            if (deltas.get(vehicleId) != 0) {
                vehicleIds.add(vehicleId);
            }
        }
        if (vehicleIds.isEmpty()) {
            return;
        }

        Map<Id, Vehicle__c> vehicles = lockVehicles(vehicleIds);
        List<Vehicle__c> toUpdate = new List<Vehicle__c>();
        Decimal zero = 0;

        for (Id vehicleId : vehicleIds) {
            Vehicle__c vehicle = vehicles.get(vehicleId);
            if (vehicle == null || vehicle.Stock_Quantity__c == null) {
                continue;
            }
            Decimal newStock = Math.max(zero, vehicle.Stock_Quantity__c + deltas.get(vehicleId));
            if (newStock != vehicle.Stock_Quantity__c) {
                toUpdate.add(new Vehicle__c(Id = vehicleId, Stock_Quantity__c = newStock));
            }
        }

        if (!toUpdate.isEmpty()) {
            update toUpdate;
        }
    }

    /** In-memory view of the locked stock, handed out one unit at a time. */
    private class StockPool {
        private Map<Id, Decimal> available = new Map<Id, Decimal>();
        private Set<Id> grantedFrom = new Set<Id>();

        StockPool(Map<Id, Vehicle__c> vehicles) {
            for (Vehicle__c vehicle : vehicles.values()) {
                Decimal stock = vehicle.Stock_Quantity__c;
                if (stock == null) {
                    stock = 0;
                }
                available.put(vehicle.Id, stock);
            }
        }

        Boolean take(Id vehicleId) {
            Decimal remaining = available.get(vehicleId);
            if (remaining == null || remaining < 1) {
                return false;
            }
            available.put(vehicleId, remaining - 1);
            grantedFrom.add(vehicleId);
            return true;
        }

        String failureMessage(Id vehicleId) {
            return grantedFrom.contains(vehicleId) ? MSG_INSUFFICIENT_STOCK : MSG_OUT_OF_STOCK;
        }
    }
}