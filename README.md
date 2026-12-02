# CastiGrain

A UI-only mobile prototype for **CastiGrain**, a rice trading inventory and
management app for rice store owners and administrators.

All figures are static sample data. There is no backend, database, API, or
authentication. Navigation between the implemented screens works; actions that
would change data are visual placeholders.

## Screens

### Login

![CastiGrain login screen](screenshots/login_screen.png)

- Custom rice-grain brand mark drawn with `CustomPainter`
- Email / username and password fields with inline validation
- Show / hide password toggle, forgot-password action, and Google placeholder
- Simulated sign-in navigates to the dashboard (any email/username and a
  6+ character password)

### Dashboard

![CastiGrain dashboard screen](screenshots/dashboard_screen.png)

- Header with the brand mark, notification bell, and admin avatar
- Four summary cards: total products, total stock, today's sales, and low stock
- Recent sales and purchase transactions
- Low-stock rice products with reorder hints
- Floating bottom navigation: Dashboard, Inventory, Transactions, Accounting
- Scrollable on compact phones; all data is local and static

### Inventory

![CastiGrain inventory screen](screenshots/inventory_screen.png)

- Header with the brand mark and an "Inventory" title
- Summary tiles: 5 products, 825 kg total stock, 2 low-stock items
- Search field that filters the list by product name or variety
- Five rice product cards with variety, stock in kg, and status pills
- Gold low-stock borders and "Low Stock" pills for fast scanning
- Prominent gold "Add Product" button and the four-tab bottom navigation
- Dashboard and Inventory tabs navigate; other actions are placeholders

## Palette (60-30-10)

| Role      | Colour | Hex       |
| --------- | ------ | --------- |
| Primary   | Navy   | `#0B1325` |
| Secondary | Sage   | `#A9CDBE` |
| Accent    | Gold   | `#F2B53A` |

## Structure

```
lib/
├── main.dart                    # App entry and MaterialApp theme wiring
├── screens/
│   ├── login_screen.dart        # Login UI and form state
│   ├── dashboard_screen.dart    # Dashboard UI with static sample data
│   └── inventory_screen.dart    # Inventory list, summary, and search
├── theme/app_theme.dart         # Colour palette and theme
└── widgets/
    ├── app_background.dart      # Shared navy gradient backdrop
    ├── app_bottom_nav.dart      # Shared floating bottom navigation
    ├── app_header.dart          # Shared brand header
    └── brand_mark.dart          # Rice-grain logo mark
```

## Run

```bash
flutter pub get
flutter run
flutter test
```
