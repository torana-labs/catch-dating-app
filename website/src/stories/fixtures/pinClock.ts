/**
 * A story's `beforeEach` that holds `Date.now` at one moment and puts it back
 * after, so a clock or a countdown is the same in every saved picture.
 */
export const pinClock = (now: number) => () => {
  const realNow = Date.now;
  Date.now = () => now;
  return () => { Date.now = realNow; };
};
