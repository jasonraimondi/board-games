extends RefCounted

## Every number that decides how the game feels. Lengths are cells, where one cell is 104 pixels or 29 mm wide on the screen, and times are seconds.

## A new piece must bring the end of the track this much nearer to the finger.
const NEARER := 0.35
## A finger must travel this far before track or a tap is decided.
const START := 0.35
## A finger this near to an open end goes on from it.
const REACH_END := 1.0
## A finger that lifts this near to an open end closes the gap.
const REACH_CLOSE := 3.0
const CLOSE_PIECES := 8
const CLOSE_TAKE_BACK := 4

## A train that is dropped this near to track lands on it.
const REACH_TRACK := 1.25
const REACH_TRAIN := 0.6
const CRUISE := 2.0
const SPEED_UP := 3.0
const BRAKE := 4.0
## The speed of the bump at the end of the track.
const CREEP := 0.25
const TURN_BACK_AFTER := 1.0

## Milliseconds after Board's menu closes in which a new touch does nothing.
const AFTER_MENU := 300
