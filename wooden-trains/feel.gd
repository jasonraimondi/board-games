extends RefCounted

## Every number that decides how the game feels. Lengths are cells, where one cell is 104 pixels or 29 mm wide on the screen until someone zooms, and times are seconds.

## A new piece must bring the end of the track this much nearer to the finger.
const NEARER := 0.35
## A piece that takes the place of the last straights must bring it this much nearer, so that the track does not flicker.
const NEARER_TURNED := 0.8
## The course of a finger is measured over this length.
const STRING := 1.0
## A line moves over by one cell once the finger is this far beside it.
const BEND_ASIDE := 1.3
## A line turns if the finger, this far ahead on its course, would be that far beside it.
const CURVE_AHEAD := 2.0
const CURVE_ASIDE := 2.2
## Where track is missing, the game lays a tight curve only if that saves at least this many cells over a way without one.
const TIGHT_SAVES := 2.0
## A line that is blocked this far behind the finger looks for another way.
const LEFT_BEHIND := 2.0
## A road goes on to the next cell once the finger is this far from the middle of the last one. With 0.5, a finger that wobbles between
## two rows would draw steps.
const NEXT_CELL := 0.7
## A fence whose finger lifts at most so many cells before its start, over and across, becomes a ring.
const FENCE_CLOSES := 3
## A finger must travel this far before track or a tap is decided.
const START := 0.35
## A finger this near to the place half a cell ahead of an open end goes on from it.
const REACH_END := 2.0
## Once a line has joined other track, only a finger this near to its end takes it up again, not one that goes on around the loop.
const REACH_TAKE_BACK := 2.5
## A finger that lifts this near to the start of its own line closes the loop. It also joins an open end of other track that lies
## this near ahead of the line.
const REACH_CLOSE := 4.0
## An open end this near to the finger is joined whichever way the line runs, and also by a held piece.
const REACH_JOIN := 2.0
## The middle of these is so much further from their ends than that of a straight.
const REACH_JOIN_MORE := {"castle": 3.5, "bridge": 2.0, "long_bridge": 3.0, "station": 1.0, "crane": 1.0, "shed": 1.0, "wash": 1.0, "chimes": 1.0, "drawbridge": 1.0, "turntable": 1.0, "wide_curve": 1.0}
const CLOSE_PIECES := 8
const CLOSE_TAKE_BACK := 6
## No more track than this is added to close a gap.
const CLOSE_LENGTH := 12.0
## The search for a way gives up after this many tries, so that no frame takes long.
const CLOSE_EFFORT := 300
## The game takes the least new track to close a gap. An end counts as this much further for each cell between it and the finger, and
## each cell of track that is taken back counts a little.
const FAR_END_COST := 6.0
const TAKEN_COST := 0.15
## Track that the game adds goes this many cells around other track rather than across it.
const CROSSING_COST := 3.0

