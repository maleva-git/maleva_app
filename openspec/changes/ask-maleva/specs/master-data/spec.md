## ADDED Requirements

### Requirement: Ask Maleva screen
The app SHALL let the CEO ask a question by typing or with the keyboard microphone, send it to the shared
`POST /api/ask-maleva`, and show what was understood, the day, the answer and its table; it SHALL read the answer aloud
in the answer's language on request.

#### Scenario: A starter question
- **WHEN** the CEO taps "This month which customer give low job?"
- **THEN** the screen shows "I understood: …", "As of …" and the table from the answer

#### Scenario: Read aloud in Tamil
- **WHEN** the answer's language is Tamil and the CEO taps Read aloud
- **THEN** the phone reads it with the ta-IN voice
