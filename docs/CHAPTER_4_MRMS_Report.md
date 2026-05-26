# Chapter 4: System Design and Process Modelling — MRMS

## 4.4 System Design

The system design phase for the Mobile Rent Management System (MRMS) translates the requirements identified during the analysis phase into a detailed blueprint for system development. This section outlines the architectural design, Level 0 Context Diagram, and Level 1 Diagram.

### 4.4.1 Architectural Design of the System

The architectural design outlines the overall structure of the system, specifying the software and hardware components, their interactions, and how they integrate with the existing infrastructure.

The MRMS follows a **client–server architecture** with a Flutter mobile application as the client and Firebase as the backend platform. The main components are:

- **Client (Mobile App):** Flutter (Dart) application running on Android and iOS, providing user interfaces for Landlords, Tenants, and Caretakers. It uses the Provider pattern for state management and GoRouter for navigation.
- **Authentication:** Firebase Authentication (Email/Password) for user registration and login, with role-based access (landlord, tenant, caretaker).
- **Database:** Cloud Firestore for storing users, properties, tenants, payments, maintenance requests, documents, notifications, and caretaker assignments. Data is organized in collections with real-time synchronization.
- **Storage:** Firebase Storage for profile images, property images, maintenance photos, and generated documents (e.g. tenancy agreements, receipts).
- **External Services:** PesaPal API for online rent payments; optional Mobile Money (MTN/Airtel) and NIRA verification APIs for payments and tenant identity verification.

**a) Key Symbols Used in Diagrams**

| Symbol | Meaning |
|--------|--------|
| **Rectangle** | System users or external entities (e.g. Landlord, Tenant, Firebase) that interact with the system. |
| **Circle / Oval** | The system or an internal process that performs tasks such as authentication, data processing, or control logic. |
| **Arrow** | Data flow: pipelines through which packets of information flow between entities and processes. |

**Figure 4.1: Architectural Design of the System**

The diagram shows the MRMS architecture: user interaction and core control via the mobile app and Firebase; data processing, payment flow, document generation, and notifications.

```mermaid
flowchart TB
    subgraph users[" "]
        direction TB
        Landlord["Landlord"]
        Tenant["Tenant"]
        Caretaker["Caretaker"]
    end

    subgraph app["MRMS Mobile App (Flutter)"]
        direction TB
        UI["User Interface\n(Provider, GoRouter)"]
        UI --> Auth
        UI --> Data
        Auth["Auth & Session"]
        Data["Business Logic\n(Services)"]
    end

    subgraph firebase["Firebase"]
        FA["Firebase Auth"]
        FS["Cloud Firestore"]
        FSt["Firebase Storage"]
    end

    subgraph ext["External Services"]
        PesaPal["PesaPal / Mobile Money"]
        NIRA["NIRA (optional)"]
    end

    Landlord -->|Login, property & tenant data| app
    Tenant -->|Login, payments, maintenance| app
    Caretaker -->|Maintenance tasks| app

    app -->|Credentials, token| FA
    FA -->|User session| app
    app -->|Read / Write data| FS
    FS -->|Real-time sync| app
    app -->|Upload images, PDFs| FSt
    FSt -->|File URLs| app

    app -->|Initiate payment| PesaPal
    PesaPal -->|Callback, status| app
    app -.->|Verify tenant ID| NIRA

    app -->|Notifications, receipts, documents| Landlord
    app -->|Notifications, receipts| Tenant
    app -->|Assigned maintenance| Caretaker
```
---

### 4.4.2 Level 0 Context Diagram

A Level 0 Context Diagram provides a high-level overview of the entire system, illustrating its interaction with external entities. It represents the system as a single process, showing how it receives inputs from and sends outputs to external actors without delving into the internal workings of the system. The diagram focuses on the boundaries of the system and its environment.

In the context of the Mobile Rent Management System, the Level 0 Context Diagram is used to give a simplified, big-picture view of the system. It highlights the primary external entities such as **Landlords**, **Tenants**, **Caretakers**, **Firebase** (Auth, Firestore, Storage), and **Payment Gateways** (PesaPal, Mobile Money) that interact with the system. This diagram is crucial for understanding the system's scope, identifying key inputs and outputs, and ensuring that all external interactions are considered in the system’s design. It also serves as a starting point for breaking down the system into more detailed components, as seen in the subsequent Level 1 Diagram.

**a) Key Symbols Used in Context Diagram**

