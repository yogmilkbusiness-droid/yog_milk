"use client";

import Link from "next/link";
import {
  IndianRupee,
  Clock,
  Truck,
  FileDown,
  Sparkles,
} from "lucide-react";

interface ActionItem {
  title: string;
  description: string;
  icon: React.ComponentType<{ className?: string }>;
  href: string;
  colorClass: string;
}

const actions: ActionItem[] = [
  {
    title: "Record COD Payment",
    description: "Record cash collected by drivers",
    icon: IndianRupee,
    href: "/payments",
    colorClass: "bg-amber-50/70 text-amber-900 border-amber-200 hover:border-amber-400",
  },
  {
    title: "Ordering Hours",
    description: "Manage open windows & closed dates",
    icon: Clock,
    href: "/schedule",
    colorClass: "bg-emerald-50/70 text-emerald-900 border-emerald-200 hover:border-emerald-400",
  },
  {
    title: "Assign Van Driver",
    description: "Assign drivers to ready orders",
    icon: Truck,
    href: "/deliveries",
    colorClass: "bg-blue-50/70 text-blue-900 border-blue-200 hover:border-blue-400",
  },
  {
    title: "Non-GST Invoices",
    description: "View and download commercial bills",
    icon: FileDown,
    href: "/invoices",
    colorClass: "bg-purple-50/70 text-purple-900 border-purple-200 hover:border-purple-400",
  },
];

export function QuickActionsWidget() {
  return (
    <div className="bg-white p-5 rounded-2xl border border-dairy-subtle shadow-xs">
      <div className="flex items-center gap-2 pb-3 border-b border-dairy-subtle mb-4">
        <Sparkles className="h-4 w-4 text-secondary" />
        <h2 className="font-serif text-base font-bold text-primary">
          Quick Actions
        </h2>
      </div>

      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3.5 items-stretch">
        {actions.map((act) => (
          <Link
            key={act.title}
            href={act.href}
            className={`p-4 rounded-xl border transition-all text-left h-full flex flex-col justify-between group shadow-2xs hover:shadow-sm ${act.colorClass}`}
          >
            <div className="flex items-start gap-3">
              <div className="p-2 rounded-lg bg-white shadow-2xs shrink-0">
                <act.icon className="h-4 w-4" />
              </div>
              <div className="min-w-0">
                <h3 className="font-serif text-sm font-bold leading-snug group-hover:text-primary transition-colors">
                  {act.title}
                </h3>
                <p className="text-xs opacity-80 mt-0.5 leading-snug">
                  {act.description}
                </p>
              </div>
            </div>
          </Link>
        ))}
      </div>
    </div>
  );
}

