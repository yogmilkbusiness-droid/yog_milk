"use client";

import * as React from "react";
import { PageHeading } from "@/components/layout/PageHeading";
import { MetricCard } from "@/components/ui/metric-card";
import { FilterBar } from "@/components/ui/filter-bar";
import { SearchInput } from "@/components/ui/search-input";
import { DataTable, Column } from "@/components/features/tables/data-table";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { Textarea } from "@/components/ui/textarea";
import { Switch } from "@/components/ui/switch";
import { Checkbox } from "@/components/ui/checkbox";
import { SimpleChart, DataPoint } from "@/components/ui/simple-chart";
import { Timeline, TimelineStep } from "@/components/ui/timeline";
import { NotificationItem } from "@/components/ui/notification-item";
import { ErrorAlert } from "@/components/ui/error-alert";
import { Card, CardHeader, CardTitle, CardContent } from "@/components/ui/card";
import {
  Dialog,
  DialogTrigger,
  DialogContent,
  DialogHeader,
  DialogTitle,
  DialogDescription,
  DialogFooter,
} from "@/components/ui/dialog";
import {
  Drawer,
  DrawerTrigger,
  DrawerContent,
  DrawerClose,
} from "@/components/ui/drawer";
import {
  ShoppingBag,
  Truck,
  IndianRupee,
  Users,
  Store,
  Layers,
} from "lucide-react";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import {
  LiveDashboardMetrics,
  SupabaseDashboardRepository,
} from "@/lib/repositories/dashboard-repository";
import { SupabaseOrdersRepository } from "@/lib/repositories/orders-repository";
import { SupabaseDeliveriesRepository } from "@/lib/repositories/deliveries-repository";
import { SupabaseRetailersRepository } from "@/lib/repositories/retailers-repository";
import { NotificationsService } from "@/lib/services/notifications-service";
import { Order } from "@/lib/contracts/order";
import { LiveRetailerRecord } from "@/lib/contracts/retailer";
import { AdminNotification } from "@/lib/contracts/notification";
import { LiveDeliveryConsignment } from "@/lib/repositories/deliveries-repository";
import { formatCurrency } from "@/lib/utils";

