"use client";

import { useState, useEffect, Suspense } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { z } from "zod";
import {
  Lock,
  KeyRound,
  Eye,
  EyeOff,
  AlertCircle,
  CheckCircle2,
  RotateCw,
  Truck,
} from "lucide-react";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";

const resetPasswordSchema = z
  .object({
    password: z
      .string()
      .min(8, "New password must be at least 8 characters long."),
    confirmPassword: z.string(),
  })
  .refine((d) => d.password === d.confirmPassword, {
    message: "Passwords do not match.",
    path: ["confirmPassword"],
  });

function ResetPasswordContent() {
  const router = useRouter();
  const searchParams = useSearchParams();

  const [isCheckingSession, setIsCheckingSession] = useState(true);
  const [hasRecoverySession, setHasRecoverySession] = useState(false);
  const [password, setPassword] = useState("");
  const [confirmPassword, setConfirmPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);
  const [successMessage, setSuccessMessage] = useState<string | null>(null);

  useEffect(() => {
    let mounted = true;

    async function initRecovery() {
      try {
        const supabase = createSupabaseBrowserClient();
        const code = searchParams.get("code");

        if (code) {
          const { error } = await supabase.auth.exchangeCodeForSession(code);
          if (error && mounted) {
            setErrorMessage(
              "This password recovery link is invalid or has expired. Please request a new one."
            );
            setIsCheckingSession(false);
            return;
          }
        }

        const { data, error: userError } = await supabase.auth.getUser();
        if (mounted) {
          if (userError || !data.user) {
            setErrorMessage(
              "Recovery session not found or expired. Request a new password reset email from /login."
            );
            setHasRecoverySession(false);
          } else {
            setHasRecoverySession(true);
          }
          setIsCheckingSession(false);
        }
      } catch {
        if (mounted) {
          setErrorMessage("Unable to verify recovery link.");
          setIsCheckingSession(false);
        }
      }
    }

    void initRecovery();
    return () => {
      mounted = false;
    };
  }, [searchParams]);

  const handleResetSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMessage(null);
    setSuccessMessage(null);

    const parsed = resetPasswordSchema.safeParse({ password, confirmPassword });
    if (!parsed.success) {
      setErrorMessage(
        parsed.error.issues[0]?.message ?? "Invalid password input."
      );
      return;
    }

    setIsSubmitting(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error } = await supabase.auth.updateUser({
        password: parsed.data.password,
      });

      if (error) {
        setErrorMessage(
          error.message || "Unable to update password. Please request a new link."
        );
        return;
      }

      await supabase.auth.signOut();
      setSuccessMessage("Password updated successfully. Redirecting to login...");
      setTimeout(() => {
        router.replace("/login?reset=success");
      }, 1000);
    } catch {
      setErrorMessage("Network error while updating password.");
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <div className="min-h-screen bg-dairy-surface flex flex-col justify-between">
      <header className="w-full px-4 lg:px-12 py-3.5 flex items-center justify-between border-b border-dairy-subtle bg-white/90 backdrop-blur-md">
        <div className="flex items-center gap-3">
          <div className="w-9 h-9 rounded-xl bg-primary text-white flex items-center justify-center shadow-xs">
            <Truck className="h-5 w-5 text-secondary-container" />
          </div>
          <div>
            <span className="font-serif text-lg font-bold text-primary tracking-tight">
              YOG MILK
            </span>
            <p className="text-[11px] text-muted-foreground font-medium">
              Administrator Password Recovery
            </p>
          </div>
        </div>
        <div className="flex items-center gap-1.5 text-muted-foreground text-xs font-semibold px-2.5 py-1 rounded-lg bg-dairy-surface-low border border-dairy-subtle">
          <Lock className="h-3.5 w-3.5 text-primary" />
          <span>Recovery Session</span>
        </div>
      </header>

      <main className="flex-1 max-w-md w-full mx-auto px-4 py-12 flex flex-col justify-center">
        <div className="bg-white rounded-2xl p-6 sm:p-8 border border-dairy-subtle shadow-xl relative overflow-hidden">
          <div className="absolute top-0 left-0 right-0 h-1 bg-gradient-to-r from-primary via-secondary to-primary" />

          <div className="text-center mb-6">
            <div className="w-12 h-12 rounded-2xl bg-primary/10 border border-primary/20 text-primary flex items-center justify-center mx-auto mb-3">
              <KeyRound className="h-6 w-6" />
            </div>
            <h1 className="font-serif text-2xl font-bold text-primary">
              Set New Password
            </h1>
            <p className="text-xs text-muted-foreground mt-1">
              Choose a strong password for your YOG MILK Admin account.
            </p>
          </div>

          {isCheckingSession && (
            <div className="py-6 flex items-center justify-center gap-2 text-xs text-muted-foreground">
              <RotateCw className="h-4 w-4 animate-spin" />
              <span>Validating recovery link...</span>
            </div>
          )}

          {!isCheckingSession && errorMessage && (
            <div className="mb-4 p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex items-start gap-2">
              <AlertCircle className="h-4 w-4 text-rose-600 shrink-0 mt-0.5" />
              <span>{errorMessage}</span>
            </div>
          )}

          {successMessage && (
            <div className="mb-4 p-3 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 text-xs flex items-start gap-2">
              <CheckCircle2 className="h-4 w-4 text-emerald-600 shrink-0 mt-0.5" />
              <span>{successMessage}</span>
            </div>
          )}

          {!isCheckingSession && hasRecoverySession && !successMessage && (
            <form onSubmit={handleResetSubmit} className="space-y-4">
              <div>
                <label className="block text-xs font-semibold text-dairy-dark mb-1">
                  New Password
                </label>
                <div className="relative">
                  <input
                    type={showPassword ? "text" : "password"}
                    autoComplete="new-password"
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    className="w-full text-xs rounded-xl pl-3 pr-10 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary focus:ring-1 focus:ring-primary outline-none text-dairy-dark"
                    placeholder="Minimum 8 characters"
                    required
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword((prev) => !prev)}
                    aria-label={showPassword ? "Hide password" : "Show password"}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-dairy-dark"
                  >
                    {showPassword ? (
                      <EyeOff className="h-4 w-4" />
                    ) : (
                      <Eye className="h-4 w-4" />
                    )}
                  </button>
                </div>
              </div>

              <div>
                <label className="block text-xs font-semibold text-dairy-dark mb-1">
                  Confirm New Password
                </label>
                <input
                  type={showPassword ? "text" : "password"}
                  autoComplete="new-password"
                  value={confirmPassword}
                  onChange={(e) => setConfirmPassword(e.target.value)}
                  className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary focus:ring-1 focus:ring-primary outline-none text-dairy-dark"
                  placeholder="Re-enter new password"
                  required
                />
              </div>

              <button
                type="submit"
                disabled={isSubmitting}
                className="w-full h-11 bg-primary hover:bg-primary-container disabled:opacity-60 text-white rounded-xl text-xs font-bold tracking-wide transition-all shadow-md flex items-center justify-center gap-2"
              >
                {isSubmitting ? (
                  <>
                    <RotateCw className="h-4 w-4 animate-spin" />
                    <span>Updating Password...</span>
                  </>
                ) : (
                  <span>Update Password</span>
                )}
              </button>
            </form>
          )}

          <div className="pt-4 mt-5 border-t border-dairy-subtle text-center">
            <Link
              href="/login"
              className="text-xs font-semibold text-primary hover:underline"
            >
              Return to Admin Sign In
            </Link>
          </div>
        </div>
      </main>
    </div>
  );
}

export default function ResetPasswordPage() {
  return (
    <Suspense
      fallback={
        <div className="min-h-screen bg-dairy-surface flex items-center justify-center text-xs text-muted-foreground">
          Loading password recovery...
        </div>
      }
    >
      <ResetPasswordContent />
    </Suspense>
  );
}
