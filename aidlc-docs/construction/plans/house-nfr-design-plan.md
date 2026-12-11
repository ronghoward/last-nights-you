# NFR Design Plan (whole project)

### Question 1
How are draw calls kept low?

A) One merged mesh and one shared material per room (Recommended)

B) Separate nodes with occlusion culling

X) Other (please describe after [Answer]: tag below)

[Answer]: A

### Question 2
How is light kept from leaking through walls cheaply?

A) Light layers alternating between neighbouring rooms (Recommended)

B) Shadows on every lamp

X) Other (please describe after [Answer]: tag below)

[Answer]: A

**Not applicable**: scaling, queues, caches and security patterns.

- [x] nfr-design-patterns.md
- [x] logical-components.md