## A train that is dropped this near to track lands on it.
const REACH_TRACK := 1.25
const REACH_TRAIN := 0.6
## And from the middle of a flat wagon to a finger that drops a thing onto it.
const REACH_WAGON := 0.55
## A finger this near to someone in a seat takes that one, also where another car is nearer. It is half the way to the next seat.
const REACH_SEAT := 0.085
const CRUISE := 2.0
## By step of the lever in the menu of a train: stop, slow, normal and fast.
const SPEEDS := [0.0, 1.0, CRUISE, 3.5]
const SPEED_UP := 3.0
const BRAKE := 4.0
## The speed of the bump at the end of the track.
const CREEP := 0.25
const TURN_BACK_AFTER := 1.0
## A train stops this far before a piece that another train has, and goes back after this time.
const KEEP_OFF := 0.17
## The same where two tight curves meet. With less, the corners of two cars touch there.
const KEEP_OFF_TIGHT := 0.19
const WAIT_FOR_TRAIN := 2.0
## A train stands at a station for this time, with its front this far before the end of the platform. With crashes on, the next one stops
## this far behind it.
const STATION_STOP := 4.0
const PLATFORM_END := 0.2
const KEEP_OFF_LINE := 0.3
## A train sleeps in the shed for this time, and no train is faster than this while any part of it is in a wash.
const SHED_SLEEP := 15.0
const WASH_SPEED := 0.8
## A crane takes what is this near to its mast. Its hook comes to a thing and carries it in these times, rises in between, and moves at
## most so many things at one stop. The train leaves so soon after the last one.
const CRANE_REACH := 2.5
const CRANE_COMES := 1.4
const CRANE_CARRIES := 2.2
const CRANE_LIFTS := 0.45
const CRANE_MOST := 4
const CRANE_LEAVES := 0.3
const CRANE_SPEED := 1.5
## It leaves what it put down where it is for this time, and what a finger put down.
const CRANE_RESTS := 30.0
const CRANE_SPARES := 10.0
## A finger takes the hook from this near, and the hook takes a thing this near to it once it has rested for a moment. A train waits at
## most so long for that finger, and after it has gone, the crane waits a little before it works by itself again.
const REACH_HOOK := 0.4
const HOOK_RESTS := 0.25
## How high a hook is that a finger leads, or what hangs there.
const HOOK_UP := 0.4
const CRANE_WAITS := 30.0
const CRANE_IDLES := 5.0
## At a switch that alternates, a train that waits for another one looks again after this time whether it can go on. If the switch is
## free but trains keep coming from beyond it, it goes back after the longer one.
const SWITCH_LOOKS := 0.2
const SWITCH_PATIENCE := 20.0
## It waits there for a train that comes toward it only if that one can be there within this time.
const SWITCH_SEES := 15.0
## It follows another train into a dead end only if that is at least this many cells long and has room for both.
const NEAR_END := 12.0
## It waits longer for a turntable or a drawbridge, so that someone has time to tap it.
const WAIT_AT_GATE := 5.0
## A quarter turn of a turntable, and a drawbridge from closed to open.
const MOVE_TIMES := {"turntable": 1.5, "drawbridge": 1.6}
## A train that falls off the track in a crash rolls over once and jumps this high, and each car ends up to this far askew.
const TUMBLE_TIME := 0.6
const TUMBLE_HOP := 0.8
const TUMBLE_TURN := 0.35
## For each cell in a second above CRUISE, a crash throws the cars this many cells further from the track.
const THROW := 1.2
## It lands within this many cells if there is room that people see, and otherwise wherever there is room.
const REACH_SEEN := 12
## The rescue train comes for a wreck that no finger was near for this time, and a finger is near within so many cells of a car. It looks
## again after RESCUE_LOOKS if there is no free track within RESCUE_REACH cells.
const RESCUE_WAITS := 20.0
const RESCUE_SHY := 1.2
const RESCUE_LOOKS := 2.0
const RESCUE_REACH := 8.0
## It rolls at most this far to the wreck, at this speed, and stops with this much room between them. It stands in its smoke for a
## moment before it rolls.
const RESCUE_ROLL := 3.0
const RESCUE_SPEED := 1.5
const RESCUE_GAP := 0.3
const RESCUE_SMOKE := 0.4
## Its crane puts the first car back in this time. The others hop after it, each so much later than the one before.
const RESCUE_LIFTS := 2.6
const RESCUE_HOPS := 0.5
const RESCUE_NEXT := 0.3
## No train comes onto that track for at least this time after the lift, or one that waits there would crash into the train at once.
const RESCUE_KEEPS := 5.0
## The hook reaches this far from the middle of its wagon.
const RESCUE_ARM := 2.0

## A finger that stays on a piece of track for this many milliseconds, within REST_WIDTH, lifts it.
const HOLD_TIME := 350
## The eraser takes a piece once the finger has stayed on it for this many milliseconds, and the next one in the same place after a longer
## time.
const ERASE_TIME := 300
const ERASE_NEXT_TIME := 1000
## A held piece lands with its middle at most this far from the finger.
const REACH_PLACE := 1.25
## It goes into track if its middle moves at most this far. Curved track, which few pieces fit, sends it on this far.
const REACH_ONTO := 0.9
const REACH_BESIDE_CURVE := 2.1