- **Rectangle:** System users or external entities (e.g. Landlord, Tenant, Firebase) who interact with the system to perform tasks such as querying data, entering new information, or updating records.
- **Circle:** The central system (MRMS) or internal process that receives and sends data; analogous to the database system or controller in a traditional DFD.
- **Arrow (Data flow):** Pipelines through which packets of information flow between the system and external entities.

**Figure 4.2: Level 0 Context Diagram**

The system is shown as a single process (circle). External entities (rectangles) exchange labeled data flows with MRMS.

```mermaid
flowchart LR
    subgraph external["External Entities (rectangles)"]
        Landlord["Landlord"]
        Tenant["Tenant"]
        Caretaker["Caretaker"]
        Firebase["Firebase\n(Auth, Firestore, Storage)"]
        PesaPal["PesaPal / Mobile Money"]
    end

    MRMS(("MRMS"))

    Landlord <-->|"Login, profile\nProperty & tenant data"| MRMS
    Tenant <-->|"Login, profile\nRent payment, maintenance"| MRMS
    Caretaker <-->|"Login, profile\nMaintenance tasks"| MRMS
    MRMS <-->|"Auth & data sync\nStore & retrieve"| Firebase
    MRMS <-->|"Payment request\nPayment status"| PesaPal

    MRMS -->|"Notifications\nDocuments & receipts"| Landlord
    MRMS -->|"Notifications\nReceipts"| Tenant
    MRMS -->|"Assigned tasks"| Caretaker
```
---

### 4.4.3 Level 1 Diagram

The Level 1 Diagram provides a detailed breakdown of the major processes and components within the Mobile Rent Management System, expanding on the high-level interactions shown in the Level 0 Diagram. It is used to clearly visualize the internal workings of the system, detailing how data flows between user management, property and tenant management, payment processing, maintenance handling, and document generation. This diagram is essential for understanding the specific functions of each part of the system, identifying critical areas for optimization, and guiding the development and maintenance processes. It also serves as an effective communication tool for stakeholders and ensures that the system's architecture is well-documented for future reference.

**Figure 4.3: Level 1 Diagram**

The MRMS is decomposed into seven processes (circles), eight data stores (D1–D8), and external entities (rectangles). Data flows are labeled.

```mermaid
flowchart TB
    subgraph external["External Entities"]
        Landlord["Landlord"]
        Tenant["Tenant"]
        Caretaker["Caretaker"]
        FirebaseAuth["Firebase Auth"]
        Firestore["Firestore"]
        Storage["Firebase Storage"]
        PesaPal["PesaPal"]
    end

    P1(("1.0 Authenticate\nUsers"))
    P2(("2.0 Manage Properties\n& Rooms"))
    P3(("3.0 Manage\nTenants"))
    P4(("4.0 Process\nPayments"))
    P5(("5.0 Manage\nMaintenance"))
    P6(("6.0 Generate\nDocuments"))
    P7(("7.0 Send\nNotifications"))

    D1[("D1 Users")]
    D2[("D2 Properties")]
    D3[("D3 Rooms")]
    D4[("D4 Tenants")]
    D5[("D5 Payments")]
    D6[("D6 Maintenance")]
    D7[("D7 Documents")]
    D8[("D8 Notifications")]

    Landlord -->|Login, register| P1
    Tenant -->|Login, register| P1
    Caretaker -->|Login| P1
    P1 <-->|Credentials, token| FirebaseAuth
    P1 -->|Profile data| D1
    D1 -->|User info| P2
    D1 -->|User info| P3

    Landlord -->|Add/edit property, rooms| P2
    P2 -->|Property & room records| D2
    P2 -->|Room records| D3
    D2 -->|Properties| P3
    D3 -->|Rooms| P3

    Landlord -->|Register tenant| P3
    P3 -->|Tenant records| D4
    D4 -->|Tenant data| P4
    D4 -->|Tenant data| P5
    D4 -->|Tenant data| P6

    Tenant -->|Pay rent| P4
    P4 <-->|Payment request, status| PesaPal
    P4 -->|Payment records| D5
    D5 -->|Payment history| Landlord
    D5 -->|Payment history| Tenant

    Tenant -->|Report issue| P5
    Landlord -->|View, assign| P5
    Caretaker -->|Update status| P5
    P5 -->|Maintenance records| D6
    D6 -->|Requests| P5

    Landlord -->|Generate doc| P6
    P6 -->|PDF upload| Storage
    P6 -->|Document metadata| D7
    D7 -->|Documents| Tenant
    D7 -->|Documents| Landlord

    P4 -->|Rent reminder| P7
    P5 -->|Maintenance alert| P7
    P7 -->|Notification records| D8
    D8 -->|Notifications| Landlord
    D8 -->|Notifications| Tenant
    D8 -->|Notifications| Caretaker
```

