# CastiGrain

A Flutter app for **CastiGrain**, a rice trading inventory and management app for
rice store owners and administrators.

Inventory, Sales, Purchases, and Suppliers are backed by Cloud Firestore.
Authentication uses Firebase Authentication (email/password, registration,
password reset, and Google Sign-In). Dashboard still uses sample data. The
Accounting screen remains in the codebase for existing content but is no longer
part of the bottom navigation.

## Screens

### Login and registration

- Firebase email/password sign-in, registration, and password reset
- Google Sign-In
- Custom rice-grain brand mark drawn with `CustomPainter`
- Inline validation and show/hide password toggle

### Dashboard

![CastiGrain dashboard screen](screenshots/dashboard_screen.png)

- Header with the brand mark, notification bell, and admin avatar
- Summary cards, recent transactions, and low-stock products
- Floating bottom navigation: Dashboard, Inventory, Sales, Purchases
- The admin avatar opens Admin Settings for supplier management

### Inventory

![CastiGrain inventory screen](screenshots/inventory_screen.png)

- Active-product summary: product count, total kilograms, calculated sack
  equivalents, low stock, and out of stock
- Search by product name, with Active/Archived filters
- Product cards show stock in kg, equivalent 25 kg and 50 kg sacks, weighted
  average cost per kg when costing exists, total inventory value, and status
- Add Product captures the product name, supported sack sizes, independent
  fixed selling prices per sack, and opening 25 kg and 50 kg sack quantities
- The low-stock alert is fixed at 250 kg (10 × 25 kg); zero stock is shown as
  Out of Stock. There is no editable reorder-level field
- Opening average cost is not part of product creation. Inventory costing is
  left unset until future purchase records establish it, so the app never
  invents an average cost
- Product details show the append-only stock movement history
- Edit Product changes descriptive details only; stock and history are
  untouched
- Stock adjustments record opening, received, deducted, adjustment, and
  damaged/spoiled movements in kilograms or sacks
- Products can be restored after archiving or permanently deleted while
  archived. Product deletion retains stock movements and completed sales.

Stock is stored in kilograms as the single source of truth. Sack quantities are
converted to kilograms on entry, and equivalent sack counts are always
calculated from the kilogram balance.

### Purchases

- The page title row, search field, filter button, and card spacing match the
  Inventory screen
- Search by reference, supplier, or product, with a receiving-status filter and
  All / Paid / Unpaid payment navigation
- New Purchase selects an existing supplier and lets the user add products at an
  editable purchase cost per sack. The product step offers existing Inventory
  products or a brand-new product name, and the sack size is chosen freely as
  25 kg or 50 kg rather than being limited to the product's current sizes. A
  product purchased in both 25 kg and 50 kg is kept as two separate cart lines
- A brand-new product is created with zero stock when the purchase is saved. It
  has no selling price until one is set in Inventory, and receiving the purchase
  adds the purchased sacks and any newly used sack size
- The purchase total is always `quantity × purchase cost per sack`. Selling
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
- Payment status (`Paid` / `Unpaid`) is independent from receiving status and can
  be changed at any time, including after receiving or cancellation

Supplier creation and editing live in Admin Settings. The Purchases flow only
selects from the suppliers maintained there.

## Data model

Inventory uses two Firestore collections.

### `products/{productId}`

| Field                      | Type      | Notes                                            |
| -------------------------- | --------- | ------------------------------------------------ |
| `name`                     | string    | Product name                                     |
| `sackSizes`                | array     | Supported sizes for new stock: `25`, `50`, or both |
| `stockKg`                  | number    | Stock on hand in kilograms                       |
| `stock25KgSacks`            | number?   | Explicit stock balance for 25 kg sacks           |
| `stock50KgSacks`            | number?   | Explicit stock balance for 50 kg sacks           |
| `sellingPrice25Kg`         | number?   | Fixed selling price for a 25 kg sack             |
| `sellingPrice50Kg`         | number?   | Fixed selling price for a 50 kg sack             |
| `weightedAverageCostPerKg` | number?   | Null until future purchase records establish cost |
| `isArchived`               | boolean   | Archived products are hidden from active stock   |
| `createdAt`                | timestamp | Server timestamp                                 |
| `updatedAt`                | timestamp | Server timestamp                                 |

Selling prices are independent. The app never derives one sack price from the
other or from average inventory cost.

The low-stock threshold is not stored per product; it is fixed at 250 kg in the
app. Legacy `variety` and `reorderLevelKg` fields, if present in existing
documents, are ignored.

### `stock_movements/{movementId}`

