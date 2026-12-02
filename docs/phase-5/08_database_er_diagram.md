# YOG MILK — Stage 5C: Database Entity-Relationship Diagram
*Visual Schema Topology (Mermaid ER Diagram)*
*Date: 30 November 2026*

```mermaid
erDiagram
    profiles ||--o| user_roles : "has staff role"
    profiles ||--o| retailers : "owns shop profile"
    retailers ||--o{ retailer_addresses : "has drop points"
    retailers ||--o{ retailer_documents : "submits KYC"
    retailers ||--o{ retailer_timeline_events : "logs lifecycle"
    categories ||--o{ products : "groups SKUs"
    ordering_schedules ||--o{ ordering_schedule_exceptions : "defines holidays"

    retailers ||--o{ orders : "places"
    orders ||--|{ order_items : "contains snapshots"
    products ||--o{ order_items : "referenced in"
    orders ||--o{ order_status_history : "tracks triad"

    orders ||--o{ payments : "settled via"
    retailers ||--o{ payments : "pays"
    orders ||--|| deliveries : "dispatched via 1:1"
    deliveries ||--o{ delivery_status_history : "tracks transit"

    orders ||--|| invoices : "billed via 1:1"
    invoices ||--|{ invoice_items : "contains snapshots"

    profiles ||--o{ notifications : "receives"
    profiles ||--o{ audit_logs : "performs"

    profiles {
        uuid id PK
        text full_name
        text phone UK
        app_language preferred_language
    }

    retailers {
        uuid id PK
        uuid user_id FK
        text account_code UK
        text business_name
        retailer_status approval_status
        boolean has_pending_payment_block
    }

    orders {
        uuid id PK
        text order_code UK
        uuid retailer_id FK
        order_status order_status
        payment_status payment_status
        delivery_status delivery_status
        payment_method payment_method
        numeric total_payable
    }

    payments {
        uuid id PK
        text payment_code UK
        uuid order_id FK
        uuid retailer_id FK
        numeric amount
        numeric amount_received
        payment_status payment_status
        text receipt_number
    }

    deliveries {
        uuid id PK
        text delivery_code UK
        uuid order_id FK
        text driver_name
        text driver_phone
        text common_van_info
        delivery_status delivery_status
    }

    invoices {
        uuid id PK
        text invoice_number UK
        uuid order_id FK
        numeric total_payable
        numeric amount_received
        numeric balance_due
        invoice_status status
        boolean is_gst_exempt
    }
```
