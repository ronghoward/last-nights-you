# Echo - Logic Model

## Recording
Ten times a second, store position, facing, flags (running, crouching, lantern, hiding) and wardrobe. When 3000 samples are stored, drop every second one and double the interval, so any night fits.

## Replay
Time runs forwards to the end of the route and back again. Position and facing are interpolated. It starts from the route point farthest from tonight's player.

## Waking
```text
ASLEEP -----> STIRRING -----> CHASING -----> SEARCHING -----> RETURNING --> ASLEEP
   ^             |               ^               |                |
   +-- calms ----+               +---- sees the player again -----+
```
- **Asleep**: follows the route.
- **Stirring**: stops and turns towards the player.
- **Chasing**: eyes open, takes the shortest path.
- **Searching**: goes to where it last saw the player and looks around.
- **Returning**: walks back to where it left the route.

## Testable Properties
| Property | Category |
|---|---|
| A recording never exceeds the sample limit | Invariant |
| Sampled positions stay within the recorded bounds | Invariant |
| The farthest point is at least as far as every sample | Oracle |
| Encoding and decoding a recording returns the same recording | Round-trip (tested in the night unit) |
| Suspicion rate is never negative, and never rises with distance | Invariant |
| Being hidden, or crouching, never makes the player easier to notice | Invariant |
| Suspicion stays within 0 to 1 for any input sequence | Invariant |
