# Performance Test Instructions

Run the windowed playthrough in e2e-test-instructions.md. It prints median, 95th and 99th percentile frame times. The target is under 16.7 ms.

## Results (Apple M5 Max, 1080p)
| Measure | Result | Target |
|---|---|---|
| Frame, detailed, 4 selves | 8.2 ms | 16.7 ms |
| Frame, Detailed graphics off | 5.5 ms | 16.7 ms |
| Night load | 50 ms or less | 2 s |
| Sound synthesis at start-up | 200 ms on a worker thread | - |

The M1 and mid-range PC named in NFR-1 were not available, so those are not yet measured. Version 2 is much heavier than version 1, so slower machines may need Detailed graphics off.
