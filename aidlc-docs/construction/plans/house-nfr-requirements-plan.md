# NFR Requirements Plan (whole project)

### Question 1
Which renderer?

A) Forward+ with automatic fallback to OpenGL (Recommended)

B) Compatibility only

X) Other (please describe after [Answer]: tag below)

[Answer]: A

### Question 2
Which property-testing framework? None exists for GDScript.

A) A small in-project harness on top of GUT with generators, shrinking and seeds (Recommended)

B) Seeded loops without shrinking

X) Other (please describe after [Answer]: tag below)

[Answer]: A - Required by PBT-08 and PBT-09.

**Not applicable**: scalability, availability and security of services (there are none).

- [x] nfr-requirements.md
- [x] tech-stack-decisions.md
