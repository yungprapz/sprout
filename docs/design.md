# Design

Every session grows a plant, and every finished plant stays in the garden. The app should make it pleasant to put the phone down and should never compete for attention itself.

## What motivates

| Choice | Reason |
|---|---|
| Session length is chosen as a plant | The person picks something to gain, so starting feels like a treat |
| The plant grows live and blooms only at the end | Progress is visible and finishing has a clear payoff |
| "What is this time for?" is asked at the start | The person's own reason is shown again if they think about leaving |
| Each plant in the garden can be tapped to recall its session | The garden becomes a diary of time well spent |
| Seasons, weather and visitors change the garden | It feels alive without asking for anything. Visitors arrive at fixed numbers of plants |
| Setup grows a plant step by step | Progress is visible from the first tap |
| Home shows the closest milestone | A goal within reach is easier to act on |
| The early exit wait has a breathing circle | The wait is a pause to decide in |

## What Sprout does not do

- Plants never wilt, and leaving early never removes one.
- Rewards are never random. The plant for each length is shown in advance.
- There are no reminders to come back.
- After 30 minutes in a day, Home says that today is taken care of.

## Drawing

Plants and the garden are vector data in `SproutCore`, so another client can draw the same garden. The iPhone app only paints them. Endless motion stops when Reduce Motion is on.
