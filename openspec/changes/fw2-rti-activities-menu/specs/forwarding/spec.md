## ADDED Requirements

### Requirement: RTI Activities in the menu for the forwarding agent extra job
The app SHALL show an "RTI Activities" entry in the side menu to a user who has the FORWARDINGAGENT job and whose main
role is not boarding officer (500), boarding officer admin (600) or forwarding agent (1400), and the entry SHALL open
the RTI Activities page.

#### Scenario: Transport user with the forwarding agent job
- **WHEN** a role 1000 user with the FORWARDINGAGENT job opens the side menu
- **THEN** "RTI Activities" is shown and opens his own RTI stops for today

#### Scenario: Forwarding agent dashboard
- **WHEN** a role 1400 user opens the side menu
- **THEN** no menu entry is shown, because his dashboard already has the RTI Activities tab
