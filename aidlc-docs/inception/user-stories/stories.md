# User Stories

Format: As a [persona], I want [goal], so that [benefit].

## Falling asleep
> **Updated by CR6**: the game now starts in the lobby. See S39, S40.

**S1 - Start a run.** As a Newcomer, I want to start from the title in one click, so that I am playing at once. (FR-1, 23)
- New Week begins night 1 in a fresh house. Continue appears only when a run is saved.

**S2 - Learn in context.** As a Newcomer, I want hints when they matter, so that I do not read a manual. (FR-26)
- Hints cover moving, winding, the door, then the twist on the first morning and night 2. Each appears once per run.

**S3 - Explore strange rooms.** As a Light Sleeper, I want distinct, impossible rooms, so that exploring is rewarding and I can find my way. (FR-2, 3, 4)
- Eight or more themes. Nothing is unreachable. The house only grows.

> **Updated by CR6**: the flashlight replaces the lantern. See S37.

**S4 - Move with intent.** As a Light Sleeper, I want to walk, run, crouch and use a lantern, so that I can choose my risk. (FR-5, 6)
- Running drains stamina and is heard from farther away. Crouching is silent. The lantern makes me easier to see.

## The night
**S5 - Wind the clocks.** As a Newcomer, I want to find and wind clocks, so that the way out opens. (FR-17, 18)
- Ticking gets louder as I approach. Releasing early loses progress. The counter updates. The last clock opens the door.

> **Superseded by CR6**: past selves are replaced by the Tall One. See S26, S31.

**S6 - Meet myself.** As a Newcomer, I want to see my own route replayed, so that the twist lands. (FR-9 to 12)
- On night 2 one self follows my night 1 route, facing where I faced. It never starts on top of me.

> **Superseded by CR6**: hideouts now remember the Tall One's checks. See S31.

**S7 - Occupied hiding places.** As a Planner, I want hiding to have consequences later, so that I think before I use a wardrobe. (FR-7, 15)
- A wardrobe I used is taken while that self is inside. It warns me by sound and by its prompt.

**S8 - Plan on the map.** As a Planner, I want old routes on the map, so that I can avoid or exploit them. (FR-8)
- Each route has its day's colour and letter. Current positions are not shown without Deja Vu.

**S9 - Be noticed fairly.** As a Newcomer, I want to see suspicion rising, so that I can react. (FR-13)
- An eye on the HUD opens as suspicion grows. Suspicion fades when I break contact.

> **Superseded by CR6**: see S29.

**S10 - Escape a chase.** As a Planner, I want to break a chase by breaking sight, so that being noticed is not the end. (FR-14)
- The chaser searches my last known position and then returns to its route.

> **Superseded by CR6**: Insight now comes from other sources. See S35.

**S11 - Shadow myself.** As a Planner, I want rewards for following my past self, so that danger is tempting. (FR-16)
- Insight rises while I am close behind, in sight and unnoticed, up to a nightly cap.

> **Updated by CR6**: see S34 (jumpscare), S36 (solo) and S47 (co-op).

**S12 - Be caught.** As a Newcomer, I want failure to be quick and clear, so that I try again. (FR-19)
- One Lucidity lost, told which day's self caught me, and back in the night within seconds.

## The morning
**S13 - Choose a Habit.** As a Planner, I want to spend Insight, so that runs play out differently. (FR-20, 21)
- Three seeded offers with prices. I cannot buy what I cannot afford or already have at maximum.

**S14 - Finish the week.** As a Planner, I want an ending on night 7, so that a run has a goal. (FR-22)
- Victory shows run statistics and offers Insomnia.

> **Updated by CR6**: no selves pile up. Insomnia continues with the Tall One growing smarter each night. See S31.

**S15 - Go without sleep.** As a Planner, I want an endless mode, so that I can chase a best result. (FR-22)
- At most eight selves. The oldest fades first. Best night is saved.

## Around the game
**S16 - Make it comfortable.** As a Light Sleeper, I want comfort settings, so that I can play at all. (FR-24)
- Settings apply immediately and persist. Gentle Sleep slows selves and gives five Lucidity.

**S17 - Stop and come back.** As a Newcomer, I want my run saved, so that I can stop. (FR-25)
- The run saves each morning. A damaged save is ignored, not fatal.

**S18 - Play on my computer.** As a Light Sleeper, I want Mac and Windows builds with gamepad support, so that I can play how I like. (FR-23, NFR-2)
- Both exports come from one project. Every menu works without a mouse.

## Coverage
Every functional requirement FR-1 to FR-26 appears in at least one story.

