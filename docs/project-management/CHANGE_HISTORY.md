# YOG MILK — Change History

| Date | Area | Change | Reference |
|---|---|---|---|
| **2026-12-02** | Execution Strategy | Approved incremental 6-milestone Admin + Flutter sequence (start Flutter after `YM-009` & `YM-010` instead of finishing all Admin pages first). | `docs/project-management/MASTER_DEVELOPMENT_ROADMAP.md` |
| **2026-12-02** | Project Management | Established permanent `docs/project-management/` hub with task IDs `YM-001`–`YM-024`. | `docs/project-management/README.md` |
| **2026-12-02** | DB Security & Audit | Narrowed `retailers` UPDATE RLS (`retailers_update_own_only`) and added audited `admin_update_retailer_profile` RPC (`SECURITY` timeline category). | Migrations `001700`–`001900` |
| **2026-12-01** | Admin RBAC & Settings | Aligned DB RBAC to 4 `admin_role`s, added `business_settings` audit trigger & `get_public_business_info()`. | Migrations `001400`–`001600` |
| **2026-11-30** | Database Foundation | Implemented live PostgreSQL schema in `supabase/migrations/` while keeping `DATABASE/schema.sql` at 0 bytes. | `ADR-005`, `000100`–`000700` |
| **2026-10-31** | Scope Governance | Excluded all credit features (`ADR-002`), enforced Non-GST billing (`ADR-010`), switched retailer auth to Phone+OTP (`ADR-012`), simplified delivery to Driver + Common Van (`ADR-013`). | `DEVELOPMENT/DECISIONS_LOG.md` |
