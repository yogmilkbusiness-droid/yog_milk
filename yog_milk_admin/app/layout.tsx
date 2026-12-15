import type { Metadata } from "next";
import { Philosopher, Afacad } from "next/font/google";
import "./globals.css";

const philosopher = Philosopher({
  subsets: ["latin"],
  weight: ["400", "700"],
  variable: "--font-philosopher",
  display: "swap",
});

const afacad = Afacad({
  subsets: ["latin"],
  variable: "--font-afacad",
  display: "swap",
  adjustFontFallback: false,
});

export const metadata: Metadata = {
  title: "YOG MILK — Central Operations Admin Command Center",
  description:
    "B2B Dairy Wholesale, Retailer Management & Logistics Dispatch Desk (Western India)",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en" className={`${philosopher.variable} ${afacad.variable}`}>
      <body className="font-sans bg-dairy-surface text-dairy-dark antialiased">
        {children}
      </body>
    </html>
  );
}

