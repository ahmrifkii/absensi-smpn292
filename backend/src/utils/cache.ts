interface CacheEntry<V> {
  value: V;
  expiresAt: number;
}

/**
 * Cache memori ringan dengan TTL dan singleflight deduplication.
 * Cocok untuk Vercel serverless: mengurangi lonjakan query berulang dalam 1 instance
 * tanpa memerlukan Redis eksternal (Rp 0).
 */
export class TtlCache<V> {
  private readonly store = new Map<string, CacheEntry<V>>();
  private readonly inFlight = new Map<string, Promise<V>>();
  private readonly keyVersions = new Map<string, number>();
  private generation = 0;

  constructor(private readonly maxEntries = 500) {}

  get(key: string): V | undefined {
    const entry = this.store.get(key);
    if (!entry) return undefined;
    if (entry.expiresAt <= Date.now()) {
      this.store.delete(key);
      return undefined;
    }
    return entry.value;
  }

  set(key: string, value: V, ttlMs: number): void {
    if (this.store.has(key)) {
      this.store.delete(key);
    } else if (this.store.size >= this.maxEntries) {
      const oldestKey = this.store.keys().next().value;
      if (oldestKey !== undefined) {
        this.store.delete(oldestKey);
      }
    }
    this.store.set(key, { value, expiresAt: Date.now() + ttlMs });
  }

  delete(key: string): void {
    this.keyVersions.set(key, (this.keyVersions.get(key) ?? 0) + 1);
    this.store.delete(key);
    this.inFlight.delete(key);
  }

  clear(): void {
    this.generation += 1;
    this.store.clear();
    this.keyVersions.clear();
    this.inFlight.clear();
  }

  async getOrLoad(key: string, ttlMs: number, loader: () => Promise<V>): Promise<V> {
    const cached = this.get(key);
    if (cached !== undefined) {
      return cached;
    }

    const pending = this.inFlight.get(key);
    if (pending) {
      return pending;
    }

    const startGeneration = this.generation;
    const startKeyVersion = this.keyVersions.get(key) ?? 0;
    let promise!: Promise<V>;
    promise = loader()
      .then((value) => {
        if (
          this.generation === startGeneration &&
          (this.keyVersions.get(key) ?? 0) === startKeyVersion
        ) {
          this.set(key, value, ttlMs);
        }
        return value;
      })
      .finally(() => {
        if (this.inFlight.get(key) === promise) {
          this.inFlight.delete(key);
        }
      });

    this.inFlight.set(key, promise);
    return promise;
  }
}
