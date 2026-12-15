let realtimeChannelSeq = 0;

/**
 * Generates a unique Supabase Realtime channel name per subscription so React 18
 * StrictMode double-effects and concurrent widgets never collide on an already-subscribed channel.
 */
export function nextRealtimeChannelName(prefix: string): string {
  realtimeChannelSeq += 1;
  return `${prefix}-${realtimeChannelSeq}-${Date.now()}`;
}
