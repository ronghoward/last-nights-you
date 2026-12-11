# NFR Design Patterns (whole project)

- **Merged rooms**: vertex colour and a pattern number let the whole house use one material, so a room is one draw call.
- **Two kinds of ball**: about 14,000 real ones around the player, simpler beyond 3 m, then a flat surface that draws the same balls in the same places out to the horizon.
- **3D scaling**: above 1200 lines (800 without detail) only the 3D view is drawn smaller and upscaled. Text stays sharp.
- **Light layers**: rooms use one of four render layers in a 2x2 pattern. A lamp lights only its own layer and moving things.
- **Seed streams**: each random decision hashes the run seed with its own label, so changes in one system never shift another.
- **Recording limit**: idle time is trimmed. A full recording halves its sample rate instead of growing.
- **Safe saves**: write to a temporary file, then rename. Validate every field when loading. Objects are never deserialised.
