
# WhatNext Vision Motors
## Shaping the Future of Mobility with Innovation and Excellence

## 1. Project Overview

WhatNext Vision Motors is a Salesforce-based vehicle management application developed to simplify vehicle sales, dealer assignment, inventory management, test drive scheduling, and customer service operations.

The project uses Salesforce automation and Apex programming to improve business processes and reduce manual work.

## 2. Project Objectives

- Manage vehicles and their stock details.
- Maintain dealer information.
- Manage customer vehicle orders.
- Automatically assign the nearest dealer to customers.
- Prevent orders when vehicles are out of stock.
- Update vehicle availability based on stock quantity.
- Automatically process vehicle order statuses.
- Send test drive reminder emails.
- Send low-stock alert emails.

## 3. Salesforce Custom Objects

| Object | Purpose |
|---|---|
| Vehicle (`Vehicle__c`) | Stores vehicle information and stock details |
| Dealer (`Dealer__c`) | Stores dealer information and location |
| Vehicle Order (`Vehicle_Order__c`) | Maintains customer vehicle orders |
| Test Drive (`Test_Drive__c`) | Manages customer test drive bookings |
| Service Request (`Service_Request__c`) | Tracks customer service requests |

## 4. Key Features

### 4.1 Nearest Dealer Assignment
Uses customer and dealer geolocation information to identify and assign the nearest dealer.

### 4.2 Vehicle Stock Validation
Prevents vehicle orders when the requested vehicle is out of stock.

### 4.3 Vehicle Availability Automation
Automatically updates vehicle availability:
- Stock greater than zero: Available
- Stock equal to zero: Out of Stock

### 4.4 Vehicle Order Status Automation
Uses Batch Apex (scheduled daily) to process vehicle orders based on stock availability:
- Pending orders are confirmed only while stock is available (oldest orders first).
- Orders that cannot be allocated stock stay Pending (waitlisted).
- Confirmed and Cancelled orders are never changed by the batch.
- After a run that processed orders, one order-processing summary email is sent (confirmed vs. still Pending).
- Orders for a vehicle that is out of stock cannot be created at all (see 4.2).

### 4.5 Test Drive Reminder
Uses scheduled Apex and batch processing to send test drive reminder emails.

### 4.6 Low Stock Alert
Automatically identifies vehicles with low stock and sends alert emails.

## 5. Apex Components

### Apex Classes

- DealerDistanceService
- DealerDistanceServiceTest
- NearestDealerAssignment
- NearestDealerAssignmentTest
- TestDriveReminderBatch
- TestDriveReminderBatchTest
- TestDriveReminderScheduler
- VehicleOrderStatusBatch
- VehicleOrderStatusBatchTest
- VehicleOrderStatusScheduler
- VehicleInventoryService
- VehicleInventoryServiceTest
- VehicleOrderTriggerHandler
- VehicleOrderTriggerHandlerTest
- VehicleStockAlertBatch
- VehicleStockAlertBatchTest
- VehicleStockAlertScheduler

### Apex Triggers

- VehicleOrderTrigger
- VehicleStockTrigger

### Lightning Web Component

- nearestDealersList (shows dealers sorted by distance on an Account record page)

## 6. Scheduled Jobs

The project includes the following scheduled automation (verified in the org on 2026-12-10, all in state WAITING):

| Scheduled Job (name in Setup) | Schedule | Cron |
|---|---|---|
| Test Drive Reminder - Daily 8 AM | 8:00 AM | `0 0 8 * * ?` |
| Daily Vehicle Order Status Update | 9:00 AM | `0 0 9 * * ?` |
| Daily Vehicle Stock Alert | 10:00 AM | `0 0 10 * * ?` |

Each job runs at the stated time in the time zone of the user who scheduled it.

## 7. Technologies Used

- Salesforce CRM
- Apex Programming
- Apex Triggers
- Apex Classes
- Batch Apex
- Scheduled Apex
- SOQL
- Salesforce Geolocation
- Apex Unit Testing
- Visual Studio Code
- Salesforce CLI
- Git and GitHub

## 8. Project Structure

```text
WhatNextVisionMotors/
│
├── force-app/
│   └── main/
│       └── default/
│           ├── applications/
│           ├── classes/
│           ├── lwc/
│           ├── objects/
│           ├── tabs/
│           └── triggers/
│
├── scripts/apex/
├── .gitignore
├── sfdx-project.json
└── README.md
```

## 9. Testing and Code Coverage

Apex test classes were created to verify the functionality of the project.

Last verified test run in the org (2026-12-10, Test Run Id 707gK00001CVn6u):

- 7 test classes, 44 test methods executed; **44 passed (100% pass rate)**.
- Per-class code coverage of the project classes: 75% to 100%. Every class is at or above 75%; most are at 89% or higher.
- An earlier run that day had one failing test (a scheduler test that reused the name of the real scheduled job); it was fixed by giving the test its own job name.

Run the project tests with:

```bash
sf apex run test --class-names DealerDistanceServiceTest,NearestDealerAssignmentTest,TestDriveReminderBatchTest,VehicleInventoryServiceTest,VehicleOrderStatusBatchTest,VehicleOrderTriggerHandlerTest,VehicleStockAlertBatchTest --code-coverage --result-format human --wait 15 --target-org <your-org-alias>
```

All project classes meet or exceed Salesforce's 75% Apex code coverage requirement for deployment.

## 10. Development Tools

- Salesforce Developer Edition
- Visual Studio Code
- Salesforce CLI
- Git
- GitHub

## 11. Project Outcome

WhatNext Vision Motors demonstrates how Salesforce can be used to develop a vehicle management solution using Apex programming, triggers, batch processing, scheduled automation, geolocation, and unit testing.

The application helps streamline vehicle inventory management, dealer assignment, order processing, test drive reminders, and customer service operations.

## 12. Author

**Salesforce Developer Project**

**Project Name:** WhatNext Vision Motors

**Theme:** Shaping the Future of Mobility with Innovation and Excellence


## Inventory & Reminder Rules (v2)

- `Vehicle_Order__c.Inventory_Reserved__c` (system-managed checkbox) records whether an order holds one unit of stock.
- All stock changes go through `VehicleInventoryService` (called by `VehicleOrderTrigger`): bulk-safe validation with `FOR UPDATE` locking on insert, restore on cancellation, re-reserve on reactivation, move on vehicle reassignment.
- `VehicleOrderStatusBatch` only confirms Pending orders while stock remains (oldest first); it never touches Confirmed/Cancelled orders.
- `TestDriveReminderBatch` reminds test drives scheduled on the next calendar day. Schedule it daily at 8:00 AM with `scripts/apex/scheduleTestDriveReminder.apex`.
- After deploying to an org that already has orders, run `scripts/apex/backfillInventoryReserved.apex` once.