## Animals and people walk this fast, in steps of this length, and turn by this angle in a second.
const WALK := 0.8
const WALK_STEP := 0.3
const WALK_TURN := 5.0
## One walk leads at least this far, and at most this far from home.
const WALK_LEAST := 0.6
const WALK_HOME := 1.8
## In cells: how far away an open gate is that an animal still finds, and the place on each side of it from where it walks straight
## through. By chance alone hardly anyone would, because nearly all of them need the whole gate.
const GATE_FINDS := 3
const GATE_BEFORE := 0.9
## They rest between two walks for a time between these, and never more than this part of them, and one, walk at a time.
const WALK_SHARE := 0.5
const REST_LEAST := 1.0
const REST_MOST := 6.0
## One that was just put down sets off after a time between these, however many walk. One with no way to go turns by itself.
const REST_NEW_LEAST := 0.2
const REST_NEW_MOST := 0.6
## They stop where a finger is this near, and for this time after it.
const SHY := 1.3
const SHY_TIME := 2.0
## A finger on the floor takes one that is this near.
const REACH_WALKER := 0.6
## Out of the way of new track or a train that falls, they jump this high.
const JUMP_TIME := 0.4
const JUMP_HOP := 0.5
## A boat finds no other water further away than this, in cells, and lies on the floor then.
const JUMP_FAR := 30.0

## The shepherd woofs once after each time between these, in seconds, and stands still for this long before and after it.
const WOOF_LEAST := 31.0
const WOOF_MOST := 59.0
const WOOF_STANDS := 1.0
## The animals that are this near, in cells, then walk this far away, or only aside if there is no room.
const WOOF_NEAR := 4.0
const WOOF_AWAY := 3.0
const WOOF_ASIDE := 1.5

## The shepherd runs this fast to people and dogs that are this near, in cells.
const RUN := 2.0
const VISIT_NEAR := 5.0
## She looks for someone this often, but not so soon after she was put down, after a visit, or after one that was disturbed.
const VISIT_LOOKS := 0.5
const VISIT_FIRST := 1.5
const VISIT_NEXT := 0.8
const VISIT_AGAIN := 2.0
## She visits the same person again after a time between these, and one to whom no way leads is looked at again after this time.
const VISIT_LEAST := 20.0
const VISIT_MOST := 40.0
const VISIT_BLOCKED := 8.0
## Whoever is visited goes on after this time.
const VISIT_WAITS := 0.5
## People this near to a station go to it, at this pace, and wait there for so many seconds.
const RIDER_NEAR := 9.0
const RIDER_PACE := 1.2
const RIDER_WAITS := 60.0
## The seconds between two looks for someone who likes to ride, and after a ride until the same one does again.
const RIDER_LOOKS := 0.5
const RIDER_LEAST := 20.0
const RIDER_MOST := 40.0
## At a platform, one gets off or on after the other.
const RIDER_NEXT := 0.35
## On an open wagon, from the door to a seat or back. Nobody begins to get on or off once less than RIDER_LAST is left of the stop, which is
## enough for the hop, this way and the door.
const RIDER_WALKS := 0.3
const RIDER_LAST := 0.95
## Over the seats between, in cells.
const WALK_HOP := 0.2
## The seconds in which a door opens or shuts, and for which it stays open after the last person.
const DOOR_TIME := 0.25
const DOOR_STAYS := 0.6
## So many cells of a way are tried in each frame.
const RIDER_CELLS := 3
## She plays with a dog for the first time after a time between the first two, and again after one between the others.
const PLAY_FIRST_LEAST := 8.0
const PLAY_FIRST_MOST := 25.0
const PLAY_LEAST := 45.0
const PLAY_MOST := 90.0
## She stretches down in BOW_TIME and gets up after BOW_LASTS. Her body leans by BOW, and the heart is there for this long.
const BOW_TIME := 0.35
const BOW_LASTS := 3.2
const BOW := 0.65
const HEART_TIME := 2.6

