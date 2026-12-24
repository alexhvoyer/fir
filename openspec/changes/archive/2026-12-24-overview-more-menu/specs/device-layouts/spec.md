## MODIFIED Requirements

### Requirement: Side column beside a camera column
When the screen has a camera column down one side only, as on both of the iPhone Duo's screens, Fir SHALL put its buttons in that column, level with the bar: + and Tabs on a page, and Settings, More (when its menu has items) and + in the tab overview, in that order. This SHALL apply on the Duo's inner screen in landscape too, so the buttons stay put when the device opens. An iPhone on its side, inset on both sides, SHALL NOT count as having a side column. Both of the tab overview's column buttons MUST respond to taps.

Rejected: Safari's layout on the Duo (a top bar with the page under the column), because the buttons jumped from the column to the top when the phone opened. The HIG asks for controls to stay on the side on the inner display in landscape. Do not bring the top bar back on the Duo.

#### Scenario: Duo outer screen
- **WHEN** Fir shows a page on the Duo's outer screen
- **THEN** + and Tabs sit in the camera column, and the address bar has no tabs button

#### Scenario: Duo inner screen in landscape
- **WHEN** the Duo is open and on its side
- **THEN** the buttons stay in the camera column and the bar does not move to the top

#### Scenario: iPhone on its side
- **WHEN** an iPhone with insets on both sides is turned on its side
- **THEN** the bar moves to the top with the tab strip, and no side column is used

### Requirement: Tab overview settings on an iPhone on its side
On an iPhone, upright and on its side, the tab overview SHALL put Settings (and More) at the left of the bottom bar, and the settings sheet SHALL zoom out of that button and back into it.

#### Scenario: Opening Settings from the landscape overview
- **WHEN** the user taps Settings in the tab overview on an iPhone on its side
- **THEN** the button sits at the left of the bottom bar and the sheet zooms out of it, instead of sliding down
