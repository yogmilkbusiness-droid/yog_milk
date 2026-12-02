"use client";

import { useState, useEffect, Suspense } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import { z } from "zod";
import {
  Lock,
  Warehouse,
  ArrowRight,
  Truck,
  RotateCw,
  Eye,
  EyeOff,
  AlertCircle,
  CheckCircle2,
  Mail,
} from "lucide-react";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import { verifyActiveAdminSession } from "@/lib/auth/admin-rbac";

const loginSchema = z.object({
  email: z.string().trim().email("Enter a valid administrator email address."),
  password: z.string().min(1, "Password is required."),
});

const forgotSchema = z.object({
  email: z.string().trim().email("Enter a valid administrator email address."),
});

function LoginContent() {
  const router = useRouter();
  const searchParams = useSearchParams();

  const [email, setEmail] = useState<string>("");
  const [password, setPassword] = useState<string>("");
  const [showPassword, setShowPassword] = useState<boolean>(false);
  const [isLoading, setIsLoading] = useState<boolean>(false);
  const [isRedirecting, setIsRedirecting] = useState<boolean>(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);

  // Forgot password inline panel
  const [isForgotMode, setIsForgotMode] = useState<boolean>(false);
  const [forgotEmail, setForgotEmail] = useState<string>("");
  const [isSendingReset, setIsSendingReset] = useState<boolean>(false);
  const [forgotFeedback, setForgotFeedback] = useState<string | null>(null);

  useEffect(() => {
    const errParam = searchParams.get("error");
    const resetParam = searchParams.get("reset");

    if (errParam === "inactive") {
      setErrorMessage(
        "Your administrator account has been deactivated. Contact a SUPER_ADMIN."
      );
    } else if (errParam === "unauthorized") {
      setErrorMessage(
        "Access denied: Only authorized YOG MILK administrators may sign in."
      );
    } else if (errParam === "config") {
      setErrorMessage(
        "Supabase environment variables are not configured for this console."
      );
    } else if (resetParam === "success") {
      setForgotFeedback(
        "Your password has been updated. Sign in with your new password."
      );
    }
  }, [searchParams]);

  const handleSignIn = async (e: React.FormEvent) => {
    e.preventDefault();
    if (isLoading || isRedirecting) return;

    setErrorMessage(null);
    setForgotFeedback(null);

    const parsed = loginSchema.safeParse({ email, password });
    if (!parsed.success) {
      setErrorMessage(
        parsed.error.issues[0]?.message ?? "Invalid login credentials."
      );
      return;
    }

    setIsLoading(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const { error: signInError } = await supabase.auth.signInWithPassword({
        email: parsed.data.email,
        password: parsed.data.password,
      });

      if (signInError) {
        setErrorMessage("Invalid email or password.");
        setIsLoading(false);
        return;
      }

      const verification = await verifyActiveAdminSession(supabase);
      if (!verification.ok) {
        await supabase.auth.signOut();
        if (verification.reason === "INACTIVE_ADMIN") {
          setErrorMessage(
            "Your administrator account is inactive. Contact a SUPER_ADMIN."
          );
        } else {
          setErrorMessage(
            "Access denied: This account does not have an active administrator role."
          );
        }
        setIsLoading(false);
        return;
      }

      const redirectTarget = searchParams.get("redirect");
      const safeTarget =
        redirectTarget &&
        redirectTarget.startsWith("/") &&
        !redirectTarget.startsWith("//") &&
        redirectTarget !== "/login"
          ? redirectTarget
          : "/";

      // Keep submit disabled while Next.js navigates to the protected dashboard
      setIsRedirecting(true);
      router.replace(safeTarget);
      router.refresh();
    } catch {
      setErrorMessage(
        "Unable to reach authentication service. Please check your connection and retry."
      );
      setIsLoading(false);
    }
  };

  const handleForgotPassword = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMessage(null);
    setForgotFeedback(null);

    const parsed = forgotSchema.safeParse({ email: forgotEmail });
    if (!parsed.success) {
      setErrorMessage(
        parsed.error.issues[0]?.message ?? "Enter a valid email address."
      );
      return;
    }

    setIsSendingReset(true);
    try {
      const supabase = createSupabaseBrowserClient();
      const siteUrl =
        process.env.NEXT_PUBLIC_SITE_URL?.replace(/\/+$/, "") ||
        window.location.origin;

      const { error } = await supabase.auth.resetPasswordForEmail(
        parsed.data.email,
        {
          redirectTo: `${siteUrl}/reset-password`,
        }
      );

      if (error) {
        setErrorMessage(
          "Unable to send recovery email right now. Please try again shortly."
        );
        return;
      }

      // Generic confirmation to prevent email enumeration
      setForgotFeedback(
        "If an authorized administrator account matches that email, a password recovery link has been sent."
      );
    } catch {
      setErrorMessage(
        "Network error while requesting password recovery. Please retry."
      );
    } finally {
      setIsSendingReset(false);
    }
  };

  return (
    <div className="min-h-screen bg-dairy-surface flex flex-col justify-between selection:bg-secondary-container selection:text-white">
      {/* Top Telemetry & Security Header */}
      <header className="w-full px-4 lg:px-12 py-3.5 flex items-center justify-between border-b border-dairy-subtle bg-white/90 backdrop-blur-md sticky top-0 z-20">
        <div className="flex items-center gap-3">
          <div className="w-9 h-9 rounded-xl bg-primary text-white flex items-center justify-center shadow-xs">
            <Truck className="h-5 w-5 text-secondary-container" />
          </div>
          <div>
            <div className="flex items-center gap-2">
              <span className="font-serif text-lg font-bold text-primary tracking-tight">
                YOG MILK
              </span>
              <span className="text-[10px] tracking-wider uppercase px-2 py-0.5 rounded-full bg-secondary/10 text-secondary font-bold">
                Admin Console
              </span>
            </div>
            <p className="text-[11px] text-muted-foreground font-medium">
              Dairy Operations &amp; Logistics Management Portal
            </p>
          </div>
        </div>

        <div className="flex items-center gap-3">
          <div className="flex items-center gap-1.5 text-muted-foreground text-xs font-semibold px-2.5 py-1 rounded-lg bg-dairy-surface-low border border-dairy-subtle">
            <Lock className="h-3.5 w-3.5 text-primary" />
            <span>Supabase Auth Protected</span>
          </div>
        </div>
      </header>

      {/* Main Container */}
      <main className="flex-1 max-w-6xl w-full mx-auto px-4 py-8 md:py-12 flex flex-col justify-center">
        <div className="text-center max-w-2xl mx-auto mb-8">
          <div className="inline-flex items-center gap-2 px-3.5 py-1 rounded-full bg-white border border-dairy-subtle shadow-xs mb-3">
            <Warehouse className="h-3.5 w-3.5 text-secondary" />
            <span className="text-xs font-bold text-primary tracking-wider uppercase">
              Admin Sign In
            </span>
          </div>
          <h1 className="font-serif text-3xl md:text-4xl text-primary font-bold tracking-tight mb-2">
            Staff &amp; Team Login
          </h1>
          <p className="text-xs md:text-sm text-muted-foreground">
            Sign in with your authorized YOG MILK administrator credentials.
          </p>
        </div>

        <div className="max-w-md mx-auto w-full">
          <div className="bg-white rounded-2xl p-6 sm:p-8 border border-dairy-subtle shadow-xl relative overflow-hidden">
            <div className="absolute top-0 left-0 right-0 h-1 bg-gradient-to-r from-primary via-secondary to-primary" />

            <div className="text-center mb-6">
              <div className="w-12 h-12 rounded-2xl bg-secondary/10 border border-secondary/20 text-secondary flex items-center justify-center mx-auto mb-3 shadow-xs">
                {isForgotMode ? (
                  <Mail className="h-6 w-6" />
                ) : (
                  <Warehouse className="h-6 w-6" />
                )}
              </div>
              <h2 className="font-serif text-2xl font-bold text-primary">
                {isForgotMode
                  ? "Password Recovery"
                  : "Operations Console Login"}
              </h2>
              <p className="text-xs text-muted-foreground mt-1">
                {isForgotMode
                  ? "Request a password reset link for your admin email"
                  : "Restricted to provisioned facility administrators"}
              </p>
            </div>

            {errorMessage && (
              <div className="mb-4 p-3 rounded-xl bg-rose-50 border border-rose-200 text-rose-800 text-xs flex items-start gap-2">
                <AlertCircle className="h-4 w-4 text-rose-600 shrink-0 mt-0.5" />
                <span>{errorMessage}</span>
              </div>
            )}

            {forgotFeedback && (
              <div className="mb-4 p-3 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 text-xs flex items-start gap-2">
                <CheckCircle2 className="h-4 w-4 text-emerald-600 shrink-0 mt-0.5" />
                <span>{forgotFeedback}</span>
              </div>
            )}

            {!isForgotMode ? (
              <form onSubmit={handleSignIn} className="space-y-4">
                <div>
                  <label className="block text-xs font-semibold text-dairy-dark mb-1">
                    Administrator Email
                  </label>
                  <input
                    type="email"
                    autoComplete="email"
                    value={email}
                    onChange={(e) => setEmail(e.target.value)}
                    className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary focus:ring-1 focus:ring-primary transition outline-none text-dairy-dark"
                    placeholder="admin@yogmilk.in"
                    required
                  />
                </div>

                <div>
                  <div className="flex items-center justify-between mb-1">
                    <label className="block text-xs font-semibold text-dairy-dark">
                      Password
                    </label>
                    <button
                      type="button"
                      onClick={() => {
                        setIsForgotMode(true);
                        setForgotEmail(email);
                        setErrorMessage(null);
                        setForgotFeedback(null);
                      }}
                      className="text-[11px] font-semibold text-primary hover:underline"
                    >
                      Forgot password?
                    </button>
                  </div>
                  <div className="relative">
                    <input
                      type={showPassword ? "text" : "password"}
                      autoComplete="current-password"
                      value={password}
                      onChange={(e) => setPassword(e.target.value)}
                      className="w-full text-xs rounded-xl pl-3 pr-10 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary focus:ring-1 focus:ring-primary transition outline-none text-dairy-dark"
                      placeholder="Enter your password"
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

                <button
                  type="submit"
                  disabled={isLoading || isRedirecting}
                  className="w-full mt-2 h-11 bg-primary hover:bg-primary-container disabled:opacity-60 disabled:cursor-not-allowed text-white rounded-xl text-xs font-bold tracking-wide transition-all shadow-md flex items-center justify-center gap-2 active:scale-[0.99]"
                >
                  {isRedirecting ? (
                    <>
                      <RotateCw className="h-4 w-4 animate-spin" />
                      <span>Redirecting to Operations Console...</span>
                    </>
                  ) : isLoading ? (
                    <>
                      <RotateCw className="h-4 w-4 animate-spin" />
                      <span>Verifying Administrator Access...</span>
                    </>
                  ) : (
                    <>
                      <span>Enter Operations Console</span>
                      <ArrowRight className="h-4 w-4" />
                    </>
                  )}
                </button>
              </form>
            ) : (
              <form onSubmit={handleForgotPassword} className="space-y-4">
                <div>
                  <label className="block text-xs font-semibold text-dairy-dark mb-1">
                    Registered Administrator Email
                  </label>
                  <input
                    type="email"
                    autoComplete="email"
                    value={forgotEmail}
                    onChange={(e) => setForgotEmail(e.target.value)}
                    className="w-full text-xs rounded-xl px-3 py-2.5 bg-dairy-surface-low border border-dairy-subtle focus:bg-white focus:border-primary focus:ring-1 focus:ring-primary transition outline-none text-dairy-dark"
                    placeholder="admin@yogmilk.in"
                    required
                  />
                </div>

                <button
                  type="submit"
                  disabled={isSendingReset}
                  className="w-full h-11 bg-primary hover:bg-primary-container disabled:opacity-60 text-white rounded-xl text-xs font-bold tracking-wide transition-all shadow-md flex items-center justify-center gap-2"
                >
                  {isSendingReset ? (
                    <>
                      <RotateCw className="h-4 w-4 animate-spin" />
                      <span>Sending Recovery Link...</span>
                    </>
                  ) : (
                    <span>Send Password Reset Email</span>
                  )}
                </button>

                <button
                  type="button"
                  onClick={() => {
                    setIsForgotMode(false);
                    setErrorMessage(null);
                  }}
                  className="w-full text-xs font-semibold text-muted-foreground hover:text-dairy-dark py-1"
                >
                  Back to Sign In
                </button>
              </form>
            )}

            <div className="pt-4 mt-5 border-t border-dairy-subtle text-center text-[11px] text-muted-foreground">
              Authorized YOG MILK personnel only. Public registration is disabled.
            </div>
          </div>
        </div>
      </main>

      <footer className="py-4 text-center text-[11px] text-muted-foreground border-t border-dairy-subtle bg-white/60">
        YOG MILK Dairy Operations &amp; Supply Chain Command Center
      </footer>
    </div>
  );
}

export default function AdminLoginPage() {
  return (
    <Suspense
      fallback={
        <div className="min-h-screen bg-dairy-surface flex items-center justify-center text-xs text-muted-foreground">
          Loading login console...
        </div>
      }
    >
      <LoginContent />
    </Suspense>
  );
}
