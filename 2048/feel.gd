extends RefCounted

## Every number that decides how the game feels. Lengths are pixels of the 1920x1080 table, where 3.64 pixels are 1 mm.

## The tiles start to follow a finger after this distance.
const LEAN_FROM := 4.0
## A swipe counts at this distance.
const SWIPE := 36.0
## The finger must go this many times further along one axis than along the other: within 34 degrees of it.
const STRAIGHT := 1.5
## A touch that has not gone PROGRESS pixels in this many milliseconds is a resting hand, until it lifts.
const RESTING := 600
const PROGRESS := 8.0
## Touches that land within this many milliseconds of each other are one hand or a pinch.
const TOGETHER := 80
## Two fingers that have both gone this far, with no swipe yet, are a pinch.
const PINCH := 10.0
## This many held touches that landed within RESTING are a hand.
const HAND := 3
## The longest press, in milliseconds, that still counts on a button.
const PRESS := 1000
## Milliseconds after Board's menu closes in which a new touch does nothing.
const AFTER_MENU := 300

## Seconds from here on.
const SLIDE := 0.11
## The moment in a slide when tiles visibly meet: the merge, the new tile and the sound belong here.
const CONTACT := 0.07
## A sound starts this much before the contact, because Android plays it later.
const SOUND_LEAD := 0.03
const GROW := 0.13
const POP := 0.16
const POP_SIZE := 0.08
## Two 2048 tiles that vanish swell by this part while they fade, and their points stay for BURST.
const VANISH := 0.25
const VANISH_SIZE := 0.35
const BURST := 1.1
const SPRING_FADE := 0.05
const SPRING_SWING := 0.28
const SPRING_END := 0.35
const COUNT := 0.3
const RESULT_AFTER := 0.5
const RESULT_FADE := 0.25

## When no tile can move, the tiles give way by this part of the finger's distance.
const STIFF := 0.25
const BUMP := 10.0

static func eased(part: float) -> float:
	return 1.0 - pow(1.0 - clampf(part, 0, 1), 3)

static func spring(time: float) -> float:
	return 0.0 if time >= SPRING_END else exp(-time / SPRING_FADE) * cos(time * TAU / SPRING_SWING)