| Field                      | Type      | Notes                                            |
| -------------------------- | --------- | ------------------------------------------------ |
| `productId`                | string    | Owning product                                   |
| `productName`              | string    | Snapshot of the product name                     |
| `createdAt`                | timestamp | Server timestamp                                 |
| `type`                     | string    | `opening`, `received`, `deducted`, `adjustment`, `damaged` |
| `quantityKg`               | number    | Signed change in kilograms                       |
| `quantitySacks`            | number?   | Original sack quantity, when entered in sacks    |
| `sackSizeKg`               | number?   | `25` or `50`                                     |
| `previousStockKg`          | number    | Stock before the movement                        |
| `newStockKg`               | number    | Stock after the movement                         |
| `reason`                   | string?   | User note or reference                           |
| `referenceType`            | string?   | `sale` or `purchase` when linked to a document   |
| `referenceId`              | string?   | Related sale or purchase document ID             |
| `unitCostPerKg`            | number?   | Cost used for weighted-average calculations      |
| `weightedAverageCostPerKg` | number?   | Cost snapshot after the movement                 |

Stock changes and their movement records are written in the same Firestore
transaction. Movement documents are append-only: the app has no update or delete
path, and Security Rules reject both.

### `suppliers/{supplierId}`

| Field           | Type      | Notes                                      |
| --------------- | --------- | ------------------------------------------ |
| `name`          | string    | Supplier name                              |
| `contactPerson` | string?   | Optional contact person                    |
| `phone`         | string?   | Optional phone number                      |
| `address`       | string?   | Optional address                           |
| `isArchived`    | boolean   | Archived suppliers are hidden from new purchases |
| `createdAt`     | timestamp | Server timestamp                           |
| `updatedAt`     | timestamp | Server timestamp                           |

Suppliers are created, edited, and archived only in Admin Settings.

### `purchases/{purchaseId}`

| Field                    | Type      | Notes                                                |
| ------------------------ | --------- | ---------------------------------------------------- |
| `purchaseNumber`         | string    | `PUR-YYYYMMDD-XXXXXX` reference                      |
| `purchaseDate`           | timestamp | Server timestamp                                     |
| `createdAt`              | timestamp | Server timestamp                                     |
| `supplierId`             | string    | Selected supplier                                    |
| `supplierName`           | string    | Supplier name snapshot                               |
| `supplierContactPerson`  | string?   | Supplier contact snapshot                            |
| `supplierPhone`          | string?   | Supplier phone snapshot                              |
| `supplierAddress`        | string?   | Supplier address snapshot                            |
| `items`                  | array     | Purchase lines (maximum 100)                         |
| `totalPurchaseCost`      | number    | Sum of `quantitySacks × purchaseCostPerSack`         |
| `receivingStatus`        | string    | `Pending Receipt`, `Received`, or `Cancelled`        |
| `paymentStatus`          | string    | `Paid` or `Unpaid`                                   |
| `inventoryApplied`       | boolean   | Guards against receiving twice                       |
| `receivedAt`             | timestamp?| Set when received                                    |
| `cancelledAt`            | timestamp?| Set when cancelled                                   |
| `cancellationReason`     | string?   | Optional cancellation note                           |
| `updatedAt`              | timestamp | Server timestamp                                     |

Each purchase item stores `productId`, a product-name snapshot, `sackSizeKg`
(`25` or `50`), integer `quantitySacks`, `purchaseCostPerSack`, and `subtotal`.
Purchase cost is independent from the product's selling price and is never used
to change weighted-average cost.

### Sales

The Sales screen is dedicated to sales history and the cart/checkout flow.

#### `sales/{saleId}`

Sales are created atomically with the matching product stock deductions. Each
sale stores a unique `transactionNumber`, server timestamps, optional customer
ID and name/phone snapshots, `items`, `grandTotal`, `paymentMethod`
(`Cash`/`Credit`), `paymentStatus` (`Paid`/`Unpaid`), `receivableAmount`,
`financialEffectsReversed`, and `status` (`Completed`/`Voided`). Each item
stores `productId`, the product-name snapshot, `sackSizeKg` (`25` or `50`),
integer `quantitySacks`, the fixed `pricePerSack` snapshot, and `subtotal`.
Cash sales are fully paid; credit sales are unpaid and record the full total as
an outstanding receivable. Partial payments are not supported.

Voiding a sale requires a reason and atomically restores stock to the exact
product and sack-size fields, marks the transaction Voided, and clears its
receivable. Sale details and item price snapshots are retained. Completed sales
are never deleted.

#### `customers/{customerId}`

The current Sales flow does not collect customer information; new sales are
unassigned. Customer snapshot fields remain in the sales schema for existing
records, but the Sales UI does not read or select customer documents.