---

## 4.5 Process Modelling

Process modelling visualizes the flow of information and activities within the Mobile Rent Management System, depicting how various tasks are performed and how data moves through the system. Techniques such as the Data Dictionary for the Level 1 Diagram were utilized to represent the system's processes and interactions.

### 4.5.1 Data Dictionary for the Level 1 Diagram

A data dictionary provides an explanation of the system processes, data flows, data stores, and the external entities that are included in the system.

**Processes**

| PROCESS NO | PROCESS NAME | DESCRIPTION |
|------------|--------------|-------------|
| 1.0 | Authenticate Users | This process enables users (Landlords, Tenants, Caretakers) to register and sign in via Firebase Authentication. It validates credentials and assigns role-based access. |
| 2.0 | Manage Properties & Rooms | The system allows landlords to add, update, and manage rental properties (name, address, location, type, rent amount, units) and individual rooms/units with status (empty, occupied, maintenance). |
| 3.0 | Manage Tenants | This process handles tenant registration and linking to properties and units. It stores tenant details (unit, move-in/out dates, monthly rent, national ID, NIRA verification status, emergency and next-of-kin information). |
| 4.0 | Process Payments | The system records and tracks rent payments. It supports multiple methods (Mobile Money, PesaPal, Cash, Bank Transfer), stores due/paid dates, transaction IDs, receipt URLs, and payment status (pending, paid, failed, overdue). |
| 5.0 | Manage Maintenance | This process allows tenants or landlords to report maintenance issues (title, description, priority, images). The system tracks status (pending, in progress, resolved), assignment to caretakers, and resolution dates and costs. |
| 6.0 | Generate Documents | The system generates and stores documents such as tenancy agreements, eviction notices, receipts, and invoices. Documents have issue/expiry dates and signing status. |
| 7.0 | Send Notifications | The system sends in-app notifications to users (e.g. rent reminders, maintenance updates) and stores notification type, read status, and references to tenant/property where applicable. |

**Table 4.1: Data Dictionary for the Level 1 Diagram — Processes**

**Data Stores**

| DATA STORE NO | DATA STORE | DESCRIPTION |
|---------------|------------|-------------|
| D1 | Users | Stores user profiles: id, email, fullName, phoneNumber, role, profileImageUrl, isVerified, createdAt. |
| D2 | Properties | Stores property details: landlordId, name, address, location, type, numberOfUnits, rentAmount, currency, status, caretakerId, images, amenities. |
| D3 | Rooms | Stores unit/room records per property: propertyId, name, status, tenantId, tenantName. |
| D4 | Tenants | Stores tenant occupancy: userId, propertyId, landlordId, unitNumber, moveInDate, moveOutDate, monthlyRent, status, nationalId, niraVerificationStatus, emergency and next-of-kin details. |
| D5 | Payments | Stores payment records: tenantId, propertyId, landlordId, amount, method, status, dueDate, paidDate, transactionId, receiptUrl, periodStart, periodEnd, months. |
| D6 | Maintenance | Stores maintenance requests: propertyId, landlordId, tenantId, unitNumber, reportedBy, title, description, priority, status, assignedTo, reportedDate, resolvedDate, cost, images. |
| D7 | Documents | Stores generated documents: propertyId, tenantId, type, title, content, fileUrl, issueDate, expiryDate, status, signedBy, signedDate. |
| D8 | Notifications | Stores notifications: userId, title, message, tenantId, propertyId, type, isRead, createdAt. |

**Table 4.2: Data Dictionary for the Level 1 Diagram — Data Stores**

**External Entities**

| ENTITY | DESCRIPTION |
|--------|-------------|
| Landlord | User who owns or manages properties, creates properties and rooms, registers tenants, views payments and maintenance, and generates documents. |
| Tenant | User who occupies a unit, views own payments, submits maintenance requests, and receives notifications and documents. |
| Caretaker | User assigned to a property who can manage day-to-day operations and be assigned maintenance tasks. |
| Firebase Auth | External service that authenticates users and provides secure session tokens. |
| Firestore | Cloud database that stores and synchronizes all application data in real time. |
| Firebase Storage | External storage for images and generated document files. |
| PesaPal / Mobile Money | Payment gateways through which rent payments are initiated and confirmed. |

