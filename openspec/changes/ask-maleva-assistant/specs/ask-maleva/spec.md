## ADDED Requirements

### Requirement: Live steps on the Ask Maleva screen
The app SHALL read the shared `POST /api/ask-maleva/assistant` stream, show each step as it arrives and then the checked
answer, and SHALL fall back to the plain JSON answer when streaming does not work.

#### Scenario: Steps appear while it works
- **WHEN** the CEO asks an open question on the phone
- **THEN** the answer card shows the steps one by one, then the answer and table

#### Scenario: Stream blocked on the network
- **WHEN** no event arrives within 10 seconds
- **THEN** the app asks again with `Accept: application/json` and shows the answer without live steps

#### Scenario: Read aloud
- **WHEN** the CEO presses Read aloud on an assistant answer
- **THEN** only the answer is read, not the steps
