# Business Logic Model - Unit 2: monster (CR6)

## 1. Per-tick loop (host or solo; physics rate)
1. **Present?** If before the arrival time, do nothing; at the arrival time, place it and play the arrival (SP3).
2. **Sense.** Night passes `set_targets` (every player's pos, flags and beam). Noise events gathered since the last tick are turned into NoiseHeard with Hearing (H1-H4). Sight checks each player and each beam (V1-V5). Memory hints near it are added.
3. **Think.** `MonsterBrain.update(delta, senses)` applies the transition table (B) and returns the state, goal, target and speed.
4. **Plan.** If the goal moved more than 1.5 m, or the route is used up, re-plan with NavGraph (drops allowed per SP4). Stuck rule SP5.
5. **Act.** Walk the route; on links, play climb, ramp or drop movement. Hideout check sequence (HD). Catch test (C).
6. **Speak.** Offer the tick's triggers to LineBook (L3); if it returns a line, Voice says it and the Hud shows the subtitle.
7. **Animate.** TallBody.animate(velocity, state, look target, delta).
8. **Record.** RouteLog samples players (M1).

## 2. Brain state machine
```text
                 heard or beam
   ROAM -----------------------------> INVESTIGATE --- arrived ---> SEARCH
    |  ^                                    |                         |
    |  +----------- 12 s, nothing ----------+-------------------------+
    |
    +-- timer --> LISTEN -- 2 to 4 s --> ROAM
    +-- ambush spot near --> AMBUSH -- target below or beside --> CHASE
                                 +---- 20 s, nobody ------------> ROAM

   any -- alert 0.4 to 1, far, not faced --> STALK -- faced, close or alert 1 --> CHASE
   any -- alert 1 or beam on face -------------------------------------------> CHASE
   CHASE -- unseen 2 s, destination known --> CUT_OFF -- 10 s or reached --> SEARCH
   CHASE or CUT_OFF -- 8 s with no sense ------------------------------------> SEARCH
```
Text alternative: it roams, and pauses to listen. A noise or a flashlight beam makes it investigate, and then search where the noise was. Near a remembered ambush spot it may wait there and spring out. If it half-notices a player far away it stalks them, and it chases once it is sure, the player faces it, they come close, or a beam hits its face. When it loses sight during a chase, it tries to cut the player off at their likely destination. After 8 s with no sign of them, it gives up and searches.

## 3. Memory over a week
```text
night n:   RouteLog records every player
             |
escape/lose  v
           HabitMemory.learn(log)   decay older x0.7, last night x2
             |
save v3      v
           RunState.memory  --> Store
             |
night n+1:   v
           places_to_check, ambush spots, hideouts to check, line facts
```
Text alternative: during each night the route log records every player. When the night ends, habit memory learns from it, fading older nights. Memory is saved with the run. On the next night it gives the monster places to check, ambush spots, hideouts to check and facts for its lines.

## 4. Voice pipeline
1. LineBook.next_line(context, now) gives {id, text} or nothing (L2, L4, L5).
2. Voice.say(text, gentle): DisplayServer TTS with pitch 0.35 and rate 0.75 (gentle: rate 0.65, volume 70%). The volume follows the distance to the listener, from 100% near down to 35% far, never silent ("in your head").
3. A synthesized growl stream plays from the monster's position under the voice, for the line's length.
4. Hud.subtitle(text, 1.5 + 0.06 x characters).
5. No TTS voice installed: steps 3 and 4 only (N5).

## 5. Meta watcher
MetaWatcher listens all session to pause and resume, window focus, the settings-changed signal and a play-time clock. It queues notices (MW1). During a night it offers at most 2 to LineBook (MW2) with a glitch (MW3). At the end of the session (quit) it writes `quit_mid_night` and play minutes to the profile, and keeps unused notices for lobby messages (MW4).

## 6. Night wiring (solo, until unit 3 adds modes)
Night creates TallOne after building the world: `setup(nav, run.memory, SOLO, gentle)`. It forwards Player noise to `hear`, calls `set_targets` each tick, handles `caught_player` (jumpscare, then the existing caught flow: lose Lucidity, restart or end), and gives RouteLog to RunState on escape or loss.
