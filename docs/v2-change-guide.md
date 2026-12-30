# V2 change guide - attendee capacity

Do not implement or deploy V2 until V1 has passed the base tests, been deployed, and has healthy monitoring evidence. Keep V1 records in the same browser origin.

## Required behaviour
- Room capacities: Cedar 6, Maple 12, Oak 20.
- Accept only an integer attendee count from 1 through the selected room's capacity.
- Reject missing, zero, negative, fractional and over-capacity values.
- Show attendee count in the reservations table.
- Existing V1 records remain visible and show "Not recorded" because the legacy record has no attendee count.
- Keep the exact existing localStorage key: roomwise-reservations-v1.
- Update APP_VERSION to 2.0.0 in the feature branch only.

## Implementation sequence
1. Create a feature branch from the deployed V1 master commit.
2. Add a required number input named attendees in site/index.html, min=1, step=1.
3. In site/app.js, update max when the selected room changes. Pass Number(attendees.value) into RoomWise.reserve. Display the attendee count or Not recorded in the table.
4. In site/logic.js, find the selected room in RoomWise.rooms. Validate Number.isInteger(input.attendees), input.attendees >= 1 and input.attendees <= selectedRoom.capacity. Store attendees on each new reservation.
5. Do not change app.js's localStorage key. Do not discard legacy objects.
6. Update the seven V1 test fixtures with valid counts and retain all seven existing behaviours. Add tests for room capacity, over-capacity, zero, negative, fractional, missing values and V1 compatibility.
7. Update table headings/styles as required. Change APP_VERSION to 2.0.0.
8. Run bash scripts/validate-local.sh.

Example validation:

    const selectedRoom = rooms.find(room => room.id === input.room);
    if (!selectedRoom) throw new Error('Choose an available meeting room.');
    if (!Number.isInteger(input.attendees) ||
        input.attendees < 1 ||
        input.attendees > selectedRoom.capacity) {
      throw new Error('Attendee count must be a whole number from 1 to the room capacity.');
    }

When creating a reservation, include attendees: input.attendees. Older V1 records do not contain this field; preserve them as-is.

## Demonstrate the failing feature test
After writing V2 tests on the feature branch, temporarily break one attendee-validation condition and push that commit. The PR CI must fail. Correct the validation and push again; the PR must then pass. Never merge the intentionally failing commit.

## Pull request and release
- Open a PR from the feature branch to master.
- Confirm CI passes; review changes and merge only after all checks pass.
- A push to master deploys V2.0.0 through the same ZIP/checksum/Blob/Run Command path, once trainer deployment access is enabled.
- Keep the same browser, host and local tunnel origin. Verify old V1 records remain and legacy attendee fields show Not recorded.
- Verify valid capacity values are accepted and invalid values rejected. Confirm the release panel shows 2.0.0 and the new commit SHA.
- Add Grafana dashboard annotations for V1 and V2 including build ID, commit SHA, UTC time and status.
