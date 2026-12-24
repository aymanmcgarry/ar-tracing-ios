# What happens when something gets in the way

Nothing someone made may be lost. Each case has an automatic test where a simulator can show it. The rest is tried on a real iPhone before release.

| What happens | What the app does | Checked by |
|---|---|---|
| No internet | Everything works except buying. The paid screen says the App Store can't be reached and offers Try again | `testPayingTheHardWay`, `testWithoutTheAppStoreBuyersStayOpenAndOthersCanTryAgain` |
| A call comes in, or another app takes over | The drawing is saved, the time-lapse is closed cleanly. Coming back, the app checks whether the phone moved | `testNothingIsLostWhenTheAppIsClosed`, a real call on a real iPhone |
| The app is closed halfway | The drawing waits under Keep going, in the same place and size | `testClosedHalfway` |
| The camera is refused, or switched off later | The page The camera is off, with a way to Settings. The picture waits | `testWithoutTheCamera` |
| Saving to Photos is refused | It says so, and Share still works | `testSavingRefused` |
| The phone is full | It says so. A time-lapse stops, drawing goes on | `testAPhoneWithNoRoomSaysSo` |
| A saved drawing is damaged | The others still open | `testADamagedDrawingDoesNotTakeTheOthersWithIt` |
| An update changes how drawings are saved | Each one carries a version number, and the oldest still opens | `testSavedDrawingsCarryAVersionNumber`, `testADrawingFromVersionOneStillOpens` |
| The plan ends in the middle of a drawing | The drawing can be finished, saved and shared | `testAStartedDrawingCanBeFinishedWithoutThePlan` |
| The phone gets warm, or Low Power Mode is on | The camera shows 15 pictures a second instead of 30, and Lift to look checks for the hand half as often. The time-lapse goes by the clock, so it stays right | `testTheCameraTakesItEasyOnAWarmOrTiredPhone`, an hour of drawing on a real iPhone |

People own what they make: Save and Share are free for every drawing and time-lapse, and every unfinished drawing can be removed in the app.
