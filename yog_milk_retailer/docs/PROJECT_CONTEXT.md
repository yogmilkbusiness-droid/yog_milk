# Project Context — Yog Milk Retailer Application

## 1. Project Overview
- **Application Name**: Yog Milk Retailer App
- **Target Platform**: Android (Flutter)
- **Target Audience**: B2B Dairy Retailers (Dairy parlors, kirana stores, sweet marts, tea stalls, and wholesale distributors in Western Maharashtra).
- **Core Purpose**: Enables dairy retailers to place daily dawn-drop dairy orders, manage crates and volume, track order/payment/delivery lifecycle, access Non-GST commercial farm bills, and review purchase analytics.
- **Repository Root**: `c:\Users\rosha\OneDrive\Desktop\Yogmilk\yog_milk\yog_milk_retailer`
- **Connected Test Device**: OPPO CPH2487 (`9ce8b5c9`), Android 16 (API 36).

---

## 2. Technology Stack

### Frontend Mobile Application
- **Framework**: Flutter 3.50.0 (Channel stable)
- **Language**: Dart 3.14.0
- **State Management & DI**: Flutter Riverpod (`flutter_riverpod: ^2.6.1`)
- **Navigation & Routing**: GoRouter (`go_router: ^17.5.0`)
- **Design System & UI**: Material 3, Custom Yog Design System (`AppColors`, `AppTypography`, `AppSpacing`, `AppRadius`, `YogWidgets`)
- **Graphics & Visuals**: `flutter_svg: ^2.3.2`, `cached_network_image: ^3.4.1`, `fl_chart: ^1.3.0`
- **Localization**: Trilingual engine (English `en`, Hindi `hi`, Marathi `mr`) via `flutter_localizations` & `intl: ^0.20.2`
- **Local Persistence**: `shared_preferences: ^2.5.6`
- **Build System**: Android Gradle Plugin 9.1.1, Gradle Wrapper 9.3.1, Kotlin 2.4.10, JDK 17 (Temurin-17.0.21+9), NDK 28.2.13676358.

### Backend & Cloud Architecture (Planned / Blueprint)
- **Database & Identity**: Supabase (PostgreSQL 15+)
- **Planned Authentication**: Supabase Auth (Phone Number + OTP via MSG91 Send SMS Hook) — currently simulated via `MockAuthRepository` in Phase 4 UI Implementation.
- **Authorization**: PostgreSQL Row Level Security (RLS) for tenant isolation
- **Storage**: Supabase Storage (Private buckets for Non-GST PDF commercial invoices and product media)
- **Payment Gateway**: Razorpay (Client SDK + Webhook verification)

---

## 3. Project Directory Structure

```
yog_milk_retailer/
├── android/                           # Native Android Gradle project configuration
├── docs/                              # Mandatory Project Markdown Documentation
│   ├── PROJECT_CONTEXT.md             # Project overview & technology stack
│   ├── CLIENT_REQUIREMENTS.md         # Detailed business & operational requirements
│   ├── REQUIREMENTS_TRACEABILITY.md   # Matrix tracking requirements to code & tests
│   ├── IMPLEMENTATION_LOG.md          # Chronological log of engineering tasks
│   ├── ARCHITECTURE.md                # System topology, data flow, & security model
│   └── TESTING_CHECKLIST.md           # Comprehensive QA & test verification checklist
├── lib/
│   ├── main.dart                      # App entry point, ProviderScope initialization
│   ├── app.dart                       # MaterialApp.router, ThemeData, localization setup
│   └── src/
│       ├── core/                      # Cross-cutting platform infrastructure
│       │   ├── constants/             # AppConstants, AssetPaths
│       │   ├── design_system/         # Design tokens (Colors, Typography, Spacing, Radius) and YogWidgets
│       │   ├── error_handling/        # AppException hierarchy, ErrorBoundary
│       │   ├── localization/          # AppLocalizations, LocaleController (en, hi, mr)
│       │   ├── mock_engine/           # In-memory mock repositories, state controllers, seed data
│       │   │   ├── contracts/         # Abstract repository interfaces
│       │   │   ├── persistence/       # SharedPreferences mock storage service
│       │   │   └── seed/              # Mock seed data (retailers, products, orders, invoices)
│       │   └── router/                # Centralized GoRouter routing table
│       └── features/                  # Domain feature modules
│           ├── account/               # Account profile, addresses, business info, account on hold
│           ├── auth/                  # Phone login, OTP verification, 4-step registration, approval pending, mock scenario sheet
│           ├── cart/                  # Morning basket, crate calculation, non-GST bill summary
│           ├── catalog/               # Category tabs, live search, product detail, quick add, reorder review
│           ├── checkout/              # Schedule gate check, debt block check, COD/online payment
│           ├── home/                  # Schedule banner, retailer greeting, usual order, active orders
│           ├── invoices/              # Non-GST commercial invoices list, detail, and PDF preview
│           ├── notifications/         # Operational alerts feed, category filters
│           ├── onboarding/            # 3-slide value proposition carousel
│           ├── orders/                # Orders list, order detail, success screen, delivery tracking
│           ├── payments/              # Payment history ledger, pending COD alert
│           ├── purchases/             # Purchases analytics, top staples, monthly volume
│           └── splash/                # App boot & session check
├── test/                              # Automated unit and widget tests (64/64 passing)
├── pubspec.yaml                       # Dependencies and assets configuration
└── YOGMILK_CHANGELOG.md               # Historical change tracking log
```

---

## 4. Current Project Status Summary
- **UI/UX State**: Fully developed Material 3 interface across 14 feature modules and 20+ screens. Responsive across compact Android viewports (360dp, 375dp, 393dp).
- **Code Quality**: 0 analyzer warnings or errors (`flutter analyze` clean).
- **Test Coverage**: 64 automated unit and widget tests passing with 100% pass rate.
- **Database Schema**: Production PostgreSQL schema fully authored in `yog_milk/DATABASE/schema.sql` (15 tables, 7 enums, Row Level Security policies, atomic `submit_retailer_order` procedure, schedule gates, and seed catalog).
- **Data Layer State**: Runs on an in-memory `mock_engine` with repository abstractions and seed data, fully schema-compatible with the Supabase schema. Live Supabase database connection and Razorpay SDK are pending configuration.
- **Physical Device**: Verified running on OPPO CPH2487 (Android 16 / API 36) with Impeller Vulkan backend.