## The search for a way tries so many cells in each frame, and none further away than WAY_FAR. Each part of a way is at most WAY_STRAIGHT
## long. Someone who stands in the way counts as much as a way around of this length.
const WAY_CELLS := 3
const WAY_FAR := 24.0
const WAY_STRAIGHT := 2.6
const WAY_AROUND := 4.0
## The largest field whose open gate calls the shepherd, in cells, how near to it the sheep must be, and how many she brings at once. More
## would stand in each other's way.
const FIELD_MOST := 150
const HERD_NEAR := 16.0
const HERD_MOST := 8
## She looks for sheep so long after a gate has opened, then this often, and again so long after a herd.
const HERD_FIRST := 1.0
const HERD_LOOKS := 0.5
const HERD_NEXT := 3.0
## If not all ways are found in this time, she begins with the sheep that have one.
const HERD_ASKS := 3.0
## She has this long to run behind them, and the sheep this long to walk in.
const HERD_RUNS := 12.0
const HERD_TIME := 60.0
## The first sheep sets off so long after the woof, and each after the one before it.
const HERD_STARTS := 0.3
const HERD_APART := 1.1
const HERD_PACE := 1.1
## One that cannot go on tries it again after this time. After so many tries in a row it is left alone for HERD_BLOCKED, like one that has
## no way at all.
const HERD_RETRY := 0.4
const HERD_TRIES := 35
const HERD_BLOCKED := 12.0
## She follows this far behind the last sheep, and stays so far before the gate. She looks this often where to go, among so many of the
## last places of that sheep.
const HERD_BEHIND := 1.1
const HERD_BEFORE_GATE := 1.4
const HERD_FOLLOW_PACE := 1.54
const HERD_FOLLOWS := 0.25
const HERD_TRAIL := 16
const HERD_PRAISES := 2.5

## A farmer feeds animals that are this near. He looks for them this often, and rests after a meal for a time between the last two.
const FEED_NEAR := 6.0
const FEED_LOOKS := 0.5
const FEED_LEAST := 8.0
const FEED_MOST := 16.0
## He gives up if he is not there after this time. He throws the corn this far, in cells, with room for a cow before him.
const FEED_WALKS := 15.0
const THROW_LEAST := 1.5
const THROW_MOST := 3.0
## Nobody eats or throws this near to an open gate.
const FEED_FROM_GATE := 1.8
## It flies for this time and lies in a circle with this radius, and no other corn is as near as CORN_APART.
const CORN_FLIES := 0.6
const CORN_WIDTH := 0.5
const CORN_APART := 3.0
## Animals that are this near run to it, and stand this far from its middle, so that four of the largest have room side by side.
const CORN_CALLS := 6.0
const CORN_PACE := 1.2
const CORN_AROUND := 0.72
## One that cannot go on tries it again after this time, and so many times.
const CORN_RETRY := 0.3
const CORN_TRIES := 24
## An animal is full after EAT_TIME and hungry again after a time between the last two. A meal ends after MEAL_TIME at the latest.
const EAT_TIME := 4.0
const MEAL_TIME := 20.0
const HUNGRY_LEAST := 40.0
const HUNGRY_MOST := 70.0
const SMALL_HEART_TIME := 2.0
## An animal that eats leans down by this angle, and nods by a part of it.
const NOD := 0.16

