<div align="center">

# CastiGrain

**Rice trading inventory, sales, and customer order management — built with Flutter and Firebase.**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-%5E3.13.7-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Firebase](https://img.shields.io/badge/Firebase-Auth%20%2B%20Firestore-FFCA28?logo=firebase&logoColor=black)](https://firebase.google.com)

</div>

---

## Table of Contents

- [Overview](#overview)
- [Screenshots](#screenshots)
- [Features](#features)
  - [Authentication](#authentication)
  - [Admin Dashboard](#admin-dashboard)
  - [Inventory](#inventory)
  - [Purchases](#purchases)
  - [Sales and Customer Orders](#sales-and-customer-orders)
  - [Customer Storefront](#customer-storefront)
  - [Admin Settings](#admin-settings)
- [Tech Stack](#tech-stack)
- [Getting Started](#getting-started)
  - [Prerequisites](#prerequisites)
  - [Installation](#installation)
  - [Firebase Setup](#firebase-setup)
  - [Cloudinary Setup](#cloudinary-setup)
  - [Running the App](#running-the-app)
- [Data Model](#data-model)
- [Role-Based Authorization](#role-based-authorization)
- [Design System](#design-system)
- [Project Structure](#project-structure)
- [Testing and Quality](#testing-and-quality)

---

## Overview

CastiGrain is a Flutter application for rice store owners, administrators, and
customers. A single app serves both audiences through role-aware routing:

- **Administrators** sign in and open the Admin Dashboard, where they manage
  inventory, stock movements, purchases, suppliers, customer orders, and sales.
- **Customers** sign in through the same login screen and open the Customer
  Home, where they browse products, build a cart, submit store-pickup orders,
  and track their order history.

Inventory, Sales, Purchases, Suppliers, Customer Orders, business settings, and
user profiles are backed by **Cloud Firestore**. Authentication uses **Firebase
Authentication** (email/password, registration, password reset, and Google
Sign-In). Profile photos are stored on **Cloudinary**.

> **Note:** The Accounting screen remains in the codebase but is not part of
> the bottom navigation.

---

## Screenshots

| Login | Dashboard | Inventory |
| :---: | :---: | :---: |
| ![Login screen](screenshots/login_screen.png) | ![Dashboard screen](screenshots/dashboard_screen.png) | ![Inventory screen](screenshots/inventory_screen.png) |

---

## Features

### Authentication

- Firebase email/password sign-in, registration, and password reset
- Google Sign-In
- Custom rice-grain brand mark drawn with `CustomPainter`
- Inline form validation and show/hide password toggle
- Role-aware routing after sign-in (`admin` → Admin Dashboard, `customer` →
  Customer Home)
- Self-service registration always creates a `customer` account; admin roles
  are provisioned only by a trusted operator

### Admin Dashboard

- Header with brand mark, notification bell, and admin avatar
- Live summary cards: Today's Sales, Today's Purchases, Total Stock, and
  Unpaid Purchases
- Weekly / Monthly Sales Performance chart and Inventory Alerts
- Recent transactions and inventory alerts sourced from Firestore
- Floating bottom navigation: Dashboard, Inventory, Sales, Purchases
- Admin avatar opens **Admin Settings**

### Inventory

- Active-product summary: product count, total kilograms, calculated sack
  equivalents, low stock, and out of stock
- Search by product name with Active / Archived filters
- Product cards show stock in kg, equivalent 25 kg and 50 kg sacks, weighted
  average cost per kg (when costing exists), total inventory value, and status
- **Add Product** captures the product name, supported sack sizes, independent
  fixed selling prices per sack, and opening 25 kg / 50 kg sack quantities
- Fixed low-stock alert at **250 kg** (10 × 25 kg); zero stock is shown as
  *Out of Stock*. There is no editable reorder-level field
- Opening average cost is not set during product creation. Inventory costing
  remains unset until purchase records establish it, so the app never invents
  an average cost
- Product details display the append-only stock movement history
- **Edit Product** changes descriptive details only; stock and history are
  untouched
- Stock adjustments record opening, received, deducted, adjustment, and
  damaged/spoiled movements in kilograms or sacks
- Products can be restored after archiving or permanently deleted while
  archived. Deletion retains stock movements and completed sales

> **Stock model:** Stock is stored in kilograms as the single source of truth.
> Sack quantities are converted to kilograms on entry, and equivalent sack
> counts are always calculated from the kilogram balance.

### Purchases

- Consistent layout with Inventory: title row, search field, filter button, and
  card spacing
- Search by reference, supplier, or product; receiving-status filter; and
  All / Paid / Unpaid payment navigation
- **New Purchase** selects an existing supplier and lets the user add products
  at an editable purchase cost per sack. Products may be existing Inventory
  items or a brand-new product name, and the sack size is chosen freely as
  25 kg or 50 kg rather than being limited to the product's current sizes. A
  product purchased in both 25 kg and 50 kg is kept as two separate cart lines
- A brand-new product is created with zero stock when the purchase is saved. It
  has no selling price until one is set in Inventory, and receiving the purchase
  adds the purchased sacks and any newly used sack size
- Purchase totals are always `quantity × purchase cost per sack`. Selling
  prices, weighted-average cost, and kilogram costing are never part of a
  purchase
- Saving creates a `Pending Receipt` purchase and does **not** change stock
- Receiving is a single Firestore transaction: it verifies the purchase is still
  pending, adds any purchased sack size the product did not support yet,
  increments only the matching per-size sack fields, keeps the legacy kilogram
  balance aligned, and appends `received` stock movements. Receiving is
  idempotent and cannot be repeated
- Cancelling is allowed only before receiving. Cancelled purchases stay in
  history, never affect stock, and are shown only as cancelled records
- Payment status (`Paid` / `Unpaid`) is independent from receiving status and
  can be changed at any time, including after receiving or cancellation

Supplier creation and editing live in **Admin Settings**. The Purchases flow
only selects from suppliers maintained there.

### Sales and Customer Orders

The **Sales** screen is the **Customer Orders** queue. A **Sales History**
button in the Sales title row opens the separate sales-history page. Orders
submitted by signed-in customers are processed here.

#### Order workflow

1. Customers browse Inventory products and add 25 kg / 50 kg sacks to a cart.
2. Submitting an order creates a pending `customer_orders` document and shows
   a reference such as `ORD-20261208-ABCDEFG`. Submitting never changes stock.
3. Admin can **confirm** or **reject** a pending order. Ordered products,
   quantities, sizes, and prices are read-only.
4. Confirming immediately deducts the requested sacks from the product's stock.
   Rejected orders remain in Firestore but leave the pending list.
5. Admin completes the sale with a separate **Complete Sale** action
   (`Cash` or `Credit`), which creates the `sales` record. Completing does not
   deduct stock again; the order leaves the queue and appears in Sales History.

All orders are **store pickup only** — there are no delivery addresses, fees,
tracking, or couriers.

#### Sales records

- Sales are created atomically with the matching product stock deductions
- Each sale stores a unique `transactionNumber`, server timestamps, optional
  customer ID and name/phone snapshots, `items`, `grandTotal`, `paymentMethod`
  (`Cash` / `Credit`), `paymentStatus` (`Paid` / `Unpaid`),
  `receivableAmount`, `financialEffectsReversed`, and `status`
  (`Completed` / `Voided`)
- Each item stores `productId`, a product-name snapshot, `sackSizeKg`
  (`25` or `50`), integer `quantitySacks`, the fixed `pricePerSack` snapshot,
  and `subtotal`
- Cash sales are fully paid; credit sales are unpaid and record the full total
  as an outstanding receivable. Partial payments are not supported
- Voiding a sale requires a reason and atomically restores stock to the exact
  product and sack-size fields, marks the transaction `Voided`, and clears its
  receivable. Sale details and price snapshots are retained. Completed sales
  are never deleted
- Stock updates change the per-size `stock25KgSacks` / `stock50KgSacks`
  balances and keep `stockKg` aligned for compatibility with Inventory. Sale
  quantities and validation remain in whole sacks and are never blended across
  sack sizes. Products supporting multiple sizes require a recorded balance for
  every size before they can be sold

### Customer Storefront

Customers use the same app and authentication screens as administrators. After
sign-in, the Firestore `users/{uid}` role determines the destination. Customers
open the Customer Home shell with four tabs:

1. **Home / Products** — active Inventory products with fixed 25 kg / 50 kg
   prices. Unavailable sizes are hidden or disabled, and prices cannot be
   edited.
2. **Cart** — editable quantities with a locked price snapshot.
3. **My Orders** — the customer's own orders only, showing the reference,
   submission date, products, sack sizes/quantities, total, and current status
   (`Pending`, `Confirmed`, `Completed`, or `Rejected`). Submitted orders are
   read-only.
4. **Profile** — read-only details with an **Edit Details** action, a camera
   button on the avatar for adding, replacing, or removing a profile photo,
   editable full name and contact number, account information, and logout.
   Email and role are displayed but not editable.

### Admin Settings

- **Profile** — administrator account details
- **Business Information** — business name, address, and contact number stored
  in `settings/business`
- **Suppliers** — supplier creation, editing, and archiving
- **Security** — change account password (re-authenticates the current
  password; unavailable for Google-only accounts) and sign out

---

## Tech Stack

| Layer | Technology |
| --- | --- |
| Framework | Flutter (Dart SDK `^3.13.7`) |
| Authentication | Firebase Authentication, Google Sign-In |
| Database | Cloud Firestore |
| Media | Cloudinary (unsigned profile-photo uploads) |
| UI | Material 3 theming, custom `CustomPainter` branding |

---

## Getting Started

### Prerequisites

- Flutter SDK (Dart `^3.13.7`)
- A Firebase project with Authentication and Firestore enabled
- Firebase CLI (optional, for deploying rules and indexes)

### Installation

```bash
flutter pub get
```

### Firebase Setup

1. Create or select the Firebase project and add the Android app (the existing
   configuration uses project `castigrain`).
2. Enable **Authentication → Sign-in method → Email/Password** and **Google**.
   Anonymous sign-in is no longer used and can be disabled after accounts are
   migrated.
3. Create the Firestore database.
4. Provision administrator profiles. For each existing Firebase Authentication
   admin account, create `users/{uid}` with `role: "admin"` (Firebase Console
   or trusted server code). Do this **before** deploying the rules so existing
   admins keep access. Without a profile document, the app treats the account as
   a customer.
5. Deploy the included Firestore rules and indexes:

   ```bash
   firebase deploy --only firestore:rules,firestore:indexes
   ```

   Alternatively, paste `firestore.rules` into **Firebase Console → Firestore
   → Rules** and publish. No composite indexes are required by the current
   queries. Deploying rules takes effect immediately for every client.

`firebase.json` points Firestore at `firestore.rules` and
`firestore.indexes.json`.

### Cloudinary Setup

Profile photos upload directly from the app to
`https://api.cloudinary.com/v1_1/qcelhqpe/image/upload`; no Cloudinary API
secret is stored in the app.

1. Create an **unsigned** upload preset named `castigrain` under cloud
   `qcelhqpe`.
2. The preset and cloud name can be overridden at build time with
   `CLOUDINARY_UPLOAD_PRESET` and `CLOUDINARY_CLOUD_NAME`.
3. Uploaded `secure_url` values are stored in `users/{uid}.photoUrl`. Deleting a
   profile photo clears `photoUrl` in Firestore but does not delete the
   Cloudinary asset unless asset cleanup is added separately.

```bash
flutter run \
  --dart-define=CLOUDINARY_CLOUD_NAME=qcelhqpe \
  --dart-define=CLOUDINARY_UPLOAD_PRESET=castigrain
```

### Running the App

```bash
flutter run                    # shared admin/customer app
flutter build apk
flutter analyze
flutter test
```

> **Before deploying rules:** provision `users/{uid}` admin profiles as
> described in [Firebase Setup](#firebase-setup). Deploying the new rules is a
> security change: customers lose all access to admin collections, and accounts
> without a `users` document fall back to the customer role.

---

## Data Model

### `users/{uid}`

| Field | Type | Notes |
| --- | --- | --- |
| `uid` | string | Firebase Authentication UID |
| `email` | string | Account email; not editable from the Profile UI |
| `fullName` | string | Customer-editable display name |
| `contactNumber` | string? | Optional contact number |
| `photoUrl` | string? | Cloudinary profile image URL |
| `role` | string | `admin` or `customer` |
| `createdAt` | timestamp | Server timestamp |
| `updatedAt` | timestamp | Server timestamp |

Registration creates this document with `role: "customer"`. Owners can update
only `fullName`, `contactNumber`, `photoUrl`, and `updatedAt`; security rules
reject any attempt to change `role`, `email`, `uid`, or `createdAt`.
Administrators are provisioned by an operator (Firebase Console or trusted
server code), never by the client.

### `products/{productId}`

| Field | Type | Notes |
| --- | --- | --- |
| `name` | string | Product name |
| `sackSizes` | array | Supported sizes for new stock: `25`, `50`, or both |
| `stockKg` | number | Stock on hand in kilograms |
| `stock25KgSacks` | number? | Explicit stock balance for 25 kg sacks |
| `stock50KgSacks` | number? | Explicit stock balance for 50 kg sacks |
| `sellingPrice25Kg` | number? | Fixed selling price for a 25 kg sack |
| `sellingPrice50Kg` | number? | Fixed selling price for a 50 kg sack |
| `weightedAverageCostPerKg` | number? | Null until purchase records establish cost |
| `isArchived` | boolean | Archived products are hidden from active stock |
| `createdAt` | timestamp | Server timestamp |
| `updatedAt` | timestamp | Server timestamp |

Selling prices are independent. The app never derives one sack price from the
other or from average inventory cost.

The low-stock threshold is not stored per product; it is fixed at 250 kg in the
app. Legacy `variety` and `reorderLevelKg` fields, if present in existing
documents, are ignored.

### `stock_movements/{movementId}`

| Field | Type | Notes |
| --- | --- | --- |
| `productId` | string | Owning product |
| `productName` | string | Snapshot of the product name |
| `createdAt` | timestamp | Server timestamp |
| `type` | string | `opening`, `received`, `deducted`, `adjustment`, `damaged` |
| `quantityKg` | number | Signed change in kilograms |
| `quantitySacks` | number? | Original sack quantity, when entered in sacks |
| `sackSizeKg` | number? | `25` or `50` |
| `previousStockKg` | number | Stock before the movement |
| `newStockKg` | number | Stock after the movement |
| `reason` | string? | User note or reference |
| `referenceType` | string? | `sale` or `purchase` when linked to a document |
| `referenceId` | string? | Related sale or purchase document ID |
| `unitCostPerKg` | number? | Cost used for weighted-average calculations |
| `weightedAverageCostPerKg` | number? | Cost snapshot after the movement |

Stock changes and their movement records are written in the same Firestore
transaction. Movement documents are append-only: the app has no update or
delete path, and Security Rules reject both.

### `suppliers/{supplierId}`

| Field | Type | Notes |
| --- | --- | --- |
| `name` | string | Supplier name |
| `contactPerson` | string? | Optional contact person |
| `phone` | string? | Optional phone number |
| `address` | string? | Optional address |
| `isArchived` | boolean | Archived suppliers are hidden from new purchases |
| `createdAt` | timestamp | Server timestamp |
| `updatedAt` | timestamp | Server timestamp |

Suppliers are created, edited, and archived only in Admin Settings.

### `purchases/{purchaseId}`

| Field | Type | Notes |
| --- | --- | --- |
| `purchaseNumber` | string | `PUR-YYYYMMDD-XXXXXX` reference |
| `purchaseDate` | timestamp | Server timestamp |
| `createdAt` | timestamp | Server timestamp |
| `supplierId` | string | Selected supplier |
| `supplierName` | string | Supplier name snapshot |
| `supplierContactPerson` | string? | Supplier contact snapshot |
| `supplierPhone` | string? | Supplier phone snapshot |
| `supplierAddress` | string? | Supplier address snapshot |
| `items` | array | Purchase lines (maximum 100) |
| `totalPurchaseCost` | number | Sum of `quantitySacks × purchaseCostPerSack` |
| `receivingStatus` | string | `Pending Receipt`, `Received`, or `Cancelled` |
| `paymentStatus` | string | `Paid` or `Unpaid` |
| `inventoryApplied` | boolean | Guards against receiving twice |
| `receivedAt` | timestamp? | Set when received |
| `cancelledAt` | timestamp? | Set when cancelled |
| `cancellationReason` | string? | Optional cancellation note |
| `updatedAt` | timestamp | Server timestamp |

Each purchase item stores `productId`, a product-name snapshot, `sackSizeKg`
(`25` or `50`), integer `quantitySacks`, `purchaseCostPerSack`, and `subtotal`.
Purchase cost is independent from the product's selling price and is never used
to change weighted-average cost.

### `sales/{saleId}`

| Field | Type | Notes |
| --- | --- | --- |
| `transactionNumber` | string | Unique transaction reference |
| `items` | array | Product, size, quantity, and price snapshots |
| `grandTotal` | number | Total sale amount |
| `paymentMethod` | string | `Cash` or `Credit` |
| `paymentStatus` | string | `Paid` or `Unpaid` |
| `receivableAmount` | number | Outstanding balance for credit sales |
| `financialEffectsReversed` | boolean | Set when a sale is voided |
| `status` | string | `Completed` or `Voided` |
| `customerId` / `customerName` / `customerPhone` | string? | Optional customer snapshots |
| timestamps | timestamp | Server timestamps |

The current Sales flow does not collect customer information; new sales are
unassigned. Customer snapshot fields remain for existing records, but the Sales
UI does not read or select `customers` documents. Voiding a sale requires a
reason and atomically restores stock to the exact product and sack-size fields.

### `customer_orders/{orderId}`

| Field | Type | Notes |
| --- | --- | --- |
| `reference` | string | Customer-facing `ORD-...` reference |
| `createdAt` | timestamp | Server timestamp |
| `createdBy` | string | Firebase Auth UID of the signed-in customer |
| `items` | array | Product, size, quantity, and price snapshots |
| `totalAmount` | number | Server-validated total from current Inventory |
| `status` | string | `Pending`, `Confirmed`, `Completed`, or `Rejected` |
| `confirmedAt` | timestamp? | Set when confirmed and stock is deducted |
| `rejectedAt` | timestamp? | Set when rejected |
| `rejectionReason` | string? | Optional admin note |
| `completedAt` | timestamp? | Set when the sale is completed |
| `saleId` | string? | Created `sales` document |
| `stockDeducted` | boolean | True once stock was deducted on confirmation |
| `updatedAt` | timestamp | Server timestamp |

The document ID is the customer screen's deterministic submission key, so a
retried submit returns the existing order instead of creating a duplicate.

### `settings/business`

| Field | Type | Notes |
| --- | --- | --- |
| `name` | string | Business name |
| `address` | string | Business address |
| `contactNumber` | string | Business contact number |

Maintained only by administrators through Admin Settings.

### `order_reservations/{productId}` (legacy)

Older builds reserved confirmed orders in this admin-only collection before
deducting stock. The current flow deducts stock at confirmation, so new orders
no longer write these counters. Existing reservation documents are ignored.

---

## Role-Based Authorization

Security rules read the signed-in account's `users/{uid}.role` document on every
request:

| Capability | Admin | Customer |
| --- | :---: | :---: |
| Read inventory products | Yes | Yes |
| Manage inventory, movements, suppliers | Yes | No |
| Manage purchases and sales | Yes | No |
| Read and process all customer orders | Yes | No |
| Create own customer orders | No | Yes |
| Read own customer orders only | No | Yes |
| Update submitted orders | No | No |
| Read other customers' orders | No | No |
| Edit own profile fields (`fullName`, `contactNumber`, `photoUrl`) | Yes | Yes |
| Edit own `role`, `email`, `uid`, or `createdAt` | No | No |

- Profile owners can update only `fullName`, `contactNumber`, `photoUrl`, and
  `updatedAt`. Rules reject role, email, UID, or creation-time changes, so a
  customer cannot promote themselves to admin.
- Registration can create only the `customer` role. Admin roles must be assigned
  outside the client by a trusted operator.
- Business settings (`settings/business`) are writable only by administrators.
- Admin UI actions remain confirm/reject/prepare/complete only; submitted order
  lines cannot be edited.

The app routes by the same Firestore role after login; the rules remain the
security boundary even if a client bypasses the UI.

---

## Design System

**Warm minimal palette**

| Role | Colour | Hex |
| --- | --- | --- |
| Canvas | Warm neutral | `#F3EEE5` |
| Surface | White | `#FFFFFF` |
| Structural | Taupe | `#AF9F85` |
| Accent | Mustard | `#F5CF60` |
| Ink | Charcoal | `#1A1916` |
| Success | Forest green | `#477A55` |
| Danger | Brick red | `#C44536` |

- Theme definitions live in `lib/theme/app_theme.dart`
- Number, peso, and date formatting live in `lib/utils/inventory_formatters.dart`

---

## Project Structure

```text
lib/
├── main.dart                              # Entry point, Firebase init, role-aware routing
├── firebase_options.dart                  # Generated Firebase configuration
├── models/
│   ├── app_user.dart                      # Account profile, role, registration fields
│   ├── business_info.dart                 # Business name, address, contact number
│   ├── customer_order.dart                # Submitted order and status lifecycle
│   ├── product.dart                       # Product, SackSize, ProductDraft
│   ├── purchase.dart                      # Purchase cart, records, and calculations
│   ├── sale.dart                          # Cart, sale snapshots, and calculations
│   ├── stock_movement.dart                # Movement types and records
│   └── supplier.dart                      # Supplier and SupplierDraft
├── screens/
│   ├── login_screen.dart                  # Shared sign-in and role routing
│   ├── register_screen.dart               # Customer registration (customer role only)
│   ├── dashboard_screen.dart              # Admin dashboard (live Firestore data)
│   ├── main_shell.dart                    # Admin navigation and repository wiring
│   ├── inventory_screen.dart              # Firestore inventory list and summary
│   ├── transactions_screen.dart           # Customer order queue
│   ├── sales_history_screen.dart          # Sales history page and filters
│   ├── customer_order_details_screen.dart # Confirm/reject/complete
│   ├── customer/                          # Signed-in customer shell and tabs
│   ├── purchases_screen.dart              # Purchases list, payments, filters
│   ├── new_purchase_screen.dart           # Supplier selection, cart, and saving
│   ├── purchase_details_screen.dart       # Receiving, cancelling, and payments
│   ├── admin_settings_screen.dart         # Profile, business info, suppliers, security
│   ├── add_product_screen.dart            # Create product and opening stock
│   ├── edit_product_screen.dart           # Edit descriptive details only
│   ├── product_details_screen.dart        # Details and movement history
│   └── stock_adjustment_screen.dart       # Record stock movements
├── services/
│   ├── user_repository.dart               # Profile/role repository contract
│   ├── firestore_user_repository.dart     # users/{uid} profiles and roles
│   ├── profile_photo_repository.dart      # Cloudinary avatar uploads
│   ├── business_info_repository.dart      # Business info contract
│   ├── firestore_business_info_repository.dart # settings/business persistence
│   ├── account_security_service.dart      # Password change and sign-out
│   ├── inventory_repository.dart          # Inventory repository contract
│   ├── firestore_inventory_repository.dart # Firestore transactions
│   ├── sales_repository.dart              # Sales repository contract
│   ├── firestore_sales_repository.dart    # Atomic checkout and voiding
│   ├── customer_order_repository.dart     # Customer order contract
│   ├── firestore_customer_order_repository.dart # Submit/confirm/complete
│   ├── purchase_repository.dart           # Purchases repository contract
│   ├── firestore_purchase_repository.dart # Atomic receiving/cancelling
│   ├── supplier_repository.dart           # Suppliers repository contract
│   ├── firestore_supplier_repository.dart # Supplier CRUD and archiving
│   └── inventory_calculations.dart        # Conversions, validation, costing
├── theme/
│   └── app_theme.dart                     # Colour palette and theme
├── utils/
│   └── inventory_formatters.dart          # Number, peso, and date formatting
└── widgets/
    ├── app_background.dart                # Shared navy gradient backdrop
    ├── app_bottom_nav.dart                # Shared floating bottom navigation
    ├── app_header.dart                    # Shared brand header
    ├── auth_widgets.dart                  # Shared auth field styling
    ├── customer_order_widgets.dart        # Customer order cards and status chips
    ├── customer_orders_section.dart       # Customer Orders block on Sales
    ├── inventory_widgets.dart             # Shared inventory components
    ├── purchase_widgets.dart              # Shared purchase components
    └── brand_mark.dart                    # Rice-grain logo mark
```

---

## Testing and Quality

```bash
flutter analyze     # Static analysis
flutter test        # Unit, widget, and golden tests
```

The `test/` directory includes repository fakes and coverage for inventory
calculations, purchases, sales, customer-order flows, admin settings, and UI
goldens.

---

<div align="center">

Built for **CastiGrain** with Flutter and Firebase.

</div>
