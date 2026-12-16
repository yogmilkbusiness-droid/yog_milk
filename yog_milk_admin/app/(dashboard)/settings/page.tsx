"use client";

import { useState, useMemo, useEffect, useCallback } from "react";
import {
  Settings,
  Users,
  ShieldCheck,
  Building,
  CreditCard,
  Bell,
  Save,
  Plus,
  UserCheck,
  CheckCircle2,
  Lock,
  Mail,
  Phone,
  MapPin,
  FileText,
  Clock,
  Layers,
  X,
  Edit2,
  AlertCircle,
  RefreshCw,
  Eye,
  EyeOff,
  KeyRound,
} from "lucide-react";
import { PageHeading } from "@/components/layout/PageHeading";
import { AdminUser, AdminRole } from "@/lib/contracts/settings";
import {
  ADMIN_ROLE_LABELS,
  getPermissionsForRole,
} from "@/lib/auth/admin-rbac";
import { useAdminAuth } from "@/components/auth/AuthContext";
import { BusinessSettingsData } from "@/lib/contracts/business-settings";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import {
  BusinessSettingsError,
  SupabaseBusinessSettingsRepository,
} from "@/lib/repositories/business-settings-repository";
import {
  BusinessSettingsService,
  getPendingConfigurationFields,
} from "@/lib/services/business-settings-service";
import { SupabaseStaffRepository } from "@/lib/repositories/staff-repository";
import { cn } from "@/lib/utils";

const EMPTY_BUSINESS_SETTINGS: BusinessSettingsData = {
  id: 1,
  firmName: "",
  legalEntityName: "",
  fssaiLicenseNumber: "",
  centralHubAddress: "",
  operationalPhone: "",
  escalationEmail: "",
  invoiceSubtitle: "",
  invoiceReturnMemo: "",
  defaultDeliverySlot: "",
  dawnCutoffBufferMinutes: 0,
  deliveryFee: "0.00",
  freeDeliveryThreshold: "0.00",
  codMaxOrderAmount: null,
  strictNonGstCompliance: true,
  updatedBy: null,
  updatedAt: "",
};

