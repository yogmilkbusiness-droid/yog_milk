import * as React from "react";
import { ArrowUpRight, ArrowDownRight, Minus } from "lucide-react";
import { Card, CardContent, CardHeader } from "./card";
import { cn } from "@/lib/utils";

export interface MetricCardProps {
  title: string;
  value: string | number;
  subtitle?: string;
  icon?: React.ReactNode;
  trend?: {
    value: number; // e.g. 12.5 (represents +12.5%)
    label?: string; // e.g. "vs yesterday"
  };
  variant?: "default" | "secondary" | "warning" | "success";
  className?: string;
}

export function MetricCard({
  title,
  value,
  subtitle,
  icon,
  trend,
  variant = "default",
  className,
}: MetricCardProps) {
  const isPositive = trend && trend.value > 0;
  const isNegative = trend && trend.value < 0;

  const iconBg = {
    default: "bg-dairy-surface-low text-primary",
    secondary: "bg-secondary/10 text-secondary",
    warning: "bg-amber-50 text-amber-700",
    success: "bg-emerald-50 text-emerald-700",
  }[variant];

  return (
    <Card className={cn("h-full flex flex-col justify-between rounded-2xl hover:shadow-md transition-shadow", className)}>
      <CardHeader className="flex flex-row items-center justify-between gap-2 pb-2 p-5">
        <h3 className="font-serif text-sm font-bold text-primary leading-snug">
          {title}
        </h3>
        {icon && (
          <div className={cn("p-2 rounded-xl flex-shrink-0", iconBg)}>
            {icon}
          </div>
        )}
      </CardHeader>
      <CardContent className="p-5 pt-0">
        <div className="font-sans tabular-nums text-2xl font-bold tracking-tight text-primary">
          {value}
        </div>
        <div className="flex items-center gap-2 mt-1.5 flex-wrap">
          {trend && (
            <div
              className={cn(
                "inline-flex items-center text-xs font-semibold",
                isPositive && "text-emerald-700",
                isNegative && "text-destructive",
                !isPositive && !isNegative && "text-muted-foreground"
              )}
            >
              {isPositive && <ArrowUpRight className="h-3.5 w-3.5 mr-0.5" />}
              {isNegative && <ArrowDownRight className="h-3.5 w-3.5 mr-0.5" />}
              {!isPositive && !isNegative && <Minus className="h-3.5 w-3.5 mr-0.5" />}
              <span>{Math.abs(trend.value)}%</span>
              {trend.label && (
                <span className="text-muted-foreground font-normal ml-1">
                  {trend.label}
                </span>
              )}
            </div>
          )}
          {subtitle && (
            <p className="text-xs text-muted-foreground">{subtitle}</p>
          )}
        </div>
      </CardContent>
    </Card>
  );
}