**Table 4.3: Data Dictionary for the Level 1 Diagram — External Entities**

This structured approach to process modelling ensures that the Mobile Rent Management System is designed with clear, well-defined processes that facilitate efficient data flow, user interaction, and overall system functionality.

---

### 4.5.2 Data Modelling

Data modelling for the Mobile Rent Management System focused on designing the database schema and establishing relationships to effectively store, manage, and retrieve information within the system. Entity-Relationship Diagrams (ERDs) were used to define the structure of the database, ensuring data integrity and optimizing query performance.

#### 4.5.2.1 Modelling Relationships Between Entities

An Entity-Relationship Diagram (ERD) provides a visual representation of the relationships between key entities in the Mobile Rent Management System. The ERD for this system illustrates how various components such as **Users**, **Properties**, **Rooms**, **Tenants**, **Payments**, **Maintenance**, **Documents**, **Notifications**, and **Caretakers** interact within the system.

**Figure 4.4: Entity Relationship Diagram for Mobile Rent Management System**

The ERD shows entities (Users, Properties, Rooms, Tenants, Payments, Maintenance, Documents, Notifications, Caretakers), their key attributes, and one-to-many relationships.

```mermaid
erDiagram
    users ||--o{ properties : "owns"
    users ||--o{ tenants : "landlord_of"
    users ||--o{ notifications : "receives"
    users ||--o{ caretakers : "employs"

    properties ||--o{ rooms : "has"
    properties ||--o{ tenants : "has"
    properties ||--o{ maintenance : "has"
    properties ||--o{ documents : "has"
    properties ||--o{ caretakers : "assigned"

    tenants ||--o{ payments : "makes"
    tenants ||--o{ maintenance : "reports"
    tenants ||--o{ documents : "linked_to"
    users ||--o| tenants : "is"

    users {
        string user_id PK
        string email
        string fullName
        string phoneNumber
        string role
        string profileImageUrl
        boolean isVerified
        datetime createdAt
    }

    properties {
        string property_id PK
        string landlordId FK
        string name
        string address
        string location
        string type
        int numberOfUnits
        float rentAmount
        string status
        string caretakerId FK
        datetime createdAt
    }

    rooms {
        string room_id PK
        string propertyId FK
        string name
        string status
        string tenantId FK
        string tenantName
        datetime createdAt
    }

    tenants {
        string tenant_id PK
        string userId FK
        string propertyId FK
        string landlordId FK
        string unitNumber
        datetime moveInDate
        datetime moveOutDate
        float monthlyRent
        string status
        string nationalId
        datetime createdAt
    }

    payments {
        string payment_id PK
        string tenantId FK
        string propertyId FK
        string landlordId FK
        float amount
        string method
        string status
        datetime dueDate
        datetime paidDate
        string transactionId
        datetime createdAt
    }

    maintenance {
        string maintenance_id PK
        string propertyId FK
        string landlordId FK
        string tenantId FK
        string unitNumber
        string reportedBy FK
        string title
        string description
        string priority
        string status
        string assignedTo FK
        datetime reportedDate
        datetime resolvedDate
        datetime createdAt
    }

    documents {
        string document_id PK
        string propertyId FK
        string tenantId FK
        string type
        string title
        string content
        string fileUrl
        datetime issueDate
        datetime expiryDate
        string status
        datetime createdAt
    }

    notifications {
        string notification_id PK
        string userId FK
        string title
        string message
        string tenantId FK
        string propertyId FK
        string type
        boolean isRead
        datetime createdAt
    }

    caretakers {
        string caretaker_id PK
        string landlordId FK
        string propertyId FK
        string fullName
        string phoneNumber
        string email
        string nin
        string userId FK
        datetime createdAt
    }
```

#### 4.5.2.2 Logical Database Design

The logical database design outlines the structure and organization of the data within the Mobile Rent Management System. This design abstracts the physical aspects of the database, focusing instead on the logical relationships and data flows.

**Logical Tables and Fields:**

