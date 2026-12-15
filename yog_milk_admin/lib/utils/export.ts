/**
 * Production browser export utilities (CSV and plain-text downloads).
 */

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
