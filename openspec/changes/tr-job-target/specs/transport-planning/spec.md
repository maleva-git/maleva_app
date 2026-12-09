## ADDED Requirements

### Requirement: TR job target screen
The app SHALL show the shared `GET /api/tr-job-targets` answer for one week (Monday to Sunday): today, this week,
this month and this year against their targets with what is still needed per day, the last weeks, and one row per
day; SHALL list the TR jobs of a tapped day from `GET /api/tr-job-targets/jobs`; and SHALL open this screen from the
CEO Quick Access "TR Job Target" button. The screen SHALL NOT change a target, a plan or a job.

#### Scenario: This week
- **WHEN** the screen opens on Thursday 12 Nov 2026
- **THEN** it asks for 9 Nov to 15 Nov and shows the week card's "still needed · a day for N days" line

#### Scenario: The week before
- **WHEN** the user taps the week-before arrow
- **THEN** it asks for 2 Nov to 8 Nov and offers "This week"

#### Scenario: Jobs of a day
- **WHEN** the user taps a day row
- **THEN** the TR jobs counted on that day are listed with their truck and plan number
