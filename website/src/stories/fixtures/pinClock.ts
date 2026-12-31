/**
 * A story's `beforeEach` that holds the clock, both `Date.now()` and
 * `new Date()`, at one moment and puts it back after, so a countdown or a date
 * that names its year is the same in every saved picture.
 */
export const pinClock = (now: number) => () => {
  const RealDate = globalThis.Date;
  globalThis.Date = new Proxy(RealDate, {
    construct: (target, args) => (args.length ? Reflect.construct(target, args) : new target(now)) as Date,
    get: (target, key) => (key === "now" ? () => now : Reflect.get(target, key) as unknown),
  });
  return () => { globalThis.Date = RealDate; };
};