export default function ComponentsShowcasePage() {
  const [activeTab, setActiveTab] = React.useState("all");
  const [searchValue, setSearchValue] = React.useState("");
  const [switchChecked, setSwitchChecked] = React.useState(true);
  const [checkboxChecked, setCheckboxChecked] = React.useState(false);

  const [isLoading, setIsLoading] = React.useState(true);
  const [loadError, setLoadError] = React.useState<string | null>(null);
  const [metrics, setMetrics] = React.useState<LiveDashboardMetrics | null>(null);
  const [orders, setOrders] = React.useState<Order[]>([]);
  const [chartData, setChartData] = React.useState<DataPoint[]>([]);
  const [timelineSteps, setTimelineSteps] = React.useState<TimelineStep[]>([]);
  const [retailers, setRetailers] = React.useState<LiveRetailerRecord[]>([]);
  const [notifications, setNotifications] = React.useState<AdminNotification[]>([]);
  const [activeDelivery, setActiveDelivery] =
    React.useState<LiveDeliveryConsignment | null>(null);

  React.useEffect(() => {
    let mounted = true;
    async function loadLiveShowcase() {
      setIsLoading(true);
      setLoadError(null);
      try {
        const supabase = createSupabaseBrowserClient();
        const dashRepo = new SupabaseDashboardRepository(supabase);
        const ordersRepo = new SupabaseOrdersRepository(supabase);
        const deliveriesRepo = new SupabaseDeliveriesRepository(supabase);
        const retailersRepo = new SupabaseRetailersRepository(supabase);
        const notifService = new NotificationsService(supabase);

        const [
          overviewRes,
          chartsRes,
          ordersRes,
          deliveriesRes,
          retailersRes,
          notifsRes,
        ] = await Promise.all([
          dashRepo.getOverview("ALL_ORDERS"),
          dashRepo.getChartsData("ALL_ORDERS"),
          ordersRepo.listOrders({ page: 1, pageSize: 10 }),
          deliveriesRepo.listDeliveries({ page: 1, pageSize: 5 }),
          retailersRepo.getAllRetailers(),
          notifService.listNotifications({ category: "ALL" }),
        ]);

        if (!mounted) return;

        setMetrics(overviewRes.metrics);
        setOrders(ordersRes.orders);
        setChartData(
          chartsRes.hourlyCurve.map((pt) => ({
            label: pt.time,
            value: pt.dawnDispatch,
            secondaryValue: pt.afternoonIntake,
          }))
        );
        setRetailers(retailersRes);
        setNotifications(notifsRes.slice(0, 3));
        setActiveDelivery(deliveriesRes.deliveries[0] ?? null);

        const firstOrder = ordersRes.orders[0];
        if (firstOrder) {
          const fullOrder = await ordersRepo.getOrderById(firstOrder.id);
          if (!mounted) return;
          const hist = fullOrder?.statusHistory ?? [];
          if (hist.length > 0) {
            setTimelineSteps(
              hist.map((item, idx) => ({
                title: `${item.statusType}: ${item.toStatus.replace(/_/g, " ")}`,
                description: item.notes || `Updated by ${item.adminName}`,
                timestamp: item.timestamp,
                status: idx === hist.length - 1 ? "current" : "completed",
              }))
            );
          } else {
            setTimelineSteps([
              {
                title: `Order ${firstOrder.orderCode} (${firstOrder.orderStatus.replace(/_/g, " ")})`,
                description: `${firstOrder.retailerBusinessName} · ${firstOrder.retailerArea}`,
                timestamp: firstOrder.orderTime || firstOrder.orderDate,
                status: "current",
              },
            ]);
          }
        }
      } catch (err) {
        if (!mounted) return;
        setLoadError(
          err instanceof Error ? err.message : "Unable to load live Supabase data."
        );
      } finally {
        if (mounted) setIsLoading(false);
      }
    }
    void loadLiveShowcase();
    return () => {
      mounted = false;
    };
  }, []);

  const filteredOrders = React.useMemo(() => {
    return orders.filter((order) => {
      if (activeTab === "processing") {
        if (
          order.orderStatus !== "CONFIRMED" &&
          order.orderStatus !== "PROCESSING" &&
          order.orderStatus !== "READY_FOR_DELIVERY"
        ) {
          return false;
        }
      } else if (activeTab === "out") {
        if (order.orderStatus !== "OUT_FOR_DELIVERY") return false;
      } else if (activeTab === "delivered") {
        if (order.orderStatus !== "DELIVERED") return false;
      }

      if (searchValue.trim()) {
        const q = searchValue.trim().toLowerCase();
        return (
          order.orderCode.toLowerCase().includes(q) ||
          order.retailerBusinessName.toLowerCase().includes(q) ||
          order.retailerArea.toLowerCase().includes(q)
        );
      }
      return true;
    });
  }, [orders, activeTab, searchValue]);

  const columns: Column<Order>[] = [
    {
      key: "orderCode",
      header: "Order Code",
      render: (item) => (
        <span className="font-serif font-bold text-primary">
          #{item.orderCode}
        </span>
      ),
    },
    {
      key: "retailerBusinessName",
      header: "Retailer / Booth",
      render: (item) => (
        <div className="flex items-center gap-2">
          <Store className="h-3.5 w-3.5 text-muted-foreground" />
          <span>{item.retailerBusinessName}</span>
        </div>
      ),
    },
    {
      key: "items",
      header: "Items & Crates",
      render: (item) =>
        item.items.length > 0
          ? item.items.map((i) => `${i.productName} (${i.quantity})`).join(", ")
          : `${item.crateCount ?? 0} crate(s)`,
    },
    {
      key: "totalPayable",
      header: "Total Payable",
      align: "right",
      render: (item) => (
        <span className="font-mono font-bold">
          {formatCurrency(item.totalPayable)}
        </span>
      ),
    },
    {
      key: "orderStatus",
      header: "Order Status",
      render: (item) => (
        <Badge
          variant={
            item.orderStatus === "DELIVERED"
              ? "delivered"
              : item.orderStatus === "OUT_FOR_DELIVERY"
                ? "outForDelivery"
                : item.orderStatus === "PLACED"
                  ? "placed"
                  : "processing"
          }
          showDot
        >
          {item.orderStatus}
        </Badge>
      ),
    },
    {
      key: "paymentStatus",
      header: "Payment Status",
      render: (item) => (
        <Badge
          variant={item.paymentStatus === "PAID" ? "paid" : "pending"}
          showDot
        >
          {item.paymentStatus}
        </Badge>
      ),
    },
  ];

  const featuredRetailer =
    retailers.find((r) => r.approvalStatus === "WAITING_APPROVAL") ??
    retailers[0] ??
    null;

  const blockedRetailer =
    retailers.find((r) => r.hasPendingPaymentBlock) ?? null;

  const uniqueAreas = React.useMemo(() => {
    const areas = new Set<string>();
    for (const r of retailers) {
      if (r.area) areas.add(r.area);
    }
    return Array.from(areas).sort();
  }, [retailers]);

  return (
    <div className="space-y-8">
      <PageHeading
        title="UI Component Showcase"
        description="Live Supabase preview of reusable Admin UI components matching Stitch design benchmarks."
        badge={
          <Badge variant="confirmed" showDot>
            Live Data Connected
          </Badge>
        }
        breadcrumbs={[
          { label: "Admin", href: "/" },
          { label: "Component Showcase" },
        ]}
      />

      {loadError && <ErrorAlert title="Live Data Error" message={loadError} />}

      {/* 1. Metric Cards */}
      <section className="space-y-4">
        <h2 className="font-serif text-lg font-bold text-primary flex items-center gap-2">
          <Layers className="h-4 w-4 text-secondary" />
          1. Metric Cards (Live Counts)
        </h2>
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          <MetricCard
            title="Non-Cancelled Orders"
            value={isLoading ? "—" : `${metrics?.ordersInRange ?? 0} Orders`}
            subtitle={`${metrics?.deliveredCount ?? 0} Delivered`}
            icon={<ShoppingBag className="h-4 w-4" />}
          />
          <MetricCard
            title="Commercial Revenue"
            value={isLoading ? "—" : formatCurrency(metrics?.totalOrderValue ?? 0)}
            subtitle="Non-GST Farm Billing"
            variant="secondary"
            icon={<IndianRupee className="h-4 w-4" />}
          />
          <MetricCard
            title="Pending Payments"
            value={isLoading ? "—" : formatCurrency(metrics?.pendingPayments ?? 0)}
            subtitle={`${metrics?.codPendingOrdersCount ?? 0} COD · ${metrics?.onlineVerifyingOrdersCount ?? 0} Online`}
            variant="warning"
            icon={<Truck className="h-4 w-4" />}
          />
          <MetricCard
            title="Retailer Booths"
            value={isLoading ? "—" : `${metrics?.activeRetailersCount ?? 0} Active`}
            subtitle={`${metrics?.suspendedRetailersCount ?? 0} on hold`}
            icon={<Users className="h-4 w-4" />}
          />
        </div>
      </section>

      {/* 2. Interactive FilterBar and DataTable */}
      <section className="space-y-4">
        <h2 className="font-serif text-lg font-bold text-primary flex items-center gap-2">
          <Layers className="h-4 w-4 text-secondary" />
          2. Data Table with Status Tabs &amp; Search
        </h2>
        <FilterBar
          tabs={[
            { id: "all", label: "All Orders", count: orders.length },
            {
              id: "processing",
              label: "Processing",
              count: orders.filter(
                (o) =>
                  o.orderStatus === "CONFIRMED" ||
                  o.orderStatus === "PROCESSING" ||
                  o.orderStatus === "READY_FOR_DELIVERY"
              ).length,
            },
            {
              id: "out",
              label: "Out for Delivery",
              count: orders.filter((o) => o.orderStatus === "OUT_FOR_DELIVERY")
                .length,
            },
            {
              id: "delivered",
              label: "Delivered",
              count: orders.filter((o) => o.orderStatus === "DELIVERED").length,
            },
          ]}
          activeTab={activeTab}
          onTabChange={setActiveTab}
          searchSlot={
            <SearchInput
              value={searchValue}
              onChange={setSearchValue}
              placeholder="Filter by retailer, area, or code..."
            />
          }
          actionsSlot={
            <Button size="sm" variant="outline" disabled>
              Export CSV
            </Button>
          }
        />
        <DataTable
          data={filteredOrders}
          columns={columns}
          keyExtractor={(item) => item.id}
          isLoading={isLoading}
          emptyTitle="No live orders match filters"
          emptyDescription="Orders recorded in Supabase will appear here automatically."
        />
      </section>

      {/* 3. Form Controls & Modals */}
      <section className="space-y-4">
        <h2 className="font-serif text-lg font-bold text-primary flex items-center gap-2">
          <Layers className="h-4 w-4 text-secondary" />
          3. Form Controls, Dialogs &amp; Slide-over Drawer
        </h2>
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <Card>
            <CardHeader>
              <CardTitle>Standard High-Density Inputs</CardTitle>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="space-y-1">
                <Label required>Retailer Firm Name</Label>
                <Input placeholder="Enter retailer shop name" />
              </div>
              <div className="space-y-1">
                <Label required>Registered Service Area</Label>
                <Select defaultValue={uniqueAreas[0] ?? ""}>
                  {uniqueAreas.length === 0 ? (
                    <option value="">No areas available</option>
                  ) : (
                    uniqueAreas.map((area) => (
                      <option key={area} value={area}>
                        {area}
                      </option>
                    ))
                  )}
                </Select>
              </div>
              <div className="space-y-1">
                <Label>Operational Dispatch Notes</Label>
                <Textarea placeholder="Special handling notes or delivery instructions..." />
              </div>
              <div className="pt-2 border-t border-dairy-subtle space-y-3">
                <Switch
                  checked={switchChecked}
                  onCheckedChange={setSwitchChecked}
                  label="Automated Ordering Gate Preview"
                  description="Mirrors active ordering schedule window state"
                />
                <Checkbox
                  checked={checkboxChecked}
                  onCheckedChange={setCheckboxChecked}
                  label="Verify cash receipt with physical collection voucher"
                />
              </div>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Modals &amp; Slide-over Drawers</CardTitle>
            </CardHeader>
            <CardContent className="space-y-4">
              <p className="text-xs text-muted-foreground">
                Accessible Radix UI centered dialogs and slide-over drawers bound to live Supabase entities:
              </p>
              <div className="flex flex-wrap gap-3">
                <Dialog>
                  <DialogTrigger asChild>
                    <Button variant="outline">Open Retailer Dialog</Button>
                  </DialogTrigger>
                  <DialogContent>
                    <DialogHeader>
                      <DialogTitle>Retailer Profile Summary</DialogTitle>
                      <DialogDescription>
                        {featuredRetailer
                          ? `Details for ${featuredRetailer.businessName} (${featuredRetailer.accountCode}).`
                          : "No retailer record available in Supabase."}
                      </DialogDescription>
                    </DialogHeader>
                    {featuredRetailer && (
                      <div className="py-2 text-xs space-y-2">
                        <p>
                          <strong>Owner:</strong> {featuredRetailer.ownerName}
                        </p>
                        <p>
                          <strong>Location:</strong> {featuredRetailer.area},{" "}
                          {featuredRetailer.city}
                        </p>
                        <p>
                          <strong>Est. Daily Milk:</strong>{" "}
                          {featuredRetailer.dailyMilkDemandLiters} Liters
                        </p>
                      </div>
                    )}
                    <DialogFooter>
                      <Button variant="outline">Close</Button>
                    </DialogFooter>
                  </DialogContent>
                </Dialog>

                <Drawer>
                  <DrawerTrigger asChild>
                    <Button>
                      <Truck className="h-4 w-4 mr-1.5" />
                      Open Dispatch Drawer
                    </Button>
                  </DrawerTrigger>
                  <DrawerContent width="max-w-md" aria-label="Dispatch Details Drawer">
                    <div className="space-y-4 text-xs">
                      <p className="text-muted-foreground">
                        Latest delivery consignment from Supabase:
                      </p>
                      {activeDelivery ? (
                        <div className="p-3 bg-dairy-surface-low rounded-lg space-y-1">
                          <p className="font-bold text-primary">
                            {activeDelivery.id} · {activeDelivery.orderCode}
                          </p>
                          <p className="text-muted-foreground">
                            Driver: {activeDelivery.driverName || "Unassigned"}
                          </p>
                          <p className="text-muted-foreground">
                            Van: {activeDelivery.commonVanInfo || "Not specified"}
                          </p>
                          <p className="text-muted-foreground">
                            Crates: {activeDelivery.cratesCount}
                          </p>
                        </div>
                      ) : (
                        <p className="text-muted-foreground">
                          No delivery records available yet.
                        </p>
                      )}
                      <DrawerClose asChild>
                        <Button className="w-full mt-4">Close Drawer</Button>
                      </DrawerClose>
                    </div>
                  </DrawerContent>
                </Drawer>
              </div>

              {blockedRetailer && (
                <div className="pt-4 border-t border-dairy-subtle">
                  <ErrorAlert
                    title="Pending-Payment Hold Active"
                    message={`Retailer ${blockedRetailer.businessName} has an outstanding balance of ${formatCurrency(Number(blockedRetailer.outstandingBalance || 0))}.`}
                  />
                </div>
              )}
            </CardContent>
          </Card>
        </div>
      </section>

      {/* 4. Data Visualizations & Timeline */}
      <section className="space-y-4">
        <h2 className="font-serif text-lg font-bold text-primary flex items-center gap-2">
          <Layers className="h-4 w-4 text-secondary" />
          4. Charts &amp; Order Lifecycle Timeline
        </h2>
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <Card>
            <CardHeader>
              <div className="flex items-center justify-between">
                <CardTitle>Order Intake Distribution</CardTitle>
                <Badge variant="confirmed">Live Hourly Buckets</Badge>
              </div>
            </CardHeader>
            <CardContent>
              {chartData.length === 0 ? (
                <p className="text-xs text-muted-foreground py-8 text-center">
                  No order distribution data recorded yet.
                </p>
              ) : (
                <SimpleChart data={chartData} type="bar" height={220} />
              )}
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Order Lifecycle Progression Timeline</CardTitle>
            </CardHeader>
            <CardContent>
              {timelineSteps.length === 0 ? (
                <p className="text-xs text-muted-foreground py-8 text-center">
                  No order lifecycle history recorded yet.
                </p>
              ) : (
                <Timeline steps={timelineSteps} />
              )}
            </CardContent>
          </Card>
        </div>
      </section>

      {/* 5. Operational Notifications */}
      <section className="space-y-4">
        <h2 className="font-serif text-lg font-bold text-primary flex items-center gap-2">
          <Layers className="h-4 w-4 text-secondary" />
          5. Operational Notifications
        </h2>
        <div className="space-y-2 max-w-2xl">
          {notifications.length === 0 ? (
            <p className="text-xs text-muted-foreground">
              No operational notifications recorded in Supabase yet.
            </p>
          ) : (
            notifications.map((notif) => (
              <NotificationItem
                key={notif.id}
                title={notif.title}
                message={notif.message}
                timestamp={new Date(notif.timestamp).toLocaleString("en-IN", {
                  day: "2-digit",
                  month: "short",
                  hour: "2-digit",
                  minute: "2-digit",
                })}
                severity={
                  notif.priority === "URGENT" || notif.priority === "HIGH"
                    ? "warning"
                    : "info"
                }
                read={notif.isRead}
              />
            ))
          )}
        </div>
      </section>
    </div>
  );
}