## Cars on a road drive this fast, and keep this far apart. With much less, two would touch in a right turn.
const CAR_SPEED := 1.2
const CAR_SPEED_UP := 2.5
const CAR_BRAKE := 4.0
const CAR_GAP := 0.16
## At a junction or a crossing that is not free, they look again after about this time, and turn round after a time between these.
const CAR_LOOKS := 0.15
const CAR_PATIENCE_LEAST := 8.0
const CAR_PATIENCE_MOST := 12.0
## A car goes over track only if it is gone this long before the next train, and looks for trains that come within that time.
const CAR_AHEAD := 0.8
const TRAIN_IN_SIGHT := 8.0
## On track, where only new track below it can make it stop, it soon turns round if it cannot go on.
const PATIENCE_ON_TRACK := 1.0
## Another car stands beside roads that have more than this many for each cell. With one for each, cars block each other for good.
const CARS_PER_CELL := 0.6
## On a road, an animal rests no longer than this, in seconds, and jumps aside if it has not come away after so many.
const ROAD_REST := 1.0
const ROAD_TIME := 5.0
## A finger on a road takes a car or an animal that is this near.
const REACH_CAR := 0.45

## What a boat does at a bridge. Low track or a straight road over water opens by itself for a boat, or the boat turns round there.
const LOW_BRIDGES_OPEN := true
## A boat waits before a closed drawbridge, or passes at any time.
const DRAWBRIDGE_STOPS_BOATS := true
## Boats sail this fast, and through a bridge faster. If a train or a car comes sooner than expected, they hurry.
const BOAT_SPEED := 0.7
const BOAT_PASSES := 1.3
const BOAT_HURRIES := 4.0
const BOAT_SPEED_UP := 1.2
const BOAT_BRAKE := 0.8
const BOAT_HURRY_UP := 14.0
## In radians in a second.
const BOAT_TURN := 2.2
## In the rounded corner of a lake or a river, a boat lies this much further from the shore around it, along x and y.
const BERTH_ASIDE := 0.146
## One that cannot go on looks again after about this time. After a time between these it turns round, sooner before another boat than
## before a bridge.
const BOAT_LOOKS := 0.3
const BOAT_PATIENCE_LEAST := 8.0
const BOAT_PATIENCE_MOST := 12.0
const BOAT_MEETS_LEAST := 1.0
const BOAT_MEETS_MOST := 3.0
## On open water it waits only this long for a bridge beside it, and tries one with this chance when it comes by.
const BOAT_TRIES := 2.5
const BOAT_BRIDGE_CHANCE := 0.4
## Another boat lies beside water that has more than this many for each cell.
const BOATS_PER_CELL := 0.3
const REACH_BOAT := 0.5
## A low bridge opens and closes in these times. It is closed this long before the next train or car.
const BRIDGE_OPENS := 0.5
const BRIDGE_CLOSES := 0.35
const BRIDGE_AHEAD := 0.5
## It does not open if a train that stands, or turns back, could be there within this time.
const BRIDGE_ALARM := 1.4
## If one comes sooner than that, as when someone drops a train right before the bridge, the boat jumps aside this long before it.
const BRIDGE_JUMP := 0.4

## The sails of a windmill go round once in this time.
const SAILS_TIME := 7.0

## An engine gives a puff of smoke each time it has gone this far, and a house one in this time. The sizes are half of their width.
const PUFF_STEP := 0.5
const PUFF_SIZE := 0.17
const DIESEL_PUFF_SIZE := 0.08
const CLOUD_SIZE := 0.24
const CHIMNEY_TIME := 0.8
const CHIMNEY_SIZE := 0.13
## The lamps of a level crossing blink if a train will be there within this time, looked up this often.
const CROSSING_AHEAD := 2.5
const CROSSING_LOOKS := 0.2
## How long a gate takes to open or to shut, and how near a car on its road is for which it opens, in cells.
const GATE_TIME := 0.5
const GATE_SEES := 1.5
## A shutter of a shed goes up or down in this time, and its chimney smokes this often while a train sleeps in it. A train sparkles for a
## while after it has slept, and each car of it after it was washed. The brushes of a wash go round in this time.
const SHUTTER_TIME := 0.35
const NAP_PUFF_TIME := 1.6
const SHINE_TIME := 3.0
const BRUSH_TIME := 0.9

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

