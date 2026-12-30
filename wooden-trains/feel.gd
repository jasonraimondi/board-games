extends RefCounted

## Every number that decides how the game feels. Lengths are cells, where one cell is 104 pixels or 29 mm wide on the screen until someone zooms, and times are seconds.

## A new piece must bring the end of the track this much nearer to the finger.
const NEARER := 0.35
## A line that is blocked this far behind the finger looks for another way.
const LEFT_BEHIND := 3.0
## A finger must travel this far before track or a tap is decided.
const START := 0.35
## A finger this near to the place half a cell ahead of an open end goes on from it.
const REACH_END := 2.0
## Once a line has joined other track, only a finger this near to its end takes it up again, not one that goes on around the loop.
const REACH_TAKE_BACK := 2.5
## A finger that lifts this near to an open end closes the gap.
const REACH_CLOSE := 4.0
const CLOSE_PIECES := 8
const CLOSE_TAKE_BACK := 6

## A train that is dropped this near to track lands on it.
const REACH_TRACK := 1.25
const REACH_TRAIN := 0.6
const CRUISE := 2.0
const SPEED_UP := 3.0
const BRAKE := 4.0
## The speed of the bump at the end of the track.
const CREEP := 0.25
const TURN_BACK_AFTER := 1.0
## A train claims the next piece this far before the joint, which must be more than it needs to brake.
const CLAIM_AHEAD := 0.6
## It stops this far before a piece that another train has, and goes back after this time.
const KEEP_OFF := 0.1
const WAIT_FOR_TRAIN := 2.0

## A finger that stays on a piece of track for this many milliseconds, within REST_WIDTH, lifts it.
const HOLD_TIME := 350
## A held piece lands with its middle at most this far from the finger.
const REACH_PLACE := 1.25

## Two fingers are one hand if they land within this many milliseconds and pixels (110 mm) of each other.
const HAND_TIME := 150
const HAND_WIDTH := 400.0
## Three touches are a palm or a sleeve if they land within this many milliseconds and pixels (69 mm) of each other.
const PALM_TIME := 80
const PALM_WIDTH := 250.0
## The floor glides if the side of the screen is this many pixels away, at most this many pixels in a second.
const GLIDE_ZONE := 180.0
const GLIDE_SPEED := 700.0
## The floor waits for a line that is blocked this many cells behind the finger.
const GLIDE_LEAD := 4.0
## A finger rests if it stays within this many pixels for this many milliseconds.
const REST_WIDTH := 15.0
const REST_TIME := 400

## Milliseconds after Board's menu closes in which a new touch does nothing.
const AFTER_MENU := 300
