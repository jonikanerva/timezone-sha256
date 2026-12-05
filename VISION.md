# Product Vision

## Vision

The user sees the time in several time zones at a glance. The user answers
the question "What time is it there when it is X here?" with the slider.

## Goal

The user opens the popover from the menu bar and reads the time in each
location. The user moves the slider and reads the time in each location at
that moment.

## Audience and environment

- The owner is the user.
- The app runs on macOS 27 or later. The app runs in the menu bar only.

## Core Principles

- Glance first. All locations are always visible. The popover never scrolls.
- Small scope. Each feature serves the purpose in the Vision section.
- Private. All data stays on the device.

## Product Shape

- The menu bar item is the SF Symbol `timelapse` only. The item shows no
  text.
- A click on the icon opens the popover. The popover shows these parts, top
  to bottom: the slider, the locations, a divider line, the settings
  section.
- A click outside the popover closes the popover. This includes a click on
  the item, elsewhere in the menu bar, or anywhere on the screen.
- The popover never scrolls. The popover grows with the list of locations.
- The slider moves the time between 0 and 24 hours of the current day in
  the user's own time zone. All locations show their time for the slider
  value. On release, the slider returns to the current time.
- A line above the slider shows the name of the user's time zone and the
  slider time.
- Each location row has a rounded pill and the location name to the right
  of the pill. The pill shows a sun or moon symbol and the time.
- A day pill is yellow with dark text. A night pill is dark blue with light
  text.
- A location shows the day pill when its local hour is from 04:00 to 20:59,
  and the night pill at all other hours.
- The list sorts west to east by UTC offset at the displayed instant.
  Locations with the same offset sort by name.
- On hover, a trash symbol shows at the right edge of the row. A click on
  the trash symbol removes the location.
- The search finds time zones in the system time zone list. The user adds a
  location from the search results. The user gives each location a custom
  name.
- A thin grey divider line sits directly above the chevron button, between
  the locations and the settings section. The line is always visible.
- The settings section is collapsed each time the popover opens. A chevron
  button with no visible text opens and closes the section. The section
  contains, top to bottom: the search with its results, the 24-hour switch,
  the open at login switch, and a line with the Quit button at the left and
  the app version text at the right.
- No text field takes focus when the popover opens. The search field takes
  focus when the settings section opens. A close of the section clears the
  search text.
- The default locations are California, New York, Lisbon, Amsterdam,
  Helsinki, Bangkok, and Tokyo.
- Each control has an accessibility label. The keyboard opens and closes
  the popover.

## Non-Goals & Drift Guardrails

- No text in the menu bar.
- No city database. The search uses the system time zone list only.
- No manual order and no drag order of locations.
- No About view, no updater in the app, no analytics, no telemetry.
- No network use.
- A request for one of these items is a scope change. The owner decides.

## Decision Filter

- Does the change help the user read the time in several locations at a
  glance?
- Does the popover still show all locations without scrolling?
- Does the change keep all data on the device and use no network?
- Does the change add a feature that the Product Shape section does not
  state? If yes, the owner decides.

## Success Definition

- The user reads the time in all locations without scrolling.
- The user moves the slider and reads the time in each location at that
  moment. On release, the times return to the current time.
- The list order is west to east at the displayed instant.
- The location list and the 24-hour switch stay the same after the app
  restarts.

## Persistence and Privacy Posture

| Data or capability  | Purpose                   | Storage or recipient              | Retention or expiry       |
| ------------------- | ------------------------- | --------------------------------- | ------------------------- |
| Location list       | Show the chosen locations | Preferences storage on the device | Until the user changes it |
| 24-hour switch      | Choose the time format    | Preferences storage on the device | Until the user changes it |
| Open at login state | Start the app at login    | macOS owns the login item         | Until the user changes it |

- Forbidden data flows: no data leaves the device.
- Telemetry and diagnostics: none.
- Approved deletion policies: removing a location deletes it from the
  stored location list.
