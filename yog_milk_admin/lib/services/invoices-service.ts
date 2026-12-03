import { SupabaseClient } from "@supabase/supabase-js";
import { AdminRole } from "@/lib/contracts/settings";
import {
  EligibleOrderForInvoice,
  InvoiceDetailResult,
  InvoiceListQuery,
  InvoiceListResult,
  LiveCommercialInvoice,
  SupabaseInvoicesRepository,
} from "@/lib/repositories/invoices-repository";

export class InvoicesService {
  private readonly repo: SupabaseInvoicesRepository;

  constructor(supabase: SupabaseClient) {
    this.repo = new SupabaseInvoicesRepository(supabase);
  }

  canManageInvoices(role: AdminRole | null | undefined): boolean {
    return role === "SUPER_ADMIN" || role === "ACCOUNTS_EXECUTIVE";
  }

  async listInvoices(query: InvoiceListQuery): Promise<InvoiceListResult> {
    return this.repo.listInvoices(query);
  }

  async getInvoiceDetail(invoiceId: string): Promise<InvoiceDetailResult> {
    if (!invoiceId) {
      throw new Error("Invoice ID is required.");
    }
    return this.repo.getInvoiceDetail(invoiceId);
  }

  async listEligibleOrdersWithoutInvoice(): Promise<EligibleOrderForInvoice[]> {
    return this.repo.listEligibleOrdersWithoutInvoice();
  }

  async generateInvoiceForOrder(orderId: string) {
    if (!orderId) {
      throw new Error("An eligible order ID is required.");
    }
    return this.repo.generateInvoiceForOrder(orderId);
  }

  async generateAndArchivePdf(invoice: LiveCommercialInvoice): Promise<string> {
    return this.repo.archivePdfToPrivateStorage(invoice);
  }

  async getSignedPdfUrl(pdfStoragePath: string): Promise<string> {
    if (!pdfStoragePath) {
      throw new Error("No PDF has been archived for this invoice yet.");
    }
    return this.repo.getSignedPdfUrl(pdfStoragePath);
  }

  subscribeToInvoiceUpdates(onChange: () => void): () => void {
    return this.repo.subscribeToInvoiceUpdates(onChange);
  }
}