---

# Change Request 6 - Floors, the Tall One, lobby and online co-op

Source: `../requirements/change-request-6.md`. Epics by area; inside each epic the stories follow the play journey.
How each criterion is checked: **[T]** GUT test, **[A]** autopilot, **[N]** two-instance co-op smoke test, **[P]** playtest by a person.

## Epic L - The lobby
**S39 - Wake up in the lobby.** As a Newcomer, I want the game to open in a fun room, so that I am playing from the first second. (R22)
- The game boots straight into a cube-shaped lobby with confetti on the floor; no title menu first. [T][P]
- Confetti scatters when I walk or jump through it. [P]
- The title, Settings and Quit are part of the room; Esc opens the usual menu. [T]
- Lobby messages from the Tall One can appear here (see S33). [P]

**S40 - Start solo from the pad.** As a Newcomer, I want to step on a pad to start, so that I do not hunt through menus. (R23)
- Standing on the Solo pad starts a 3-second countdown; stepping off cancels it. [T]
- Countdown end: confetti burst, then the night starts (new week, or the saved one continues). [T][A]

**S41 - Old save from before.** As a Planner, I want an old save handled gracefully, so that the new version does not crash. (Constraints)
- A pre-CR6 save shows "this week was from an older version" and starts a fresh week. [T]
- A damaged save is still ignored, not fatal. [T]

**S42 - Open co-op from the pad.** As a Host, I want a Co-op pad, so that I can choose to play with a friend. (R24)
- Standing on the Co-op pad opens Host or Join; Cancel returns to the lobby. [T]

## Epic C - Online co-op
**S43 - Host a game.** As a Host, I want to start hosting and see what to tell my friend, so that they can join. (R24, R25)
- Host shows my address and the port (default 24567, changeable in Settings). [T]
- The game tries to open the port on my router; it says whether that worked, and if not which port to forward. [T][P]
- Only one guest can join; a third connection is refused. [N]

**S44 - Join a friend.** As a Guest, I want to type an address and join, so that I am in my friend's game. (R24, R25, R29)
- Join accepts an IP or host name, with optional `:port`. [T]
- On success I appear in the host's lobby next to them. [N]
- Wrong address or no answer: a clear message after at most 10 seconds and I am back in my lobby. [N]
- A different game version is refused with "Your friend has a different version". [N]

**S45 - Share one night.** As a Host or Guest, I want us to be in the same world, so that we can work together. (R24, R26)
- The night starts only when both players stand on the pad. [N]
- Both see the same house, keys, gaps, hideouts, doors and ball sprays. [N]
- Either player can dig a key; it is gone for both. [N]
- The Waking Door opens for both; the night is won when both reach it. [N]

**S46 - See my partner.** As a Host or Guest, I want to see my friend as a real moving body, so that being together feels real. (R27)
- My partner is a full body that walks, runs, crouches, jumps, climbs, digs, hides and holds the flashlight. [N][P]
- A name tag shows "Host" or "Guest". [N]
- I hear their footsteps and breathing, and see their flashlight beam, in 3D. [P]

**S47 - Fall or be caught in co-op.** As a Host or Guest, I want to come back next to my friend, so that one mistake does not end it for both. (R7; interpretation 4)
- Falling in the pit: I respawn next to my partner if they are alive, otherwise at the start. [T][N]
- Caught by the Tall One: jumpscare, one Lucidity lost, then I respawn next to my partner after 10 seconds. [T][N]
- The night is lost only if both of us are caught at the same time. [T]

**S48 - The week is the host's.** As a Host, I want my save to be used, so that playing with a friend keeps my progress. (R28)
- The host's week is loaded and saved; the guest's own save is untouched. [N]
- The morning screen shows on both computers; only the host can buy Habits. [N]

**S49 - When someone leaves.** As a Host or Guest, I want leaving to be handled, so that I am never stuck. (R29)
- Guest leaves: the host gets a message and continues solo. [N]
- Host leaves or the connection drops: the guest gets a message and returns to the lobby. [N]

**S50 - Play through lag.** As a Host or Guest, I want co-op to stay smooth on a normal internet connection, so that it is fun. (N2, N3)
- With 150 ms latency and 2% loss, partner and monster movement still look smooth (interpolated). [N]
- The guest can only send its own input and actions; malformed or oversized messages are dropped. [T]