| Table Name | Fields |
|------------|--------|
| Users | user_id: string, email: string, fullName: string, phoneNumber: string, role: string, profileImageUrl: string, isVerified: boolean, createdAt: datetime, additionalInfo: map |
| Properties | property_id: string, landlordId: string, name: string, address: string, location: string, type: string, numberOfUnits: int, rentAmount: float, currency: string, description: string, status: string, caretakerId: string, createdAt: datetime, updatedAt: datetime, amenities: map, images: list |
| Rooms | room_id: string, propertyId: string, name: string, status: string, tenantId: string, tenantName: string, createdAt: datetime, updatedAt: datetime |
| Tenants | tenant_id: string, userId: string, propertyId: string, landlordId: string, unitNumber: string, moveInDate: datetime, moveOutDate: datetime, monthlyRent: float, currency: string, status: string, nationalId: string, niraVerificationStatus: string, emergencyContact: string, emergencyContactPhone: string, tenantEmail: string, createdAt: datetime, updatedAt: datetime, additionalInfo: map |
| Payments | payment_id: string, tenantId: string, propertyId: string, landlordId: string, amount: float, currency: string, method: string, status: string, dueDate: datetime, paidDate: datetime, transactionId: string, receiptUrl: string, periodStart: datetime, periodEnd: datetime, months: int, createdAt: datetime, updatedAt: datetime |
| Maintenance | maintenance_id: string, propertyId: string, landlordId: string, tenantId: string, unitNumber: string, reportedBy: string, title: string, description: string, priority: string, status: string, assignedTo: string, reportedDate: datetime, resolvedDate: datetime, cost: float, images: list, createdAt: datetime, updatedAt: datetime |
| Documents | document_id: string, propertyId: string, tenantId: string, type: string, title: string, content: string, fileUrl: string, issueDate: datetime, expiryDate: datetime, status: string, signedBy: string, signedDate: datetime, createdAt: datetime, updatedAt: datetime |
| Notifications | notification_id: string, userId: string, title: string, message: string, tenantId: string, propertyId: string, type: string, isRead: boolean, createdAt: datetime |
| Caretakers | caretaker_id: string, landlordId: string, propertyId: string, fullName: string, phoneNumber: string, email: string, nin: string, userId: string, createdAt: datetime, updatedAt: datetime |

**Table 4.4: Logical Database Design**

#### 4.5.2.3 Physical Database Design

The physical database design involves translating the logical schema into a concrete database implementation. For MRMS, the database is implemented in **Cloud Firestore**. Data is stored in collections (equivalent to tables), with document IDs as primary keys. Field types and indexing follow Firestore conventions; timestamps are stored as Firestore Timestamp type.

**Physical Database Collections (Firestore):**

**Users collection**

| Field | Type | Null | Key | Description |
|-------|------|------|-----|-------------|
| email | string | NO | | User email |
| fullName | string | NO | | Full name |
| phoneNumber | string | NO | | Phone number |
| role | string | NO | | landlord, tenant, caretaker |
| profileImageUrl | string | YES | | Profile image URL |
| isVerified | boolean | YES | | Verification flag |
| createdAt | timestamp | NO | | Creation time |
| additionalInfo | map | YES | | Extra fields |

**Properties collection**

| Field | Type | Null | Key | Description |
|-------|------|------|-----|-------------|
| landlordId | string | NO | | Owner user id |
| name | string | NO | | Property name |
| address | string | NO | | Full address |
| location | string | NO | | Area/location |
| type | string | NO | | singleRoom, apartment, hostel, house, commercial |
| numberOfUnits | number | NO | | Number of units |
| rentAmount | number | NO | | Rent amount |
| currency | string | YES | | e.g. UGX |
| description | string | YES | | Description |
| status | string | YES | | available, occupied, maintenance, unavailable |
| caretakerId | string | YES | | Assigned caretaker id |
| images | array | YES | | Image URLs |
| logoUrl | string | YES | | Logo URL |
| createdAt | timestamp | NO | | Creation time |
| updatedAt | timestamp | YES | | Last update |
| amenities | map | YES | | Amenities |

**Rooms collection**

| Field | Type | Null | Key | Description |
|-------|------|------|-----|-------------|
| propertyId | string | NO | | Parent property id |
| name | string | NO | | Room/unit name |
| status | string | YES | | empty, occupied, maintenance |
| tenantId | string | YES | | Current tenant id |
| tenantName | string | YES | | Tenant name |
| createdAt | timestamp | NO | | Creation time |
| updatedAt | timestamp | YES | | Last update |

**Tenants collection**

