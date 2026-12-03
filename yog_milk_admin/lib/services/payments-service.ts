import { SupabaseClient } from "@supabase/supabase-js";
import { RecordCashPaymentParams } from "@/lib/contracts/payment";
import { AdminRole } from "@/lib/contracts/settings";
import {
  PaymentDetailResult,
  PaymentListQuery,
  PaymentListResult,
  SupabasePaymentsRepository,
} from "@/lib/repositories/payments-repository";

export class PaymentsService {
  private readonly repo: SupabasePaymentsRepository;

  constructor(supabase: SupabaseClient) {
    this.repo = new SupabasePaymentsRepository(supabase);
  }

  canRecordPayments(role: AdminRole | null | undefined): boolean {
    return role === "SUPER_ADMIN" || role === "ACCOUNTS_EXECUTIVE";
  }

  async listPayments(query: PaymentListQuery): Promise<PaymentListResult> {
    return this.repo.listPayments(query);
  }

  async getPaymentDetail(paymentUuid: string): Promise<PaymentDetailResult> {
    return this.repo.getPaymentDetail(paymentUuid);
  }

  async recordManualPayment(params: RecordCashPaymentParams) {
    if (!params.orderId) {
      throw new Error("Order ID is required to record payment.");
    }
    if (!Number.isFinite(params.amountCollected) || params.amountCollected <= 0) {
      throw new Error("Payment amount must be greater than ₹0.00.");
    }
    if (!params.receiptNumber || !params.receiptNumber.trim()) {
      throw new Error("A physical receipt / vault slip number is mandatory.");
    }
    return this.repo.recordManualPayment({
      ...params,
      receiptNumber: params.receiptNumber.trim(),
      notes: params.notes?.trim() || undefined,
    });
  }

  subscribeToPaymentUpdates(onChange: () => void): () => void {
    return this.repo.subscribeToPaymentUpdates(onChange);
  }
}
