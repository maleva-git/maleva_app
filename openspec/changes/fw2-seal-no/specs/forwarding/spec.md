## ADDED Requirements

### Requirement: Agent types and checks the customs seal no on the stop card
A Seal, Break seal or Seal-and-break stop card SHALL offer "Seal no". On a seal stop the agent SHALL type the seal no he
puts on the truck (`PUT /api/forwarding-flow/stops/{id}/seal`). On a break seal stop the app SHALL show the seal no(s)
typed at the RTI's seal stops and let the agent answer "Matches", or "Different" with the seal no he sees
(`PUT /api/forwarding-flow/stops/{id}/seal-check`).

#### Scenario: Seal agent types the seal no
- **WHEN** the agent taps "Seal no" on his SEAL stop, types "rmc 12345" and taps Save
- **THEN** the app shows "Seal no saved" and the seal no is kept as "RMC 12345"

#### Scenario: Break-seal agent finds a different seal
- **WHEN** the break-seal agent sees "should be: RMC 12345", taps Different, types "RMC 99" and saves
- **THEN** the app shows "Seal check saved: different" and the FW job page flags the different seal
