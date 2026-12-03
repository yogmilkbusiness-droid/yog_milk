import assert from "node:assert/strict";
import test from "node:test";
import { SupabaseClient } from "@supabase/supabase-js";
import { NotificationsService } from "../lib/services/notifications-service";

test("NotificationsService enforces RBAC roles and validates inputs", async () => {
  const fakeSupabase = {
    from: () => ({
      insert: async () => ({ error: null }),
    }),
  } as unknown as SupabaseClient;

  const service = new NotificationsService(fakeSupabase);

  assert.equal(service.canBroadcast("SUPER_ADMIN"), true);
  assert.equal(service.canBroadcast("DISPATCH_COORDINATOR"), true);
  assert.equal(service.canBroadcast("ACCOUNTS_EXECUTIVE"), false);
  assert.equal(service.canBroadcast("WAREHOUSE_SUPERVISOR"), false);
  assert.equal(service.canBroadcast(null), false);

  await assert.rejects(
    () =>
      service.sendBroadcast({
        title: "   ",
        message: "Body",
        audience: "ALL_RETAILERS",
        priority: "NORMAL",
      }),
    /title is required/i
  );

  await assert.rejects(
    () =>
      service.sendBroadcast({
        title: "Dawn Alert",
        message: "",
        audience: "ALL_RETAILERS",
        priority: "HIGH",
      }),
    /message body is required/i
  );

  const count = await service.sendBroadcast({
    title: "Dawn Alert",
    message: "Supply arrives at 05:30 AM.",
    audience: "ALL_RETAILERS",
    priority: "HIGH",
  });
  assert.equal(count, 1);
});
