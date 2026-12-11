# NFR Requirements (whole project)

| ID | Requirement | Verified by |
|---|---|---|
| N-1 | 60 FPS at 1080p with six selves | Frame times in the scripted playthrough |
| N-2 | A night loads in under 2 s | Timed in the playthrough |
| N-3 | Echo senses and movement under 2 ms per tick for eight | Follows from N-1 |
| N-4 | A run save stays under 2 MB | Property test on the sample limit |
| N-5 | Invalid saves never crash | Tests with damaged data |
| N-6 | Rules are deterministic for a seed | Property tests |
