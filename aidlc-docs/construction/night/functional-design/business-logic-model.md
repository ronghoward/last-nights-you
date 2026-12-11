# Night - Logic Model

## Night plan
Choose a start room at least three doorways from the Waking Door and different from last night's. Then place clocks one at a time, each time taking the best spread of four random rooms, never in the start or exit room.

## Night flow
```text
wake --> explore and wind --> last clock --> alarm, door opens --> escape --> morning
             |                                   |
             +----------- caught ----------------+--> lose 1 Lucidity --> same night again
                                                                     or run over at 0
```

## Run
Escaping adds the recording as a past self, banks Insight and moves to the next night. After night 7 the player may stop or continue into Insomnia.

## Testable Properties
| Property | Category |
|---|---|
| Same seed and night give the same plan | Invariant |
| Clock rooms are distinct and are never the start or exit | Invariant |
| The start differs from the night before | Invariant |
| Insight and Lucidity never go below zero for any sequence of actions | Invariant |
| There are never more than eight past selves | Invariant |
| Offers are distinct and purchasable | Invariant |
| Decoding an encoded run returns the same run | Round-trip |
| Damaged data decodes to nothing, never an error | Invariant |
