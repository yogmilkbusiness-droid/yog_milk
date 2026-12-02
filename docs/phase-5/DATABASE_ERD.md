# YOG MILK — Database Entity-Relationship Diagram (`DATABASE_ERD.md`)
*Synchronized 24-Table Topology | Date: 1 December 2026 (Phase 5.1)*

```mermaid
erDiagram
    profiles ||--o| user_roles : "holds staff role"
    profiles ||--o| retailers : "owns shop"
    profiles ||--o{ device_tokens : "registers FCM tokens"
    retailers ||--o{ retailer_addresses : "has drop points"
    retailers ||--o{ retailer_documents : "submits KYC"
    retailers ||--o{ retailer_timeline_events : "logs events"
    categories ||--o{ products : "groups SKUs"
    ordering_schedules ||--o{ ordering_schedule_exceptions : "has holidays"

    retailers ||--o{ orders : "places"
    orders ||--|{ order_items : "contains snapshots"
    products ||--o{ order_items : "referenced in"
    orders ||--o{ order_status_history : "logs triad"

    orders ||--|| payments : "summarized by 1:1"
    payments ||--o{ payment_transactions : "accumulates immutable tx"
    retailers ||--o{ payments : "owes/settles"

    orders ||--|| deliveries : "dispatched via 1:1"
    deliveries ||--o{ delivery_status_history : "logs transit"

    orders ||--|| invoices : "billed via 1:1"
    invoices ||--|{ invoice_items : "contains snapshots"

    profiles ||--o{ notifications : "receives"
    profiles ||--o{ audit_logs : "acts in"
```
