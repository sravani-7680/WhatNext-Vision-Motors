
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
Uses Batch Apex to process vehicle orders based on stock availability:
- Available stock: Confirmed
- No available stock: Pending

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
- VehicleOrderTriggerHandler
- VehicleOrderTriggerHandlerTest
- VehicleStockAlertBatch
- VehicleStockAlertBatchTest
- VehicleStockAlertScheduler

### Apex Triggers

- VehicleOrderTrigger
- VehicleStockTrigger

## 6. Scheduled Jobs

The project includes the following scheduled automation:

| Scheduled Job | Schedule |
|---|---|
| Daily Test Drive Reminder | 8:00 AM |
| Daily Vehicle Order Status Update | 9:00 AM |
| Daily Vehicle Stock Alert | 10:00 AM |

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
│           ├── classes/
│           ├── objects/
│           └── triggers/
│
├── .gitignore
├── sfdx-project.json
└── README.md
```

## 9. Testing and Code Coverage

Apex test classes were created to verify the functionality of the project.

- All 6 test classes (14 test methods) executed successfully in the verified test run (100% pass rate).
- No test failures were reported.
- Overall Apex code coverage achieved: **90%** (14/14 test methods passing across 6 test classes).

This exceeds Salesforce's minimum 75% Apex code coverage requirement for deployment.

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