Sales stock updates change the per-size `stock25KgSacks` /
`stock50KgSacks` balances and keep the existing `stockKg` total aligned for
compatibility with the current Inventory screens. Sale quantities and stock
validation remain in whole sacks and are never blended across sack sizes.
Sales can use the legacy kilogram balance for products with only one supported
sack size because its sack count is unambiguous. Products supporting multiple
sizes require a recorded stock balance for every size before they can be sold.

## Firebase setup

1. Create or select the Firebase project and add the Android app (the existing
   configuration uses project `castigrain`).
2. Enable **Authentication → Sign-in method → Email/Password** and **Google**.
3. Create the Firestore database.
4. Deploy the included rules and indexes:

   ```bash
   firebase deploy --only firestore:rules,firestore:indexes
   ```

   Or paste `firestore.rules` into **Firebase Console → Firestore → Rules** and
   publish. No composite indexes are required by the current queries.

`firebase.json` points Firestore at `firestore.rules` and
`firestore.indexes.json`.

### Authorization limitation

The rules require `request.auth != null` for every inventory read and write, so
signed-out users have no access. However, registration is open, and there is no
custom-claim or allow-list check. Any account that can register can therefore
read and change inventory, create sales, void completed sales, and manage
suppliers and purchases. Firebase Authentication by itself does **not** provide
admin-only access. Supplier and purchase documents are readable and writable by
authenticated users, subject to the purchase status-transition rules. Customer
documents are readable by authenticated users and cannot be changed through
these rules.

To restrict inventory to administrators, add a trusted way to assign an admin
custom claim (for example, a Cloud Function callable only by an existing admin),
then require that claim in the rules before allowing inventory writes. Until
then, treat every registered account as an inventory user.

## Palette (60-30-10)

| Role      | Colour | Hex       |
| --------- | ------ | --------- |
| Primary   | Navy   | `#0B1325` |
| Secondary | Sage   | `#A9CDBE` |
| Accent    | Gold   | `#F2B53A` |

## Structure

```
lib/
├── main.dart                      # App entry, Firebase initialization, routing
├── firebase_options.dart          # Generated Firebase configuration
├── models/
│   ├── product.dart               # Product, SackSize, ProductDraft
│   ├── purchase.dart              # Purchase cart, records, and calculations
│   ├── sale.dart                  # Cart, sale snapshots, and calculations
│   ├── stock_movement.dart        # Movement types and records
│   └── supplier.dart              # Supplier and SupplierDraft
├── screens/
│   ├── login_screen.dart          # Firebase sign-in
│   ├── register_screen.dart       # Account registration
│   ├── dashboard_screen.dart      # Dashboard (sample data)
│   ├── main_shell.dart            # Bottom navigation and repository wiring
│   ├── inventory_screen.dart      # Firestore inventory list and summary
│   ├── transactions_screen.dart   # Sales list, cart, checkout, and voiding
│   ├── purchases_screen.dart      # Purchases list, payment navigation, filters
│   ├── new_purchase_screen.dart   # Supplier selection, cart, and saving
│   ├── purchase_details_screen.dart# Receiving, cancelling, and payments
│   ├── admin_settings_screen.dart # Supplier management
│   ├── add_product_screen.dart    # Create product and opening stock
│   ├── edit_product_screen.dart   # Edit descriptive details only
│   ├── product_details_screen.dart# Details and movement history
│   └── stock_adjustment_screen.dart# Record stock movements
├── services/
│   ├── inventory_repository.dart          # Repository contract
│   ├── firestore_inventory_repository.dart# Firestore transactions
│   ├── sales_repository.dart              # Sales repository contract
│   ├── firestore_sales_repository.dart    # Atomic checkout and voiding
│   ├── purchase_repository.dart           # Purchases repository contract
│   ├── firestore_purchase_repository.dart # Atomic receiving/cancelling
│   ├── supplier_repository.dart           # Suppliers repository contract
│   ├── firestore_supplier_repository.dart # Supplier CRUD and archiving
│   └── inventory_calculations.dart        # Conversions/validation/costing
├── theme/app_theme.dart           # Colour palette and theme
├── utils/inventory_formatters.dart# Number, peso, and date formatting
└── widgets/
    ├── app_background.dart        # Shared navy gradient backdrop
    ├── app_bottom_nav.dart        # Shared floating bottom navigation
    ├── app_header.dart            # Shared brand header
    ├── auth_widgets.dart          # Shared auth field styling
    ├── inventory_widgets.dart     # Shared inventory components
    ├── purchase_widgets.dart      # Shared purchase components
    └── brand_mark.dart            # Rice-grain logo mark
```

## Run

```bash
flutter pub get
flutter run
flutter analyze
flutter test
```