**S51 - Crawl through vents.** As a Dreamer, I want to crawl into a vent and come out in another room or on another floor, so that I have shortcuts and escape routes. (R30, R31, R34)
- [A] Walking into a grate while crouched, or pressing Interact at it, puts me in the vent; I crawl to the other grate and come out there.
- [A] In a vertical shaft I climb up or let myself down; I can turn back at any time.
- [T] Every vent end is reachable on foot and never over a gap (property test).

**S52 - Hide in a vent.** As a Dreamer, I want to lie still in a vent to hide, so that a duct can save me. (R32)
- [A] After 1 s of keeping still in a vent, the HUD shows me as hidden; moving shows me again.
- [T] A still player in a vent is not seen and is heard at reduced loudness.

**S53 - It crawls in after you.** As a Dreamer, I want the Tall One to follow me into the vents just as fast as I crawl, so that vents are tense and not a safe zone. (R33)
- [A] When it chases me into a vent, I hear its claws in the metal behind me; it can catch me inside.
- [T] NavGraph routes use vents for the monster; crawl speed equals the player's crawl speed.

## Epic W - The world
**S19 - Move between floors.** As a Newcomer, I want three floors joined by ladders and ramps, so that the house has height. (R1, R2)
- Three floors, 4.2 m apart; every room on every floor can be reached. [T]
- Ramps and ladders join each floor to the next, as in the sketch. [T][P]

**S38 - Climb ladders.** As a Newcomer, I want ladders that are easy to use, so that climbing is not fiddly. (R21)
- Walk into a ladder to grab it; look up or down to climb that way; jump to let go. [T]
- Climbing makes noise the Tall One can hear. [T]

**S20 - Get lost in a bigger house.** As a Planner, I want a much bigger house, so that every night has new ground. (R3, N1)
- Up to 12x12 rooms per floor, growing from a smaller core on night 1 to full size by night 7. [T]
- Frame time with Detailed graphics stays near the post-CR5 baseline (median about 13 ms at 1600x900); no stall over 50 ms when entering new areas. [A]

**S21 - Jump onto soft play.** As a Newcomer, I want to jump onto obstacles, so that I can climb, escape and explore. (R8)
- I can stand on top of blocks, steps, rollers, domes, islands and slide tops. [T]
- Jumping at an edge up to 1.4 m high pulls me up onto it. [T][P]

**S22 - Run an obstacle course.** As a Newcomer, I want more and new obstacles, so that rooms are fun to move through. (R9)
- New pieces: beam walk, tunnel, stacked cubes, net bridge between floors, crawl pipe. [T]
- Every room keeps a walkable route through it. [T]

**S23 - Drop to the floor below.** As a Planner, I want gaps in upper floors to drop me safely, so that I can use them as shortcuts. (R5)
- Falling through a gap in Fl.2 or Fl.3 lands me on the floor below with no harm. [T]

**S24 - Fear the pit.** As a Planner, I want a deep pit with clear edges, so that falls are my fault, not the game's. (R4)
- Gaps in Fl.1 open onto a pit at least 30 m deep, with balls far below. [T][P]
- A gap is never on the spawn, the exit, a key, or the only route to one of them. [T]
- The edge of a gap is visible in the dark (lip, light, sound of the drop). [P]

**S25 - Fall and come back.** As a Newcomer, I want falling to kill me but bring me back quickly, so that I keep playing. (R6, R7)
- Falling below the kill depth: short fall, fade to black, "you fell" sting. [T][P]
- Solo: respawn at the night's start; keys already dug stay dug. [T]
- Deaths count in the end-of-week stats. [T]

## Epic T - The Tall One
**S26 - Meet the Tall One.** As a Newcomer, I want one terrifying monster, so that I know exactly what I am running from. (R10, R12)
- One monster per night, about 3 m tall, with arms dragging to the floor, hooked claws and a small head with a vertical slit face. [T][P]
- No past selves appear anywhere: no following, no echo replays. [T]

**S27 - Believe it is real.** As a Newcomer, I want the Tall One to look and move really realistically, so that it is properly scary. (R11)
- Detailed body (ribs, joints, sinew, sagging skin) with realistic skin shading, scars and dirt. [P]
- Feet plant on the ground; claws drag and scrape; it knuckle-walks when running; its head twitches and tilts when it listens; it climbs ladders and ramps. [T][P]
- I hear its breathing and creaking joints in 3D. [P]

**S28 - Be heard.** As a Planner, I want the Tall One to hear me well but fairly, so that sneaking matters. (R13)
- It hears walking, running, crouching, jumps, landings, digging, ladders, the flashlight click, ball sprays and my winded breathing, each at its own range. [T]
- Sound travels along the walkable route and through floors: quieter one floor away, very faint two floors away. [T]
- It goes to the loudest recent sound and searches there. [T]