| Field | Type | Null | Key | Description |
|-------|------|------|-----|-------------|
| userId | string | NO | | Linked user id |
| propertyId | string | NO | | Property id |
| landlordId | string | NO | | Landlord user id |
| unitNumber | string | NO | | Unit number |
| moveInDate | timestamp | NO | | Move-in date |
| moveOutDate | timestamp | YES | | Move-out date |
| monthlyRent | number | NO | | Monthly rent |
| currency | string | YES | | e.g. UGX |
| status | string | YES | | active, inactive, pending, evicted |
| nationalId | string | YES | | National ID |
| niraVerificationStatus | string | YES | | NIRA verification result |
| emergencyContact | string | YES | | Emergency contact name |
| emergencyContactPhone | string | YES | | Emergency phone |
| tenantEmail | string | YES | | Tenant email for lookup |
| createdAt | timestamp | NO | | Creation time |
| updatedAt | timestamp | YES | | Last update |
| additionalInfo | map | YES | | Extra fields |

**Payments collection**

| Field | Type | Null | Key | Description |
|-------|------|------|-----|-------------|
| tenantId | string | NO | | Tenant id |
| propertyId | string | NO | | Property id |
| landlordId | string | YES | | Landlord id |
| amount | number | NO | | Payment amount |
| currency | string | YES | | e.g. UGX |
| method | string | NO | | mobileMoney, pesaPal, cash, bankTransfer, other |
| status | string | YES | | pending, paid, failed, cancelled, overdue |
| dueDate | timestamp | NO | | Due date |
| paidDate | timestamp | YES | | Date paid |
| transactionId | string | YES | | External transaction id |
| receiptUrl | string | YES | | Receipt file URL |
| periodStart | timestamp | YES | | Billing period start |
| periodEnd | timestamp | YES | | Billing period end |
| months | number | YES | | Number of months |
| createdAt | timestamp | NO | | Creation time |
| updatedAt | timestamp | YES | | Last update |

**Maintenance collection**

| Field | Type | Null | Key | Description |
|-------|------|------|-----|-------------|
| propertyId | string | NO | | Property id |
| landlordId | string | NO | | Landlord id |
| tenantId | string | YES | | Reporter tenant id |
| unitNumber | string | YES | | Unit number |
| reportedBy | string | NO | | User id who reported |
| title | string | NO | | Title |
| description | string | NO | | Description |
| priority | string | YES | | low, medium, high, urgent |
| status | string | YES | | pending, inProgress, resolved, cancelled |
| assignedTo | string | YES | | Caretaker/user id |
| reportedDate | timestamp | NO | | Report date |
| resolvedDate | timestamp | YES | | Resolution date |
| cost | number | YES | | Cost incurred |
| images | array | YES | | Image URLs |
| createdAt | timestamp | NO | | Creation time |
| updatedAt | timestamp | YES | | Last update |

**Documents collection**

| Field | Type | Null | Key | Description |
|-------|------|------|-----|-------------|
| propertyId | string | NO | | Property id |
| tenantId | string | YES | | Tenant id |
| type | string | NO | | tenancyAgreement, evictionNotice, receipt, invoice, notice, other |
| title | string | NO | | Document title |
| content | string | NO | | Text content |
| fileUrl | string | YES | | Stored file URL |
| issueDate | timestamp | NO | | Issue date |
| expiryDate | timestamp | YES | | Expiry date |
| status | string | YES | | draft, issued, signed, expired, cancelled |
| signedBy | string | YES | | Signer user id |
| signedDate | timestamp | YES | | Signing date |
| createdAt | timestamp | NO | | Creation time |
| updatedAt | timestamp | YES | | Last update |

**Notifications collection**

| Field | Type | Null | Key | Description |
|-------|------|------|-----|-------------|
| userId | string | NO | | Recipient user id |
| title | string | NO | | Notification title |
| message | string | NO | | Message body |
| tenantId | string | YES | | Related tenant id |
| propertyId | string | YES | | Related property id |
| type | string | YES | | e.g. rentReminder, maintenance |
| isRead | boolean | YES | | Read flag |
| createdAt | timestamp | NO | | Creation time |

**Caretakers collection**

| Field | Type | Null | Key | Description |
|-------|------|------|-----|-------------|
| landlordId | string | NO | | Landlord user id |
| propertyId | string | NO | | Property id |
| fullName | string | NO | | Full name |
| phoneNumber | string | NO | | Phone number |
| email | string | NO | | Email |
| nin | string | NO | | National ID number |
| userId | string | YES | | Linked auth user id |
| createdAt | timestamp | NO | | Creation time |
| updatedAt | timestamp | YES | | Last update |
| leftAt | timestamp | YES | | When left assignment |

**Table 4.5: Physical Database Design (Firestore Collections)**

This structured approach to data modelling ensures that the Mobile Rent Management System's data is well-organized, secure, and easily accessible, supporting the system's overall functionality and scalability.