export default function SettingsPage() {
  const [settings, setSettings] = useState<BusinessSettingsData>(
    EMPTY_BUSINESS_SETTINGS
  );
  const { user: currentAdmin } = useAdminAuth();
  const [adminUsers, setAdminUsers] = useState<AdminUser[]>([]);
  const [staffLoadError, setStaffLoadError] = useState<string | null>(null);
  const [isClientLoaded, setIsClientLoaded] = useState(false);
  const [isSaving, setIsSaving] = useState(false);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [saveError, setSaveError] = useState<string | null>(null);

  const getSettingsService = useCallback(() => {
    const supabase = createSupabaseBrowserClient();
    const repository = new SupabaseBusinessSettingsRepository(supabase);
    return new BusinessSettingsService(repository);
  }, []);

  // Active Tab
  const [activeTab, setActiveTab] = useState<"BUSINESS" | "STAFF_RBAC" | "DISPATCH_DEFAULTS">("BUSINESS");

  // Invite Admin Modal
  const [isInviteModalOpen, setIsInviteModalOpen] = useState(false);
  const [newUserName, setNewUserName] = useState("");
  const [newUserEmail, setNewUserEmail] = useState("");
  const [newUserRole, setNewUserRole] = useState<AdminRole>("DISPATCH_COORDINATOR");

  // Toast feedback
  const [toastMessage, setToastMessage] = useState<string | null>(null);

  // Change Password State
  const { user: currentAdminUser } = useAdminAuth();
  const [currentPassword, setCurrentPassword] = useState("");
  const [newPassword, setNewPassword] = useState("");
  const [confirmNewPassword, setConfirmNewPassword] = useState("");
  const [showChangePasswords, setShowChangePasswords] = useState(false);
  const [isChangingPassword, setIsChangingPassword] = useState(false);
  const [passwordError, setPasswordError] = useState<string | null>(null);

  const loadSettings = useCallback(async () => {
    setLoadError(null);
    try {
      const liveSettings = await getSettingsService().load();
      setSettings(liveSettings);
    } catch (err) {
      const message =
        err instanceof BusinessSettingsError
          ? err.message
          : err instanceof Error
            ? err.message
            : "Unable to load business settings from Supabase.";
      setLoadError(message);
    } finally {
      setIsClientLoaded(true);
    }
  }, [getSettingsService]);

  const loadStaff = useCallback(async () => {
    setStaffLoadError(null);
    try {
      const repo = new SupabaseStaffRepository(createSupabaseBrowserClient());
      setAdminUsers(await repo.listStaff());
    } catch (err) {
      setStaffLoadError(
        err instanceof Error ? err.message : "Unable to load staff roles from Supabase."
      );
      setAdminUsers([]);
    }
  }, []);

  useEffect(() => {
    void loadStaff();
    void loadSettings();
  }, [loadSettings, loadStaff]);

  const showToast = (msg: string) => {
    setToastMessage(msg);
    setTimeout(() => {
      setToastMessage(null);
    }, 3500);
  };

  // Save Business Settings to Supabase
  const handleSaveSettings = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaveError(null);
    setIsSaving(true);
    try {
      const updated = await getSettingsService().save({
        firmName: settings.firmName,
        legalEntityName: settings.legalEntityName,
        fssaiLicenseNumber: settings.fssaiLicenseNumber,
        centralHubAddress: settings.centralHubAddress,
        operationalPhone: settings.operationalPhone,
        escalationEmail: settings.escalationEmail,
        invoiceSubtitle: settings.invoiceSubtitle,
        invoiceReturnMemo: settings.invoiceReturnMemo,
      });
      setSettings(updated);
      showToast("Shop & bill settings saved to Supabase.");
    } catch (err) {
      const message =
        err instanceof BusinessSettingsError
          ? err.message
          : "Failed to save business settings.";
      setSaveError(message);
    } finally {
      setIsSaving(false);
    }
  };

  const pendingFields = useMemo(
    () => (settings.updatedAt ? getPendingConfigurationFields(settings) : []),
    [settings]
  );

  // Update Staff Role (SUPER_ADMIN only, protects last SUPER_ADMIN)
  const handleRoleChange = async (user: AdminUser, nextRole: AdminRole) => {
    try {
      const repo = new SupabaseStaffRepository(createSupabaseBrowserClient());
      await repo.updateStaffRole(user.id, nextRole);
      await loadStaff();
      showToast(`Updated ${user.name} role to ${ADMIN_ROLE_LABELS[nextRole]}`);
    } catch (err) {
      showToast(err instanceof Error ? err.message : "Failed to update role.");
    }
  };

  // Toggle user active status (protects self and last SUPER_ADMIN)
  const handleToggleUserStatus = async (user: AdminUser) => {
    const nextActive = user.status !== "ACTIVE";
    try {
      const repo = new SupabaseStaffRepository(createSupabaseBrowserClient());
      await repo.updateStaffStatus(user.id, nextActive, currentAdmin?.id);
      await loadStaff();
      showToast(`Staff access updated to ${nextActive ? "ACTIVE" : "INACTIVE"}`);
    } catch (err) {
      showToast(
        err instanceof Error ? err.message : "Failed to update staff status."
      );
    }
  };

  // Change Password (with current-password re-authentication)
  const handleChangePassword = async (e: React.FormEvent) => {
    e.preventDefault();
    setPasswordError(null);

    if (!currentPassword) {
      setPasswordError("Current password is required.");
      return;
    }
    if (newPassword.length < 8) {
      setPasswordError("New password must be at least 8 characters long.");
      return;
    }
    if (newPassword !== confirmNewPassword) {
      setPasswordError("New password and confirmation do not match.");
      return;
    }

    setIsChangingPassword(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { data: userData, error: userErr } = await supabase.auth.getUser();
      const authEmail = userData.user?.email || currentAdminUser.email;

      if (userErr || !authEmail) {
        setPasswordError(
          "Your session is invalid or expired. Please sign in again."
        );
        return;
      }

      const { error: reauthError } = await supabase.auth.signInWithPassword({
        email: authEmail,
        password: currentPassword,
      });

      if (reauthError) {
        setPasswordError("Current password is incorrect.");
        return;
      }

      const { error: updateError } = await supabase.auth.updateUser({
        password: newPassword,
      });

      if (updateError) {
        setPasswordError(
          updateError.message || "Unable to update password. Please retry."
        );
        return;
      }

      setCurrentPassword("");
      setNewPassword("");
      setConfirmNewPassword("");
      showToast("Administrator password updated successfully.");
    } catch {
      setPasswordError("Network error while updating password.");
    } finally {
      setIsChangingPassword(false);
    }
  };

  if (!isClientLoaded) {
    return (
      <div className="space-y-6">
        <div className="h-8 w-48 bg-dairy-surface-high animate-pulse rounded-lg" />
        <div className="h-96 bg-white border border-dairy-subtle animate-pulse rounded-2xl" />
      </div>
    );
  }

  return (
    <div className="space-y-6">
      {/* Toast Feedback */}
      {toastMessage && (
        <div className="fixed bottom-6 right-6 z-50 bg-primary text-white px-5 py-3 rounded-xl shadow-xl flex items-center gap-3 border border-white/20 animate-in fade-in slide-in-from-bottom-4">
          <CheckCircle2 className="w-5 h-5 text-emerald-400 shrink-0" />
          <span className="text-sm font-medium">{toastMessage}</span>
        </div>
      )}

      {/* Top Banner */}
      <PageHeading title="Settings & Staff" />

      {/* Quick Section Anchor Tabs */}
      <div className="flex flex-wrap items-center gap-2 p-1.5 bg-dairy-surface-low rounded-xl border border-dairy-subtle w-fit text-xs font-semibold">
        <button
          type="button"
          onClick={() => setActiveTab("BUSINESS")}
          className={cn(
            "px-4 py-1.5 rounded-lg transition-all",
            activeTab === "BUSINESS"
              ? "bg-white text-primary shadow-xs font-bold"
              : "text-muted-foreground hover:text-dairy-dark"
          )}
        >
          Business Identity
        </button>

        <button
          type="button"
          onClick={() => setActiveTab("STAFF_RBAC")}
          className={cn(
            "px-4 py-1.5 rounded-lg transition-all",
            activeTab === "STAFF_RBAC"
              ? "bg-white text-primary shadow-xs font-bold"
              : "text-muted-foreground hover:text-dairy-dark"
          )}
        >
          Staff &amp; Roles ({adminUsers.length})
        </button>

        <button
          type="button"
          onClick={() => setActiveTab("DISPATCH_DEFAULTS")}
          className={cn(
            "px-4 py-1.5 rounded-lg transition-all",
            activeTab === "DISPATCH_DEFAULTS"
              ? "bg-white text-primary shadow-xs font-bold"
              : "text-muted-foreground hover:text-dairy-dark"
          )}
        >
          Billing &amp; Delivery Rules
        </button>
      </div>

      {/* ========================================================================= */}
      {/* SECTION 1: DAIRY BUSINESS IDENTITY                                         */}
      {/* ========================================================================= */}
      {activeTab === "BUSINESS" && (
        <form onSubmit={handleSaveSettings} className="space-y-6">
          <section className="bg-white rounded-2xl border border-dairy-subtle p-6 shadow-xs space-y-6">
            <div className="flex items-center justify-between border-b border-dairy-subtle pb-4">
              <div className="flex items-center gap-3">
                <div className="w-10 h-10 rounded-xl bg-dairy-surface-low border border-dairy-subtle flex items-center justify-center text-primary">
                  <Building className="w-5 h-5" />
                </div>
                <div>
                  <h2 className="font-serif text-base font-bold text-primary">
                    Business Details
                  </h2>
                  <p className="text-xs text-muted-foreground">
                    Printed on non-GST commercial invoices and delivery memos.
                  </p>
                </div>
              </div>

              <button
                type="submit"
                disabled={isSaving || Boolean(loadError)}
                className="px-4 py-2 bg-[#051256] text-white rounded-xl text-xs font-semibold hover:bg-[#051256]/90 disabled:opacity-50 transition-all flex items-center gap-2 shadow-xs"
              >
                <Save className="w-4 h-4" />
                <span>{isSaving ? "Saving..." : "Save Changes"}</span>
              </button>
            </div>

            {loadError && (
              <div className="p-4 rounded-xl bg-red-50 border border-red-200 text-red-800 text-xs flex items-center justify-between gap-4">
                <div className="flex items-center gap-2.5">
                  <AlertCircle className="w-4 h-4 shrink-0 text-red-600" />
                  <span>{loadError}</span>
                </div>
                <button
                  type="button"
                  onClick={() => void loadSettings()}
                  className="px-3 py-1.5 rounded-lg bg-white border border-red-200 font-semibold text-red-700 hover:bg-red-100 flex items-center gap-1.5 shrink-0"
                >
                  <RefreshCw className="w-3.5 h-3.5" />
                  <span>Retry</span>
                </button>
              </div>
            )}

            {saveError && (
              <div className="p-3.5 rounded-xl bg-red-50 border border-red-200 text-red-800 text-xs flex items-center gap-2.5">
                <AlertCircle className="w-4 h-4 shrink-0 text-red-600" />
                <span>{saveError}</span>
              </div>
            )}

            {!loadError && pendingFields.length > 0 && (
              <div className="p-3.5 rounded-xl bg-amber-50 border border-amber-200 text-amber-900 text-xs flex items-center gap-2.5">
                <AlertCircle className="w-4 h-4 shrink-0 text-amber-600" />
                <span>
                  Awaiting owner configuration for:{" "}
                  <strong>{pendingFields.join(", ")}</strong> (currently marked{" "}
                  <code>PENDING_CONFIGURATION</code>).
                </span>
              </div>
            )}

            <div className="grid grid-cols-1 md:grid-cols-2 gap-5 text-xs">
              <div>
                <label className="block font-semibold text-slate-700 mb-1.5">
                  Firm Name / Brand
                </label>
                <input
                  type="text"
                  required
                  value={settings.firmName}
                  onChange={(e) => setSettings({ ...settings, firmName: e.target.value })}
                  className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-xs font-bold text-slate-900 focus:outline-none focus:border-[#051256]"
                />
              </div>

              <div>
                <label className="block font-semibold text-slate-700 mb-1.5">
                  Legal Registered Entity
                </label>
                <input
                  type="text"
                  required
                  value={settings.legalEntityName}
                  onChange={(e) => setSettings({ ...settings, legalEntityName: e.target.value })}
                  className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-xs text-slate-800 focus:outline-none focus:border-[#051256]"
                />
              </div>

              <div>
                <label className="block font-semibold text-slate-700 mb-1.5">
                  FSSAI Central Registration Number
                </label>
                <div className="relative">
                  <span className="font-mono font-bold absolute left-3.5 top-2.5 text-slate-400">
                    #
                  </span>
                  <input
                    type="text"
                    required
                    value={settings.fssaiLicenseNumber}
                    onChange={(e) =>
                      setSettings({ ...settings, fssaiLicenseNumber: e.target.value })
                    }
                    className="w-full pl-8 pr-3.5 py-2.5 rounded-xl border border-slate-200 text-xs font-mono font-bold text-[#051256] focus:outline-none focus:border-[#051256]"
                  />
                </div>
              </div>

              <div>
                <label className="block font-semibold text-slate-700 mb-1.5">
                  Operational Support Phone
                </label>
                <input
                  type="text"
                  required
                  value={settings.operationalPhone}
                  onChange={(e) => setSettings({ ...settings, operationalPhone: e.target.value })}
                  className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-xs text-slate-800 focus:outline-none focus:border-[#051256]"
                />
              </div>

              <div className="md:col-span-2">
                <label className="block font-semibold text-slate-700 mb-1.5">
                  Dairy Farm Origin & Chilling Hub Facility Address
                </label>
                <textarea
                  rows={2}
                  required
                  value={settings.centralHubAddress}
                  onChange={(e) => setSettings({ ...settings, centralHubAddress: e.target.value })}
                  className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-xs text-slate-800 focus:outline-none focus:border-[#051256]"
                />
              </div>
            </div>

            {/* Non-GST Invoicing Header Notes */}
            <div className="pt-4 border-t border-dairy-subtle space-y-4">
              <h3 className="font-serif text-sm font-bold text-primary flex items-center gap-2">
                <FileText className="w-4 h-4 text-primary" />
                Invoice Notes &amp; Return Memo
              </h3>

              <div className="grid grid-cols-1 md:grid-cols-2 gap-5 text-xs">
                <div>
                  <label className="block font-medium text-slate-600 mb-1">
                    Invoice Subtitle (Printed below brand name)
                  </label>
                  <input
                    type="text"
                    value={settings.invoiceSubtitle}
                    onChange={(e) => setSettings({ ...settings, invoiceSubtitle: e.target.value })}
                    className="w-full px-3.5 py-2 rounded-xl border border-slate-200 text-xs text-slate-800"
                  />
                </div>

                <div>
                  <label className="block font-medium text-slate-600 mb-1">
                    Customer Memo & Packaging Return Policy
                  </label>
                  <textarea
                    rows={2}
                    value={settings.invoiceReturnMemo}
                    onChange={(e) => setSettings({ ...settings, invoiceReturnMemo: e.target.value })}
                    className="w-full px-3.5 py-2 rounded-xl border border-slate-200 text-xs text-slate-800"
                  />
                </div>
              </div>
            </div>
          </section>
        </form>
      )}

      {activeTab === "BUSINESS" && (
        <form onSubmit={handleChangePassword}>
          <section className="bg-white rounded-2xl border border-slate-200 p-6 shadow-sm space-y-5">
            <div className="flex items-center justify-between border-b border-slate-100 pb-4">
              <div className="flex items-center gap-3">
                <div className="w-10 h-10 rounded-xl bg-slate-100 border border-slate-200 flex items-center justify-center text-[#051256]">
                  <KeyRound className="w-5 h-5" />
                </div>
                <div>
                  <h2 className="font-serif text-base font-bold text-primary">
                    Account Security &amp; Password
                  </h2>
                  <p className="text-xs text-muted-foreground">
                    Verify your current password before changing it.
                  </p>
                </div>
              </div>

              <button
                type="submit"
                disabled={isChangingPassword}
                className="px-4 py-2 bg-[#051256] text-white rounded-xl text-xs font-semibold hover:bg-[#051256]/90 disabled:opacity-50 transition-all flex items-center gap-2 shadow-xs"
              >
                <Lock className="w-4 h-4" />
                <span>
                  {isChangingPassword ? "Updating..." : "Update Password"}
                </span>
              </button>
            </div>

            {passwordError && (
              <div className="p-3.5 rounded-xl bg-red-50 border border-red-200 text-red-800 text-xs flex items-center gap-2.5">
                <AlertCircle className="w-4 h-4 shrink-0 text-red-600" />
                <span>{passwordError}</span>
              </div>
            )}

            <div className="grid grid-cols-1 md:grid-cols-3 gap-5 text-xs">
              <div>
                <label className="block font-semibold text-slate-700 mb-1.5">
                  Current Password
                </label>
                <div className="relative">
                  <input
                    type={showChangePasswords ? "text" : "password"}
                    autoComplete="current-password"
                    required
                    value={currentPassword}
                    onChange={(e) => setCurrentPassword(e.target.value)}
                    className="w-full pl-3.5 pr-9 py-2.5 rounded-xl border border-slate-200 text-xs text-slate-900 focus:outline-none focus:border-[#051256]"
                  />
                  <button
                    type="button"
                    onClick={() => setShowChangePasswords((p) => !p)}
                    aria-label={showChangePasswords ? "Hide passwords" : "Show passwords"}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-700"
                  >
                    {showChangePasswords ? (
                      <EyeOff className="w-4 h-4" />
                    ) : (
                      <Eye className="w-4 h-4" />
                    )}
                  </button>
                </div>
              </div>

              <div>
                <label className="block font-semibold text-slate-700 mb-1.5">
                  New Password
                </label>
                <input
                  type={showChangePasswords ? "text" : "password"}
                  autoComplete="new-password"
                  required
                  value={newPassword}
                  onChange={(e) => setNewPassword(e.target.value)}
                  placeholder="Minimum 8 characters"
                  className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-xs text-slate-900 focus:outline-none focus:border-[#051256]"
                />
              </div>

              <div>
                <label className="block font-semibold text-slate-700 mb-1.5">
                  Confirm New Password
                </label>
                <input
                  type={showChangePasswords ? "text" : "password"}
                  autoComplete="new-password"
                  required
                  value={confirmNewPassword}
                  onChange={(e) => setConfirmNewPassword(e.target.value)}
                  className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-xs text-slate-900 focus:outline-none focus:border-[#051256]"
                />
              </div>
            </div>
          </section>
        </form>
      )}

      {/* ========================================================================= */}
      {/* SECTION 2: STAFF ROLES & RBAC MATRIX                                       */}
      {/* ========================================================================= */}
      {activeTab === "STAFF_RBAC" && (
        <section className="bg-white rounded-2xl border border-dairy-subtle p-6 shadow-xs space-y-6">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 border-b border-dairy-subtle pb-4">
            <div>
              <h2 className="font-serif text-base font-bold text-primary flex items-center gap-2">
                <Users className="w-4 h-4 text-primary" />
                Staff &amp; Role Permissions
              </h2>
              <p className="text-xs text-muted-foreground mt-0.5">
                Assigned roles and operational permissions.
              </p>
            </div>

            <button
              type="button"
              onClick={() => setIsInviteModalOpen(true)}
              className="px-4 py-2 bg-[#051256] text-white rounded-xl text-xs font-semibold hover:bg-[#051256]/90 transition-all flex items-center gap-2 shadow-xs shrink-0"
            >
              <Plus className="w-4 h-4" />
              <span>Invite Staff Member</span>
            </button>
          </div>

          <div className="overflow-x-auto">
            {staffLoadError ? (
              <div className="p-4 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex items-center justify-between gap-4">
                <span>{staffLoadError}</span>
                <button
                  type="button"
                  onClick={() => void loadStaff()}
                  className="px-3 py-1 rounded-lg bg-white border border-rose-200 font-semibold text-rose-700 hover:bg-rose-100"
                >
                  Retry
                </button>
              </div>
            ) : adminUsers.length === 0 ? (
              <div className="p-6 text-center text-xs text-muted-foreground bg-dairy-surface-low rounded-xl border border-dairy-subtle">
                No staff role assignments found in Supabase.
              </div>
            ) : (
            <table className="w-full text-left border-collapse text-xs">
              <thead>
                <tr className="border-b border-slate-200 text-[11px] font-bold uppercase tracking-wider text-slate-500 bg-slate-50/60">
                  <th className="py-3 px-4">Staff Member</th>
                  <th className="py-3 px-4">Assigned Role</th>
                  <th className="py-3 px-4">Catalog & Stock</th>
                  <th className="py-3 px-4">Retailers</th>
                  <th className="py-3 px-4">Orders & Fleet</th>
                  <th className="py-3 px-4">COD Recording</th>
                  <th className="py-3 px-4">Schedule</th>
                  <th className="py-3 px-4">Status</th>
                  <th className="py-3 px-4 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {adminUsers.map((user) => (
                  <tr key={user.id} className="hover:bg-slate-50/70 transition-colors">
                    <td className="py-3.5 px-4">
                      <div className="flex items-center gap-2.5">
                        <div className="w-8 h-8 rounded-xl bg-[#051256] text-white flex items-center justify-center font-bold text-xs shrink-0">
                          {user.avatarInitials}
                        </div>
                        <div>
                          <div className="font-bold text-slate-900">{user.name}</div>
                          <div className="text-[11px] text-slate-400 font-mono">{user.email}</div>
                        </div>
                      </div>
                    </td>

                    <td className="py-3.5 px-4 font-semibold text-slate-700">
                      {currentAdmin?.role === "SUPER_ADMIN" ? (
                        <select
                          aria-label={`Role for ${user.name}`}
                          value={user.role}
                          onChange={(e) =>
                            void handleRoleChange(user, e.target.value as AdminRole)
                          }
                          className="px-2 py-1 rounded-lg border border-slate-200 bg-white text-xs font-semibold text-slate-700"
                        >
                          <option value="SUPER_ADMIN">Super Admin</option>
                          <option value="DISPATCH_COORDINATOR">Dispatch Coordinator</option>
                          <option value="ACCOUNTS_EXECUTIVE">Accounts Executive</option>
                          <option value="WAREHOUSE_SUPERVISOR">Warehouse Supervisor</option>
                        </select>
                      ) : (
                        user.roleLabel
                      )}
                    </td>

                    <td className="py-3.5 px-4">
                      {user.permissions.canManageCatalog ? (
                        <span className="text-emerald-600 font-bold">✓ Full</span>
                      ) : (
                        <span className="text-slate-300">—</span>
                      )}
                    </td>

                    <td className="py-3.5 px-4">
                      {user.permissions.canManageRetailers ? (
                        <span className="text-emerald-600 font-bold">✓ Verify</span>
                      ) : (
                        <span className="text-slate-300">—</span>
                      )}
                    </td>

                    <td className="py-3.5 px-4">
                      {user.permissions.canProgessOrders ? (
                        <span className="text-emerald-600 font-bold">✓ Dispatch</span>
                      ) : (
                        <span className="text-slate-300">—</span>
                      )}
                    </td>

                    <td className="py-3.5 px-4">
                      {user.permissions.canRecordPayments ? (
                        <span className="text-emerald-600 font-bold">✓ Vault Cash</span>
                      ) : (
                        <span className="text-slate-300">—</span>
                      )}
                    </td>

                    <td className="py-3.5 px-4">
                      {user.permissions.canManageSchedule ? (
                        <span className="text-emerald-600 font-bold">✓ Gate Edit</span>
                      ) : (
                        <span className="text-slate-300">—</span>
                      )}
                    </td>

                    <td className="py-3.5 px-4">
                      <span
                        className={cn(
                          "px-2 py-0.5 rounded text-[11px] font-bold",
                          user.status === "ACTIVE"
                            ? "bg-emerald-50 text-emerald-800 border border-emerald-200"
                            : "bg-slate-100 text-slate-600 border border-slate-200"
                        )}
                      >
                        {user.status}
                      </span>
                    </td>

                    <td className="py-3.5 px-4 text-right">
                      <button
                        type="button"
                        onClick={() => handleToggleUserStatus(user)}
                        className="px-2.5 py-1 rounded-lg text-xs font-semibold text-slate-600 hover:bg-slate-100 transition-colors"
                      >
                        {user.status === "ACTIVE" ? "Deactivate" : "Activate"}
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
            )}
          </div>
        </section>
      )}

      {/* ========================================================================= */}
      {/* SECTION 3: OPERATIONAL & BILLING DEFAULTS                                  */}
      {/* ========================================================================= */}
      {activeTab === "DISPATCH_DEFAULTS" && (
        <section className="bg-white rounded-2xl border border-dairy-subtle p-6 shadow-xs space-y-6">
          <div className="border-b border-dairy-subtle pb-4">
            <h2 className="font-serif text-base font-bold text-primary flex items-center gap-2">
              <Clock className="w-4 h-4 text-primary" />
              Delivery Hours &amp; Billing Rules
            </h2>
            <p className="text-xs text-muted-foreground mt-0.5">
              Default morning delivery slot and Non-GST billing details.
            </p>
          </div>

          {loadError ? (
            <div className="p-4 rounded-xl bg-red-50 border border-red-200 text-red-800 text-xs flex items-center justify-between gap-4">
              <div className="flex items-center gap-2.5">
                <AlertCircle className="w-4 h-4 shrink-0 text-red-600" />
                <span>{loadError}</span>
              </div>
              <button
                type="button"
                onClick={() => void loadSettings()}
                className="px-3 py-1.5 rounded-lg bg-white border border-red-200 font-semibold text-red-700 hover:bg-red-100 flex items-center gap-1.5 shrink-0"
              >
                <RefreshCw className="w-3.5 h-3.5" />
                <span>Retry</span>
              </button>
            </div>
          ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 gap-5 text-xs items-stretch">
            <div className="p-4 rounded-xl bg-dairy-surface-low border border-dairy-subtle space-y-2 h-full">
              <h3 className="font-serif text-sm font-bold text-primary block">Morning Delivery Hours</h3>
              <p className="text-muted-foreground leading-relaxed">
                Morning milk deliveries happen daily between {settings.defaultDeliverySlot || "Not configured"}.
              </p>
              <span className="text-[11px] font-semibold text-emerald-700 block">
                Standard Slot: {settings.defaultDeliverySlot || "Not configured"}
              </span>
            </div>

            <div className="p-4 rounded-xl bg-dairy-surface-low border border-dairy-subtle space-y-2 h-full">
              <h3 className="font-serif text-sm font-bold text-primary block">Cutoff Buffer</h3>
              <p className="text-muted-foreground leading-relaxed">
                Orders placed in the last {settings.dawnCutoffBufferMinutes} minutes before closing are queued for morning dispatch.
              </p>
              <span className="text-[11px] font-semibold text-primary block">
                Buffer Time: {settings.dawnCutoffBufferMinutes} minutes
              </span>
            </div>

            {/* Strict Non-GST Agricultural Notice */}
            <div className="p-4 rounded-xl bg-emerald-50/70 border border-emerald-200 space-y-2 md:col-span-2">
              <h3 className="font-serif text-sm font-bold text-emerald-950 flex items-center gap-2">
                <ShieldCheck className="w-4 h-4 text-emerald-700" />
                Non-GST Farm Billing
              </h3>
              <p className="text-emerald-900 text-xs leading-relaxed">
                YOG MILK is not GST registered and sells GST-exempt dairy produce. Bills are titled <strong>&ldquo;Commercial Invoice / Delivery Memo&rdquo;</strong> with FSSAI #{settings.fssaiLicenseNumber || "Not configured"}.
              </p>
            </div>
          </div>
          )}
        </section>
      )}

      {/* ========================================================================= */}
      {/* MODAL: INVITE STAFF MEMBER                                                */}
      {/* ========================================================================= */}
      {isInviteModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/50 backdrop-blur-xs animate-in fade-in">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-2xl border border-dairy-subtle space-y-5">
            <div className="flex items-center justify-between border-b border-dairy-subtle pb-3">
              <h3 className="font-serif text-base font-bold text-primary flex items-center gap-2">
                <UserCheck className="w-4 h-4 text-primary" />
                Invite Staff Member
              </h3>
              <button
                type="button"
                onClick={() => setIsInviteModalOpen(false)}
                className="p-1 rounded-lg text-slate-400 hover:text-slate-700"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            <div className="space-y-4 text-xs text-slate-600">
              <p className="leading-relaxed">
                Creating new Auth accounts requires server-side provisioning (Supabase Auth Dashboard or a privileged <code>service_role</code> Edge Function) and cannot be performed directly from browser JavaScript.
              </p>
              <p className="leading-relaxed">
                Once a staff user exists in <code>auth.users</code> and <code>public.user_roles</code>, a <strong>SUPER_ADMIN</strong> can manage their role and active status directly in the Staff RBAC table above.
              </p>
              <div className="flex items-center justify-end pt-3 border-t border-slate-100">
                <button
                  type="button"
                  onClick={() => setIsInviteModalOpen(false)}
                  className="px-4 py-2 rounded-xl bg-[#051256] text-white font-semibold hover:bg-[#051256]/90"
                >
                  Close
                </button>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