**S29 - Be hunted cleverly.** As a Planner, I want the Tall One to think, so that every night is a contest. (R14)
- It roams, listens, investigates, searches, stalks, chases, cuts me off and ambushes. [T]
- It uses ladders and ramps, predicts where I am heading, and checks hiding places. [T][A]
- It gives up a chase only after it has lost me for a while; breaking sight and staying quiet can still lose it. [T]
- In co-op it picks its target from what it perceives and may switch between players. [N]

**S30 - Be seen by the light.** As a Planner, I want light to be a risk, so that I think before switching it on. (R15)
- It sees me in its view cone, and sees a lit flashlight beam from much farther away. [T]
- Shining my beam on it makes it react. [T][P]

**S31 - It remembers last night.** As a Planner, I want the Tall One to learn my habits, so that I must change how I play. (R16, R12)
- During the week it remembers my routes, hideouts used, jump spots, key spots and how I escaped. [T]
- On later nights it checks those places first. [T][A]
- Hideouts it has checked before show fingers as a warning. [T]
- The memory resets when a new week starts; it survives save and load within a week. [T]

**S32 - It talks to me.** As a Newcomer, I want the Tall One to speak about what I did, so that it feels alive. (R17, N4, N5)
- Short lines about my actions, in a deep slowed computer voice with a growl under it. [P]
- Subtitles always appear. [T]
- At most about one line every 45 seconds; Gentle Sleep makes lines rarer and gentler. [T]
- No voice installed: subtitles and growl still play. [T]

**S33 - It knows it is a game.** As a Newcomer, I want the Tall One to break the fourth wall, so that it is creepy outside the game too. (R18, N4)
- It remarks on pausing, the window losing focus, play time, quitting mid-night last time and settings changes. [T]
- It leaves messages in the lobby; the screen glitches briefly. [P]
- With Reduce flashing on, no glitch flashes. [T]
- It never uses my name or account, and never touches files outside the game's save folder. [T]

**S34 - The jumpscare.** As a Newcomer, I want a proper jumpscare when caught, so that getting caught is unforgettable. (R19, N4)
- Its face lunges at the camera with the slit mouth open, a loud screech and a camera shake. [P]
- Gentle Sleep: shorter, quieter, no lunge. As a Light Sleeper I can still play. [T][P]
- Reduce flashing: no shake or flash. [T]

**S35 - Earn Insight without selves.** As a Planner, I want new ways to earn Insight, so that Habits still matter. (Interpretation 3)
- Insight comes from keys dug up, nights escaped, and time spent close to the Tall One unseen, up to a nightly cap. [T]
- The Habits shop still works as before. [T][A]

**S36 - Be caught (solo).** As a Newcomer, I want being caught to be quick and clear, so that I try again. (Interpretation 4; updates S12)
- Jumpscare, one Lucidity lost, and the night ends as it does today. [T][A]

## Epic P - The player
**S37 - Use the flashlight.** As a Newcomer, I want a flashlight, so that I can see but must choose when. (R20)
- F (Y on gamepad) toggles a cone beam with a click. [T]
- The battery drains in about 3 minutes while it is on, recharges slowly while it is off, and flickers when low. [T]
- The HUD shows the battery. [T][P]

## Coverage
| Requirement | Stories |
|---|---|
| R1, R2 | S19 |
| R3 | S20 |
| R4 | S24 |
| R5 | S23 |
| R6 | S25 |
| R7 | S25, S47 |
| R8 | S21 |
| R9 | S22 |
| R10 | S26 |
| R11 | S27 |
| R12 | S26, S31 |
| R13 | S28 |
| R14 | S29 |
| R15 | S30 |
| R16 | S31 |
| R17 | S32 |
| R18 | S33 |
| R19 | S34 |
| R20 | S37 |
| R21 | S38 |
| R22 | S39 |
| R23 | S40 |
| R24 | S42, S43, S44, S45 |
| R25 | S43, S44 |
| R26 | S45 |
| R27 | S46 |
| R28 | S48 |
| R29 | S44, S49 |
| N1 | S20 |
| N2, N3 | S50 |
| N4 | S32, S33, S34 |
| N5 | S32 |
| N6 | every story's [T], [A] and [N] marks |
| N7 | S19, S24 (layout invariants), S31 (memory round-trip), S50 (message round-trip) |
| Interpretations 3, 4 | S35, S36, S47 |
| Save constraint | S41 |
| R30, R31, R34 | S51 |
| R32 | S52 |
| R33 | S53 |