## A train that someone follows is seen this much closer than before, and is in the middle after this many seconds.
const FOLLOW_CLOSER := 1.3
const FOLLOW_TIME := 0.9
## The floor moves to the shepherd in this time, when someone asks for a second one.
const SEEK_TIME := 0.9
## While the floor follows a train, a hand pinches once its fingers part or close by this many pixels (11 mm). It slides the floor,
## which ends the following, only if its middle goes this far (22 mm) before that.
const PINCH_WIDTH := 40.0
const SLIDE_WIDTH := 80.0

## A drawer is out or in after this time. It closes by itself after so many milliseconds in which nobody touched it or held a toy from it.
const DRAWER_TIME := 0.2
const DRAWER_STAYS := 20000
## Milliseconds after Board's menu closes in which a new touch does nothing.
const AFTER_MENU := 300

## The same sound begins at most once in this time. It is at its softest, in dB, right after that, and at its full level after a calm.
const SOUND_GAP := 0.1
const SOUND_CALM := 0.5
const SOUND_SOFTEST := -9.0
## By color, the pitch of the horn and the bell of a train, in half tones from that of the file. The steps are those of a
## scale, so several at once and one after the other sound like music.
const HORN_PITCHES := [-5, -3, -1, 0, 2, 4, 6, 7]
## By step of the lever, the pitch of the rolling.
const ROLL_PITCHES := [1.0, 0.8, 1.0, 1.3]
## The level of the rolling of one train. Eight different ones at this level add up to one at the full level.
const ROLL_LEVEL := 0.35
## The rolling of the next color begins this many seconds later in the file. If trains that start together began at the same place, they
## would add up to one loud train.
const ROLL_APART := 0.56
## The rolling of a train swells and fades in this time, and a sound that is heard for longer moves at most across the screen in it.
const HEARD_MOVES := 0.3
## While the camera follows a train, the others roll at this part of their level.
const NOT_FOLLOWED := 0.5
## At the left edge of the screen, the left speaker has 1 + SIDE parts of a sound and the right one 1 - SIDE.
const SIDE := 0.5
## A sound this many pixels outside the screen is half as loud as at its edge.
const HALF_AWAY := 600.0

## Each wagon rings a bar of the musical track this much softer than the engine and a finger.
const CHIME_WAGON := 0.5
## A finger plays within this distance of the middle of the track, and only if it moves by more than the second one, or one that rests
## between two bars would ring them again and again.
const CHIME_WIDE := 0.55
const CHIME_STEP := 0.1
## A bar that rang moves down by CHIME_DIP and swings, and a note rises from it by CHIME_RISE in this time.
const CHIME_DIP := 0.035
const CHIME_RISE := 0.75
const CHIME_TIME := 0.9

