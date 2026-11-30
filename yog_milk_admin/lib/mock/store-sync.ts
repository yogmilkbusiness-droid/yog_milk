/**
 * Shared client-side reactivity, persistence, and CSV/file export utilities
 * for Phase 4 mock repositories. Zero backend dependency.
 */

export const MOCK_STORE_EVENT = "yog-mock-store-updated";

export function dispatchMockStoreUpdate(domain: string = "all"): void {
  if (typeof window === "undefined") return;
  try {
    window.dispatchEvent(
      new CustomEvent(MOCK_STORE_EVENT, {
        detail: { domain, timestamp: Date.now() },
      })
    );
  } catch {
    // Ignore in non-DOM test environments
  }
}

export function subscribeMockStoreUpdate(callback: () => void): () => void {
  if (typeof window === "undefined") {
    return () => {};
  }
  const onUpdate = () => callback();
  window.addEventListener(MOCK_STORE_EVENT, onUpdate);
  window.addEventListener("storage", onUpdate);
  return () => {
    window.removeEventListener(MOCK_STORE_EVENT, onUpdate);
    window.removeEventListener("storage", onUpdate);
  };
}

export function readStorageJson<T>(key: string): T | null {
  if (typeof window === "undefined") return null;
  try {
    const raw = window.localStorage.getItem(key);
    if (!raw) return null;
    return JSON.parse(raw) as T;
  } catch {
    return null;
  }
}

export function writeStorageJson<T>(key: string, value: T): void {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.setItem(key, JSON.stringify(value));
  } catch {
    // Ignore quota or SSR issues
  }
}

export function csvEscapeCell(
  val: string | number | boolean | null | undefined
): string {
  const str = val === null || val === undefined ? "" : String(val);
  if (str.includes(",") || str.includes('"') || str.includes("\n")) {
    return `"${str.replace(/"/g, '""')}"`;
  }
  return str;
}

export function downloadTextFile(
  filename: string,
  content: string,
  mimeType: string = "text/plain;charset=utf-8"
): void {
  if (typeof window === "undefined" || typeof document === "undefined") return;
  const blob = new Blob([content], { type: mimeType });
  const url = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = url;
  anchor.download = filename;
  document.body.appendChild(anchor);
  anchor.click();
  document.body.removeChild(anchor);
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

export function downloadCsvFile(
  filename: string,
  headers: string[],
  rows: (string | number | boolean | null | undefined)[][]
): void {
  const headerLine = headers.map(csvEscapeCell).join(",");
  const rowLines = rows.map((row) => row.map(csvEscapeCell).join(","));
  const csvContent = [headerLine, ...rowLines].join("\n");
  downloadTextFile(filename, csvContent, "text/csv;charset=utf-8");
}

