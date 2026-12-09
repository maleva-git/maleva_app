## ADDED Requirements

### Requirement: Ring before the vessel berths
The system SHALL ring, 30 minutes before the ETB of an open job leg (loading or off), the phones of the port's boarding
officers, each job's CS person, their team leaders and the company's Super Admins, and SHALL NOT ring the CEO.

#### Scenario: Two loading jobs by two people
- **WHEN** CMA CGM PETRA has ETB 10:30 at WESTPORT on job MY001 (created by Shalini) and MY002 (created by Ravi), and it
  is 10:00
- **THEN** one alarm rings for the WESTPORT boarding officers, Shalini, Ravi, their team leaders and the Super Admins
  (not the CEO), showing "ETB 24/11 10:30 at WESTPORT", "MY001 · Loading · Shalini", "MY002 · Loading · Ravi"

#### Scenario: I got it
- **WHEN** a person presses I got it
- **THEN** the time is saved and shown with a tick on the ring screen; the alarm rings only once for everyone
  (owner 2026-11-24), so there is no repeat to stop

#### Scenario: ETB changed
- **WHEN** the job's ETB changes after it rang
- **THEN** it rings again 30 minutes before the new ETB