## A finger that lets a ball go faster than this, in cells in a second, throws it, and the ball is never faster than the second one. The
## speed is that of about the last BALL_LAG seconds.
const BALL_THROW := 2.0
const BALL_FASTEST := 6.5
const BALL_LAG := 0.04
## A finger that moves by no more than BALL_STILL cells stands still, and after BALL_RESTS seconds of that it throws nothing. Until then it
## throws if it came at BALL_THROW_LATE. With less, a hand that slows down to put the ball down would throw it.
const BALL_STILL := 0.005
const BALL_RESTS := 0.09
const BALL_THROW_LATE := 3.0
## The ball loses BALL_SLOWS of its speed in a second, and keeps BALL_KEEPS of it when it bounces. An animal pushes it aside at BALL_PUSHED.
const BALL_SLOWS := 2.2
const BALL_KEEPS := 0.7
const BALL_PUSHED := 1.2
## Cars see so many seconds ahead where it rolls.
const BALL_SEEN := 0.5
## A dog holds the ball by its edge, this part of its width before the mouth.
const BALL_IN_MOUTH := 0.3
## A dog takes a ball, or puts it down, that is at most FETCH_REACH away, looks at it for FETCH_TAKES seconds before, and bows for
## FETCH_PRAISED. It gives up after FETCH_TIME, and one that has found no way does not look again before FETCH_BLOCKED.
const FETCH_REACH := 1.05
const FETCH_TAKES := 0.25
const FETCH_PRAISED := 2.0
const FETCH_TIME := 25.0
const FETCH_BLOCKED := 12.0
## The birds of a birdhouse. They live within BIRD_ROAMS cells of it, and peck on the floor within BIRD_PECKS_AWAY. That is the part of
## their places given by BIRD_PECKS. Each place has BIRDS_APART cells around it to itself.
const BIRDS := 6
const BIRD_ROAMS := 5.0
const BIRD_PECKS := 0.4
const BIRD_PECKS_AWAY := 3.5
const BIRDS_APART := 0.25
## A bird flies up from a finger, a moving train or a walking dog that is this near, and on the floor from anybody else who is BIRD_GIVES_WAY
## away. It hears a horn from BIRD_HEARS cells, goes BIRD_AWAY cells to the other side, and stays within BIRD_CIRCLES while it looks for a place.
const BIRD_SHY := 1.2
const BIRD_GIVES_WAY := 0.7
const BIRD_HEARS := 4.5
const BIRD_AWAY := 2.0
const BIRD_CIRCLES := 2.0
## Above the crane, which is the tallest toy but for the castle, and over that above its flags. Both are below the bins.
const BIRD_HEIGHT := 2.0
const BIRD_OVER_CASTLE := 3.7
## It climbs to that between so many cells from the middle of a castle.
const BIRD_CLIMBS_FROM := 5.0
const BIRD_CLIMBS_TO := 2.6
## In seconds: every flight takes BIRD_SETS_OUT and its way at BIRD_SPEED cells per second. It rises and comes down in BIRD_RISES, and
## looks for its next place BIRD_LOOKS before it is at one in the air.
const BIRD_SETS_OUT := 0.9
const BIRD_SPEED := 5.0
const BIRD_RISES := 0.45
const BIRD_LOOKS := 0.35
const BIRD_TURN := 9.0
## It sits for this long, and below a control no longer than BIRD_HIDDEN.
const BIRD_RESTS_LEAST := 6.0
const BIRD_RESTS_MOST := 30.0
const BIRD_HIDDEN := 3.0
## Each looks around in one of so many frames. In a frame so many look for a new place, each at so many on the floor.
const BIRD_TURNS := 6
const BIRD_SEARCHES := 2
const BIRD_TRIES := 6
## Birds come from and go to a place so far outside the picture, or BIRD_FAR cells away if there is none.
const BIRD_OUTSIDE := 3.2
const BIRD_FAR := 12.0

## A merry-go-round on which somebody rides turns by this angle in a second, and a tap adds CAROUSEL_PUSH. It never turns faster than
## CAROUSEL_FASTEST by itself, and its speed changes by CAROUSEL_SLOWS in a second. Nobody gets on or off above CAROUSEL_CALM.
const CAROUSEL_SPEED := 0.9
const CAROUSEL_PUSH := 3.0
const CAROUSEL_FASTEST := 9.0
const CAROUSEL_SLOWS := 1.1
const CAROUSEL_CALM := 1.5
## The ponies go up and down by this much.
const CAROUSEL_RISE := 0.08
## People this near come to it. They hop on from this far beside it, give up after CAROUSEL_WALKS, and try again after CAROUSEL_BLOCKED.
const CAROUSEL_NEAR := 8.0
const CAROUSEL_REACH := 0.6
const CAROUSEL_WALKS := 30.0
const CAROUSEL_BLOCKED := 8.0
## A ride lasts for a time between these.
const CAROUSEL_RIDE_LEAST := 14.0
const CAROUSEL_RIDE_MOST := 24.0

static func reach_join(kind: String) -> float:
	return REACH_JOIN + REACH_JOIN_MORE.get(kind, 0.0)