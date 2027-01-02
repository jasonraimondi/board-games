# Wooden Trains

A wooden train set for the whole family, on Board. Pick the track piece and draw track with a finger, take a train out of a drawer at either side, put it on the track and tap it: it drives. Draw roads in the same way, and cars, trucks, a fire engine, a school bus and more drive on them. Draw rivers and lakes, and five kinds of boats sail on them. Trains stop at the stations, where people get on and off, and carry animals and other toys on flat wagons. The engine with the smoke stack brings a red open wagon, where people sit in the open air. There are no turns, no goals and no winner, and everybody builds at once. The table is still there after a restart. In progress.

[![A wooden floor with a loop of track, a station, a tunnel, a bridge and three trains. At each end is a chest with two open drawers full of toys, and below are the buttons of the trains.](../docs/screenshots/wooden-trains/2026-12-31-24-four-drawers-open.webp)](../docs/screenshots/wooden-trains/2026-12-31-24-four-drawers-open.webp)

<p>
  <a href="../docs/screenshots/wooden-trains/2026-12-31-10-toys-in-scale.webp"><img src="../docs/screenshots/wooden-trains/2026-12-31-10-toys-in-scale.webp" width="49%" alt="Closer up: a red train on a level crossing, a blue one at the station, cars, houses, people and farm animals."></a>
  <a href="../docs/screenshots/wooden-trains/2026-12-31-04-waiting-for-the-train.webp"><img src="../docs/screenshots/wooden-trains/2026-12-31-04-waiting-for-the-train.webp" width="49%" alt="A net of roads. A car waits before the track until the red train has gone."></a>
</p>

[More pictures, and how the game grew](../docs/screenshots/README.md#wooden-trains)

It is a Godot game in GDScript alone, for fingers only.

To end the game, touch Board's settings button at the top right, then Quit. Only if that menu is not ready 5 seconds after the start, an Exit button is at the lower right until it is.

## The chests of drawers

Both short sides of the table have the same controls. At the top is a rack with the tools: a piece of track, a piece of road, a pool of water, a piece of fence and the eraser. Below it is a chest with six painted drawers: yellow has curves, switches, the train wash and the musical track, red has bridges, the station, the crane, the engine shed and other large track pieces, green has plants, buildings, the gate, the ball, the birdhouse and the merry-go-round, pink has animals and people, blue has all seven engines, and purple has the eight vehicles for roads and the five boats.

- A tap on a front opens its drawer, and another tap closes it. An open drawer shows all its toys at once. A finger that leaves the place of a toy takes it out, and a tap takes nothing.
- A drawer that opens, and a toy that a finger takes out of one, put the picked track, road, water or fence piece away. Closing a drawer changes nothing about it, and the piece can be picked again while drawers are open.
- Two drawers can be open at each side, the first one in the lower place. A third one takes the place of the one that nobody has touched for longer.
- A drawer closes by itself after 20 seconds without a touch. While a finger is in it or holds a toy from it, it stays open, whatever else is tapped.
- What lies on the table below a drawer stays there, and no finger on the drawer reaches it. A toy that is let go over a rack, a chest or a drawer, open or closed, is put away.

On a shelf in the middle of the lower side lie a button that shows all track, a button for every train on the track, and the arrow that takes back, which is pale while there is nothing to take back. The menu of a train takes the place of the train buttons.

`drawers.gd` has the lists of the tools, the drawers and their toys, and every place follows from these lists. `cabinet.gd` draws them: once on a sheet, and again only if something on it changes, so an open drawer costs no more than one rectangle. The shelf is in `follow.gd`, and the times are in `feel.gd`.

## The track piece

A tap on the piece of track in either rack picks it, and the next tap puts it away. So does a drawer that opens, at either side, a toy that a finger takes out of an open one, and the eraser when it leaves its rack. Board cannot tell whose finger it is, so the pick is for the whole table: the piece lies on yellow in both racks, and the edge of the table has the color of the tool. After a start no track is picked. An empty table says in large words what to do first.

| A finger that | with the track piece | without it, as at the start |
|---|---|---|
| drags on bare floor | draws track | slides the floor, if no other finger is on the floor or in a drawer |
| drags something loose: a train, an animal, a person, scenery, or a piece that is joined to nothing | moves a train at once, and the rest after a hold | moves it at once |
| drags joined track | draws on from an end of the line | does nothing |
| rests on joined track | lifts the piece, a [musical track](#musical-track) only when it is then pulled across the bars | the same |
| taps | starts a train, sets a switch, moves a turntable or a drawbridge, turns any other loose piece | the same |

Two fingers slide and zoom the floor in both cases. A line that someone draws goes on until the finger lifts, also when another person puts the piece away or opens a drawer. Only the next finger draws nothing. What a finger does is in `main.gd` and `hands.gd`.

## Roads and cars

The road piece lies below the track piece in both racks. It is picked and put away like the track piece, also by a drawer that opens, and only one of them is picked at a time. While it is picked, a finger draws roads. Corners and junctions form by themselves where a finger joins roads. Two roads side by side stay apart, and the end of a road joins the one it points at. The finger that goes back takes the road up again. The eraser takes one cell at a time, and a road cannot be lifted. A road passes below bridges, but has none of its own.

**A toy car drives by itself on a road**, on the right, as large as beside it. The side of the road where it is dropped decides which way it goes first. At a junction it picks a way by chance, and at the end of a road it turns round. A rest or a drag lifts it at any time; a tap does nothing, and it waits below a finger or an eraser. A road that is drawn below a standing car makes it drive, and a car whose road is erased stands beside it. The roads that belong together take at most 0.6 cars for each cell, since with more the cars would block each other; the next one stands beside them.

**The yellow truck does all that a car does.** It is as long as a car, so cars and trucks share the lanes, and wherever this text says "car" about a road, it means all that drives there. The barrels and the crate belong to it: nothing can be put on its bed.

**So do the fire engine, the ambulance, the police car, the school bus, the garbage truck and the tractor.** All are as long as a car or a little shorter. The large rear wheels of the tractor turn slower than its front ones, so that both roll. Each comes from the purple drawer and stays what it is, in a hand, on a road, beside it and in a file. `Scenery.DRIVERS` lists all that drives on a road, and `vehicles.gd` draws these six.

- A car goes into a junction only if no other car is in it and there is room behind it. One that cannot go on for 8 to 12 seconds turns round.
- **Level crossing:** a road across straight track, or straight track across a straight road, makes one by itself. The road crossing piece from the red drawer joins a road that goes through it. A car drives over only if it is gone 0.8 seconds before the next train, and never stops on the track. If someone holds a car there, or lays track below one, the train waits as before a gate, also with crashes on.
- Cars stop before animals and people. These cross a road only where every car can still stop, and do not rest on it. One that is put on a road walks off it, and jumps aside if it has not found a way after five seconds.

`paving.gd` draws roads, `lanes.gd` has the lanes, `cars.gd` drives, and the numbers are in `feel.gd`. A road is a piece `street` with its arms in `way`; the kind `road` is the crossing piece.

## Water and boats

The water piece lies below the road piece in both racks. It is picked and put away like the track piece and the road piece, also by a drawer that opens, and only one of the three is picked at a time. While it is picked, a finger draws a river, and rows of water side by side join to a lake with round corners. Water goes on behind a house or a tree in its way. Track and roads go over it; buildings, turntables, animals and people stay out, but a duck swims. The eraser takes water away cell by cell, after what lies on it.

**A boat sails by itself on water.** It comes from the purple drawer, and needs no tap. A rest or a drag lifts it at any time, and it waits below a finger or an eraser. Beside water it lies on the floor, and sails off when water comes below it. About every third cell of joined water has room for a boat; the next one lies on the floor beside it. Two that meet in a narrow river turn round, and all of them keep off ducks. If the water below a boat goes, or track or a road comes over it, it hops to the nearest water, or lies on the floor if there is none within 30 cells.

| Over the water | What a boat does |
|---|---|
| Bridge and long bridge | It sails below the deck at any time. Below a long one it goes only straight across, between the wooden posts. Where a shore leaves no room for that, it keeps out, and hops aside if the bridge is laid over it |
| Drawbridge | It passes only while someone has opened it, and nobody can close it on a boat |
| Straight track, a straight road, or up to six of them side by side | They swing up for it, when no train and no car is near, and close again before one comes |
| Curves, switches, crossings, and corners and junctions of roads | It turns round |

**Trains and cars always go first.** They know nothing of a bridge that swings up, so it never holds or stops one. A boat sets out only if it will be through before the next train or car, also if someone starts, turns or speeds up what stands near. If a train comes sooner even so, as when someone drops it right before the bridge, the boat hurries, or hops aside, and the bridge shuts.

**There are five boats:** the red one with a small sail, a tugboat, a sailboat, a ferry with cars on its deck, and a fishing boat. All sail alike and take the same room, and each stays what it is. The mast of the sailboat is the highest, and goes below a high bridge. What is on a deck belongs to the boat: nothing can be put there. `Scenery.BOATS` lists them, and `vehicles.gd` draws the newer four.

`flooding.gd` draws water, `boats.gd` sails, and `bridges.gd` knows when the next train or car can be on a bridge. Both choices about bridges, `LOW_BRIDGES_OPEN` and `DRAWBRIDGE_STOPS_BOATS`, are in `feel.gd` with the other numbers. The table is saved with the place of each boat; one that was below a bridge comes back beside it.

## Fences and gates

The fence piece lies below the water piece in both racks. It is picked and put away like the other three, and only one of the four is picked at a time. While it is picked, a finger draws a fence.

- **Drawing.** A fence lies through the middle of its cells, like a road. Corners, joints and ends form by themselves. A finger that lifts close to where it began closes the ring. Two fences side by side stay apart, and the finger that goes back takes the fence up again. A fence stops at a building, a pond, a station, a crane, an engine shed and a train wash, and goes on behind it. A tap with the piece puts down nothing.
- **Houses, barns, windmills and the platform of a station** join a fence that ends at their wall: its rails reach to the wall, and no gap is left. If the building goes, the fence stays.
- **A gate** comes from the green drawer. Let go on or near a fence, it takes the place of one straight piece. A tap opens it, and another tap shuts it. It stays as it is until someone taps it. A rest lifts a gate, which leaves a gap, and a gate that is dropped there joins both sides again. A fence cannot be lifted. The eraser takes one cell of it at a time.
- **Roads and track** go straight through a fence. The fence makes a gate there by itself, which opens before a car or a train, also the rescue train, and shuts behind it. Cars and trains never wait for it. Over a fence below a bridge nothing changes.
- **Animals and people** do not cross a fence, and a shut gate holds them. They walk through an open gate by themselves. One that stands where somebody draws a fence steps aside. If a fence comes between one and its home, its home is now on its side.
- The crane leaves fences and gates where they are, and puts nothing down on them.

`fencing.gd` draws fences, `gates.gd` opens and shuts gates, and the numbers are in `feel.gd`. A fence is a piece `fence` with its arms in `way`, as a road has them, and a gate is a piece `gate` whose `way` is 1 while it is open. A straight fence is saved without arms, as by older games, so their tables open as before.

## Pieces

The drawers hold all pieces that a finger does not draw. A piece can also be put away by hand: hold it until it lifts and drag it back to any drawer, or throw it away.

**To throw something away**, drag it to one of the two trash bins. They come up beside the two chests, below the drawers, as soon as somebody holds something: a piece, an animal, a car, a boat or a whole train. They stay as long as any hand holds something. When the finger is above a bin, its floor turns yellow, the toy hangs in the bucket, and nothing of it is shown on the table; a finger that lifts then throws it away. Only the finger counts, not the place where a long bridge would lie. The arrow on the shelf brings a piece back that came from the table, like an erased one, but not a train or a toy that was new from a drawer.

- A tap brings up no bin. A finger that rests on a loose piece for 0.35 seconds lifts it, and then they come.
- Both have room beside the menu of a train, Exit and open drawers, and they also come while the eye hides all else.
- No bin comes up below a finger that lifts a toy in that corner, or the toy would be gone when the finger lifts. It comes once the finger has left the corner.

The code is in `bins.gd`.

**To take a piece away**, drag the eraser out of a rack onto the table. The piece right below the finger becomes pale and goes after 0.3 seconds. Until then a frame lies around it, which is always larger than the fingertip that covers the piece. A finger that moves slowly along a track, up to three pieces in a second, takes one piece after the other. An eraser that only passes over a piece takes nothing. On a bridge or a crossing the upper piece goes first, and the one below it only after another second. A piece with a train on it stays, and trains are never erased. When the finger lifts, the eraser is back in its place. The arrow on the shelf brings erased pieces back, and those thrown into a bin, the last one first, as long as their places are free; after a restart it no longer can. While an eraser is on the table, the floor stands still. The code is in `eraser.gd`, and the times are in `feel.gd`.

**Into track that is already there:** drop a toy, or a piece that you lifted, onto the track. If its ends fit, it takes the place of the pieces below it and the line stays joined. Before the finger lifts, a frame shows where the piece will lie, the pieces that will go are pale, and yellow rings mark the joints. A piece with a train on it stays. Where nothing fits, the toy lands on the floor beside the track.

- **Tight curve:** a corner in one cell, for places where the usual curve, which takes two by two, does not fit. A line that a finger draws gets one by itself, but only where neither a usual curve nor a turn one straight earlier fits. Where the game adds missing track, it uses one if there is no other way, or if that saves at least two cells of track (`TIGHT_SAVES` in `feel.gd`). Two of them lead back on the row beside, and four make a ring of two by two cells.
- **Short S, left and right:** moves the track one cell aside over two cells. The bend that the game draws takes three.
- **Wide curve:** fits around the usual curve, so that two tracks stay side by side through a corner. The two share a cell, in which nothing else fits; a finger there takes the nearer one.
- **Left and right switch:** the green line lies on the way that a train will take. A tap changes it. A switch that is joined to nothing turns instead, like every loose piece. A train that comes from a branch sets the switch itself. The branch goes to the side of the track on which the finger is. So each of the two switches goes into a line in both directions: for a branch on the same side that leaves the other way, take the other switch.
- **Y switch and switch with three ways:** a tap goes on to the next way. Along a line, half a cell further turns the one with three ways around. The Y has no straight way, so it goes onto a curve or an open end, not into a straight line.
- **Switches that alternate:** beside every switch that is joined to other track lies a round button with two arrows. A tap turns alternating on, when the button is yellow, or off, when it is dark and struck out. While it is on, the switch goes to its next way each time a whole train has gone over it, so one train goes one way and the next the other, and one with three ways takes them in turn.
  - It moves once for each train, however long, and never below one. If a second train is on it before the first is off, as can happen with crashes on, it moves after the second.
  - A train that comes out of a branch still sets the switch to that branch, and once it is gone the switch goes on from there. So one train that goes back and forth visits one branch after the other.
  - A train that turns back on the switch leaves it as it is.
  - Trains that meet there pass each other if there is room: see [Trains that meet](#trains-that-meet). For that, the switch can go to another way than the one that it shows, before the train is on it. It goes on from that way as usual. With two ways, the next train gets the first one again.
  - A tap on the switch sets it by hand as before, and it goes on from there.
  - The button lies on the nearest free cell that is not the home of an animal or a person, and only if there is none within three cells, on a road or a toy. One that walks can pass below it. With track all around, a switch has no button. Only a tap is for the button: a finger that goes on from there draws or slides the floor. It is saved with the table.
- **Cross:** one piece with four ends and red corners. Drop it onto a straight, and draw a new track out of its open sides, or draw a line over it. On a curve or a bend, where no other track can go through, it goes to the nearest straight.
- **Crossing:** a line that is drawn across a straight also crosses it, without a cross. These are two straights, and a finger lifts one at a time.
- **Bridge:** another track, and a train on it, can pass below the deck. Dropped onto a line, it goes into one that runs its own way, and over one that runs across. A tap turns a loose bridge.
- **Long bridge:** one piece of seven cells, which goes over up to three tracks side by side. It lies, turns and lifts like the short bridge.
- **Drawbridge:** a tap raises its two halves, and another lowers them, also when it is joined to nothing. First the lamps turn red and the gates close. A train waits before the open bridge for five seconds, drives on if someone lowers it in that time, and otherwise goes back. The bridge never opens below a train: a tap while one drives over it opens it afterwards, and a tap while one stands on it does nothing.
- **Turntable:** a round piece of three by three cells with track on up to four sides. A tap turns the red deck by a quarter, clockwise. From the drawer, it lies so that the deck points to the track that it joins.
- **Tunnel, road crossing and station:** straight track of two, one and three cells. The platform is on the side of the finger. Trains stop at the station, as [below](#stations-and-what-rides).
- **Crane, engine shed and train wash:** straight track of three cells each, with [work for the trains](#crane-engine-shed-and-train-wash).
- **Castle on a mountain:** one piece of five by five cells, with [a track once round it](#the-castle).
- **Musical track:** straight track of three cells with eight colored bars that [trains and fingers play](#musical-track).
- **End stop:** a train stops at its beam and goes back.
- **Beside the track:** tree, house, cow, horse, sheep, pig, dog, shepherd, duck, farmer, conductor, girl, boy, girl with red hair, grandmother, grandfather, woman with a suitcase, barn, windmill, pond, gate, ball, [birdhouse](#the-birdhouse), merry-go-round, round tree and bush, in the green and the pink drawer, and all that drives on a road or sails, in the purple one. A tap turns one, or gives the merry-go-round a push. The animals and people walk around. The sails of a windmill turn, once in seven seconds, and stand still in a hand (`mills.gd`).

Only one train at a time goes over a cross or a crossing, unless crashes are on.

**A train on the turntable** turns with the deck when it stands on it completely. The deck is 3 cells long and a train with two wagons 2.7, so nobody has to stop it by hand at the right moment:

| When someone taps the turntable | What happens |
|---|---|
| A train is about to drive onto it, or is driving onto it | It stops in the middle, turns with the deck, and drives on |
| A train is driving off it | The deck turns once the train is gone |
| A train stands on it only in part | The train goes to the middle first, turns with the deck, and stands there |
| A train that fell off its track lies on it | Nothing |
| A train with three wagons or more is on it, which is longer than the deck | It drives across without stopping, and the deck turns once it is gone. If it is parked there, nothing happens. |

A train of up to two wagons that is dropped on the turntable stands in the middle. Where the deck does not lead to its track, a train waits as before an open drawbridge. The table is saved with the turn finished. `Layout.wishes` has the pieces that someone tapped, `Layout.moves` those that move, `trains.gd` decides when one may, and the times are in `feel.gd`.

**Animals and people walk by themselves**, at most 1.8 cells from where they were put, and rest in between. Only the shepherd, the animals that she woofs at, the sheep that she brings into a field, and a farmer and the animals that he feeds go further, and people who take the train. At most about half of them set out by themselves at once. One that was just put down turns or sets off within a second. They go only over free floor, across roads and through open gates. A duck also swims on ponds, rivers and lakes, and keeps off boats. They keep nothing from lying where they stand: track or a toy goes down as if the floor were free, and they jump aside to the nearest free cell, which is their new home. One that is far from home and finds no way back also stays where it is. A train that falls off its track lands beside them. One stops when a finger or an eraser comes near. Then a tap turns it, a rest or a drag lifts it, and the eraser takes it, as with every toy. The arrow brings it back beside its place if something lies there now. After a restart they are where they were at the last save, which a walk alone does not cause until the app is left. The code is in `walkers.gd`, their places are in `layout.gd`, and the numbers are in `feel.gd`.

**There is only one shepherd**, a black German shepherd with a white chest, a white tip on her tail and a red collar. While she is on the table, she is pale in her drawer, and a tap on her there or a drag brings no second one. The picture moves to where she is now, and she hops. That ends the following of a train. If someone draws or erases at that moment, the floor stays and she only hops, and if someone holds her, nothing moves, since she is on the screen already. After the eraser she can come out of the drawer again. A table with two of her loads with the first.

**There is only one girl with red hair** and blue eyes too, by the same rules, also while she rides on a train. Both are in `ONLY_ONE` in `scenery.gd`.

**She runs to people.** Any person within five cells gets a visit, a new one after a second or two: she runs there at 2 cells in a second, against 0.8 for a walk, around things if she must, and stops beside them. The person waits and turns to her. She stretches her front legs forward with her chest low and her bottom and wagging tail up, and a red heart pops up over her for 2.6 seconds. Then she goes on to the next person. The same one gets another visit after 20 to 40 seconds, and until then she strolls around near her home. To someone behind track, where no way leads, she does not go. Now and then, with 45 to 90 seconds or more in between, she plays like this in front of the other dog, without a heart. A visit ends when someone lifts one of the two, or when track or a road is laid where they stand. The heart is as large in every size of the toys. While she brings sheep into a field, she visits nobody.

**She woofs once** after each 30 to 60 seconds, by chance, whatever she does at that moment. If she is not busy with someone, she first stops and turns to the nearest animal, but never on a road. Cows, horses, sheep, pigs, dogs and ducks within four cells then walk up to three cells away from her, by the same rules as on any walk. One that has no way out stays, and so does one that eats or that she brings into a field. People do not mind. In a hand she is silent, and the time stands still.

`visits.gd` decides whom she visits, `woofs.gd` when she woofs and who walks away, `heart.gd` draws the heart, `seek.gd` moves the picture, and the numbers are in `feel.gd`. Nothing of this is saved with the table.

`alternating.gd` finds the places of the buttons beside the switches and draws them, and `trains.gd` decides when a switch goes on.

**The toys are in scale with each other:** a wagon is longer than a car or a truck, a car longer than a cow, and a cow longer than a sheep, and people are lower than the doors of the barn. Beside the train, 8 m of nature are one wagon. Trees, houses and the barn are true to that, and the small toys are larger than true, because a duck would be 2 mm long on Board and less from further away. A drawer shows each toy as large as it can.

**Other sizes:** tap the duck on the [page of the settings](#settings). Each tap goes on to the next size, for the whole table at once. "Toys: smaller" makes the animals, people and houses smaller still, and "Toys: big" makes animals and people almost as large as a wagon, and what drives on a road larger beside it than on it. It is kept with the settings, not with the table.

The sizes are in `sizes.gd`, and only what is seen and touched has them. Each toy takes the same cells, walking room and place in the traffic as a large one would, so an animal stays a little further from track and cars than it looks. On bare floor or a road, a finger near a small toy takes it too.

`kinds.gd` has the shape of every piece, `scenery.gd` that of the scenery with its meshes, `layout.gd` what lies where and which pieces another may replace, and `drawers.gd` the toys in each drawer. To add a toy, add it to `Kinds.OWN` and its mesh to `Shapes.piece()`, or both to `scenery.gd` if no train rides on it, and its name to a drawer. A piece with parts that move has them in `Shapes.parts()`. One that should walk also needs its reach in `Scenery.WALKERS`.

## Herding and feeding

**An open gate calls the shepherd.** If a field is closed but for an open gate, and sheep stand outside within 16 cells of it, she runs behind the one that has the longest way, woofs once, and all of them walk in, the nearest first. She walks behind the last one and stays outside, stretches down at the gate, and a heart pops up over her. She brings up to eight at once, and then the next ones. Nobody has to do more than tap the gate.

- **Only sheep.** Cows and all others stay. Whoever rests in the gate or in the way goes aside.
- **The sheep stay in the field** while its gate is open and she is on the table. Without her they walk in and out as all animals do. A shut gate ends the herding at once, and each stays on the side where it is.
- **A closed field** has at most 150 cells, with fences, buildings, track or water around it. A field with several gates may have more than one open. A gate with something right before it calls nobody, and a sheep that has no way in goes on with its own walks.
- **A finger comes first.** A sheep beside a finger stops, and goes on when the finger is gone. One that is lifted or hangs on a crane is left out, and brought later. Someone whom she visits gets the heart before she sets off.

**The farmer feeds the animals.** If a cow, horse, sheep, pig or duck is within 6 cells of him, he walks up to it, also to the other side of a fence, and throws corn. Up to four come, eat it up with nodding heads, and then a small heart pops up over each, all at the same moment. He feeds again after 8 to 16 seconds, and the same animal is hungry again after 40 to 70.

- Animals come only from their own side of a fence, and never through a gate, also an open one. Nobody throws or eats right before an open gate.
- Two farmers throw their corn at two places. A toy or track on the corn ends the meal, and so does a finger that lifts the farmer before he throws. After that the animals eat without him.

`herding.gd` and `feeding.gd` decide what they do, `ways.gd` finds their ways a few cells in each frame, and the numbers are in `feel.gd`. Nothing of this is saved with the table, only where all stand.

## The ball

**A finger throws the ball** by letting go while it moves or right after, and puts it down by stopping or slowing down first. It rolls at most ten cells, bounces off what stands in its way, and never leaves the picture or goes below the controls. An animal that it hits hops. A ball that lies still is in nobody's way: whoever walks there pushes it aside. From a road it hops away after a few seconds.

**A dog brings it back.** The shepherd turns to a ball as soon as it is thrown, runs to it when it lies still, takes it in her mouth and puts it down where it was thrown. Then she stretches down and a heart pops up over her. If she cannot, another dog goes, and hops at the end. No other animal fetches, and nobody fetches a ball that was only put down. She comes close to fingers for this, which animals otherwise do not.

- **What she has begun with the sheep she finishes.** Otherwise the ball comes first, also before a visit. After a ball she looks for sheep before an open gate, and only then fetches the next one. So neither a child who throws without end nor a field keeps the other waiting for long.
- **If no way leads to the ball**, it waits. The dogs look again once the table has changed, but not within 12 seconds. They see at once that a small closed field has no way in, and go on with their day.
- **A finger can take the ball out of her mouth,** or her with the ball, which then falls down there. She gives up after 25 seconds.
- **It is always one of the things on the floor,** also in a mouth. A table that is saved then opens with the ball beside her, and nobody fetches it any more. A game from before refuses a table with a ball.

`ball.gd` decides how it rolls and who fetches it, `herding.gd` whether the sheep come next, and the numbers are in `feel.gd`.

## The birdhouse

**Six small birds live with each birdhouse.** They sit on it, on trees and on the roofs of houses, barns, stations and sheds within five cells, peck on the floor, and change places every now and then. A finger, a train that drives, a dog that walks or the horn close to them makes them fly up, and they settle where it is quiet.

- **They are in nobody's way.** Nothing stops for a bird, no finger can take one, and whoever walks toward one on the floor makes it fly up. In the air they are above all toys and below the bins.
- **They follow their birdhouse.** While a finger holds it, they stay where it was, and then they fly to its new place. When it goes into a bin or is erased, they fly off over the nearest side of the picture, and if it is taken back, they come again. New ones come flying in as well.
- **They stay in sight.** None lands below a control, and one that an open drawer covers looks for another place after about three seconds. If there is no free place, they stay in the air near the birdhouse until there is one.
- **No file has the birds,** only the birdhouse. A table that is opened has all six of each at once. A game from before refuses a table with a birdhouse.

`birds.gd` decides where they sit and when they fly, `birds_view.gd` draws them, and the numbers are in `feel.gd`. To let them sit on another toy, add its places to `PERCHES`.

## The merry-go-round

**People come to it by themselves.** Whoever is within eight cells and has nothing else to do walks to it, one after another, hops onto a pony, rides for 14 to 24 seconds and hops off where the floor beside it is free. Six can ride. Animals and the farmer do not. While somebody rides it turns by itself, and with nobody on it it stands still.

**A finger that goes round on it turns it,** and it runs on for a few seconds after a flick. Two fingers turn it together and do not zoom the floor. A tap gives it a push. A finger that goes across it or away from it takes it along, as with any toy, and one that goes outward from a rider takes that one off the pony.

- **Other things come first.** Someone who waits for a train or whom the shepherd visits finishes that before a ride, and nobody takes a rider off for a train or a visit.
- **Nobody gets on or off while it turns fast** or while a finger is on it. If no place beside it is free, they ride on.
- **If it goes away**, in a hand, a bin or under the eraser, its riders hop down where they are.
- **Riders are always things on the floor,** also on a pony. A table that is saved then opens with them beside it or back on it. A game from before refuses a table with a merry-go-round.

`carousel.gd` decides who rides and how it turns, `carousel_shapes.gd` has its shape, and the numbers are in `feel.gd`.

## Small motions

Every toy on the table has some small motion. It is only in the picture: no toy leaves its place, and no rule, no touch and no saved table knows of it. It has the clock of the game, so it stops when the game does. A toy in a hand, in a drawer or below an eraser holds still.

| Toy | What moves |
|---|---|
| Trees, bushes, and the two small trees on a tunnel | sway, in waves that go over the table |
| Trains | puffs of smoke for each half cell that the engine goes, so more when it is fast and none when it stands, but not in a tunnel or below a bridge. The bullet train and the electric engine make none. The wheels turn and the wagons rock, and who stands on a caboose rocks with it. |
| House | thin smoke from the chimney |
| Animals | move the head and the tail, and step with their legs while they walk. The shepherd also stretches down to play, and wags fast. One that eats nods with its head down. |
| People | look around, and swing their arms while they walk |
| Cars and all else on a road | the wheels turn, the body rocks, and a pennant waves on a car, also on one that is parked |
| Pond, and the water of a drawbridge | rings run outward, and waves drift |
| Rivers and lakes | the water shimmers, and waves drift |
| Boats | rock a little, and leave a wake while they sail |
| Station | two lamps glow, and the long hand of the clock goes round once in a minute |
| Crane | the arm turns, the hook runs along it and goes up and down, and what hangs there swings with it |
| Gate | its two leaves swing in half a second |
| Engine shed | while a train sleeps, the moon glows, the shutters are down and the chimney smokes slowly. A train that leaves sparkles for three seconds |
| Train wash | while a train drives in it, the brushes turn, water drips and bubbles rise. Cars are foamy behind the first brushes, and sparkle behind the wash |
| Musical track | a bar dips when it rings, and a note in its color rises from it. A wagon only dips the bar |
| Level crossing and road crossing piece | two red lamps on each sign blink by turns while a train is on it or comes within 2.5 seconds |
| Drawbridge | its red lamps glow while it is open |
| End stop and turntable | lamps glow |
| Bridges | two pennants wave |
| Barn, windmill | a weathercock turns with the wind, and the sails go round |

When a piece or a train is put down, all that lies within about two cells hops a little, as wood does. Track, switches, roads and fences have only this motion.

The parts move in the vertex shader `wood.gdshader`, so the game does no work for each of them. `Shapes._moves()` says how the next part of a mesh moves, and about which place. `motion.gd` has what depends on the game: when smoke comes, which crossings are closed, and where a piece was put down. `smoke.gdshader` lets the puffs rise and fade. The numbers are in `feel.gd` and in the shaders.

## Trains that meet

At first, trains wait for each other: one that finds the next piece taken stops, and goes back after two seconds. Behind a slower train that drives on, one that stands at a station, in a shed or below a crane, or one in a wash, it does not go back, but follows. If someone takes the train in its way off the track, it drives on at once. The faster a train is, the sooner it brakes, and it keeps the track free that it needs for that.

**At a switch that alternates** (yellow button), with crashes off, a train goes on forward if it can:

- If another train is just leaving the switch, it waits until that one is gone, and then goes on. A train behind it waits too.
- If another train is in the way that the switch shows, and another way is free, the switch goes to the free way and the train drives in there. So two trains pass each other at a passing loop with such a switch at both ends. One that wants to come out of a branch waits in it while another comes toward it and can be there within 15 seconds (`SWITCH_SEES` in `feel.gd`).
- A way is free if the whole train fits in behind the switch, before the next switch that alternates or a train that stands there, and if no train comes toward it from there. A train that is longer than the loop needs free track beyond it too. A dead end that is too short is not free, nor is a short one from which another train will soon come back. If no way is quite free, one with a train far away in it is better than none.
- If trains wait for each other in a circle, one of them goes back, and the others go on. It is the one that has not gone back for the longest time, so each has its turn, and at first one with free track behind it.
- An open drawbridge or a turntable that lies across ends a way like a dead end, until someone taps it. Low track over water does not: the boats wait.
- If the only trains in the way are parked or lie beside the track, it drives as before: up to them, and then back after two seconds.
- If more and more trains come toward it, it goes back after about 20 seconds (`SWITCH_PATIENCE`).

Everywhere else, and at switches that do not alternate, two trains that meet both go back.

A train never drives into itself. One that is too long for its loop stops before its own end, also with crashes on, and goes back like before another train.

**Crashes on or off:** tap the two engines on the [page of the settings](#settings).

With crashes on, no train waits for another, except in the line behind a train that is at a station or a crane, in a shed or in a wash. When two touch, from the front, from behind or from the side, both tumble off the track with a knock and lie beside it. Drag them back onto the track like any loose train. A train below a bridge does not touch one on it. Before an open drawbridge and a turntable that lies across, trains wait with crashes on too.

Each car lands on the nearest free floor, and with a fast train in the crash up to two cells further away: not on track, toys or other trains, and not below a drawer, a button or Board's settings button. If there is no such room nearby on the screen, it lands outside, and the button that shows all track shows it too.

When crashes are turned off while two trains share a piece of track, the first one stays, and the other tumbles off.

**A rescue train comes for a wreck** that nobody has touched for 20 seconds after a crash. A small orange engine and a wagon with a crane appear in a puff of smoke on the nearest track with room, at most 8 cells away, and roll up to three cells to the wreck. The crane lifts the first car onto the track, the others hop after it, and the rescue train goes away in smoke again. About 30 seconds after the crash the train stands there, parked and in the same order, and a tap starts it.

- It comes only with crashes on, and only for a crash. A train whose track someone took away stays where it is. If crashes are turned off during a rescue, it is finished, and no new one begins.
- A finger on the wreck comes first: the 20 seconds begin again when it lifts, and a rescue that has begun stands still while it is there. Someone who takes the wreck has it, and the rescue train goes.
- The track where it works is closed. Other trains wait before it as before an open drawbridge, also with crashes on, cars wait at a crossing there, and a turntable or a low bridge stays as it is. The track opens 5 seconds after the first lift at the earliest, and not before the rescue train has gone. Until then the train that is back does not drive either.
- An open drawbridge and a turntable that lies across are the end of the track for it, and it changes no switch. If there is no room, it looks again every 2 seconds.
- If someone takes the track below it, it goes. What it has lifted stays on the track, and for a wreck that still lies there it comes again after 20 seconds.
- Cargo that still is where it fell goes back onto its wagon. People who got on by themselves stay on the floor.
- It is none of the eight trains, has no button and is not saved. Nobody comes for a wreck on a table that was opened again.

`rescue.gd` has its rules, `rails.gd` its meshes, `rails_view.gd` its crane, and the numbers are in `feel.gd`.

The code is in `trains.gd`. A saved table with `"shared": true` has trains that share a piece.

## Stations and what rides

**Every driving train stops at every station** for 4 seconds (`STATION_STOP` in `feel.gd`), whistles and drives on the way it was going. It stops again at its next visit. Its front stands at the end of the platform, and a train that is longer stands with its front part there. A tap stops or starts it at any time, and a parked train stays parked. A train that comes from behind waits in line, also with crashes on, and the barriers of a level crossing know when the train will leave. Trains that come toward each other at a station do as everywhere else, so with crashes on they crash.

**People take the train by themselves.** If a train drives that has a place for them, people within 9 cells of a station walk to it, one after the other, and wait there for up to a minute. When a train stops, they get on the wagons that are at the platform, and off at the next station where their wagon is at a platform. That is the same one if there is no other. They sit at the window of a coach of any kind, on a seat of an open wagon, or stand on a flat wagon. Nobody gets on a coal car or a caboose: the people who stand there belong to it. Afterwards they stay on the floor there for 20 to 40 seconds before they go again. The farmer stays with his animals, and the shepherd and the animals never go. Nobody leaves who is below a finger or has a visit from the shepherd, and nobody gets on a parked train.

**A flat wagon carries one thing:** an animal, a person, a boat, a tree, a bush, or anything that drives on a road. Drop it on the wagon, also while the train drives. It is drawn small enough to go below a bridge. A drag takes it off again, and a tap there starts or stops the train. What a finger put there stays until a finger takes it.

**An open wagon carries three people,** one behind the other, and nothing else. At a station the door on their side opens: they hop to it and go on to the seat at the front that is free, and whoever sits next to the door gets off first. The doors are shut before the train drives on. Drop a person on the wagon to fill the next seat, also while the train drives. A drag takes the one who sits nearest to the finger, and whom a finger put there stays until a finger takes them.

**Nothing that rides is lost.** If trains crash, if the wagon goes or changes its kind, or if the train has no room to land or is put away or thrown away, all that rode on it stands on the floor nearby. Only what is thrown away by itself goes.

In a file, a train has `loads` if something rides on it, each with its `seat` unless that is the first. So a table from before still loads the same, but a game from before refuses a table with a flat or open wagon or one of the new people. In files from before the open wagon, a train with the smoke stack keeps its flat wagons and what stands on them. `trains.gd` has the stops and the loads, `riders.gd` the people, and `Stock.takes()` says what goes on which wagon.

## Crane, engine shed and train wash

**The crane loads and unloads flat wagons.** A train with work there stops with the wagon below the hook. The crane puts an animal, a parked vehicle or a boat from the floor within 2.5 cells of its mast on an empty flat wagon, and takes what it finds on a flat wagon off. The thing that has lain there longest comes first. At most four things move at one stop, each only once, so a stop takes at most 16 seconds. A train without a flat wagon, or without work, drives through.

- It leaves people, the shepherd, trees, bushes, cars that drive and boats that sail. What a finger put on the floor stays for 10 seconds, and what the crane put there for 30.
- What a finger puts on a wagon below the crane stays there for that stop. At another crane it is taken off.
- What hangs on the hook still belongs to its wagon. So it is never lost or there twice, also when someone lifts the train or the crane, or the game stops. When the work ends early, it hops onto its wagon.
- **A finger can lead the hook.** It takes what the hook rests on for a moment, and lets go where the finger lifts: on a wagon or on the floor. The place glows first. The hook stays within reach of its crane, and no bin or drawer takes what hangs there. A train waits up to 30 seconds for the finger. Five seconds after the finger has gone, the crane works by itself again. Each crane takes one finger, and two people can lead two cranes.

**In the engine shed, every driving train sleeps** for 15 seconds, and then goes on the way it was going. A tap on the shed or the train wakes it at once. Nobody gets on or off there. No other train comes in from the front while one sleeps, and one from behind waits in line, also with crashes on.

**Through the train wash, every train drives slowly,** at 0.8 cells in a second until its last wagon is out, and does not stop. Trains behind it wait or follow slowly, also with crashes on, and the crossings behind the wash know when it comes. Its load is washed too and stays on the wagon.

`cranes.gd` has the work of the cranes, `hands.gd` the finger on a hook, `trains.gd` the stops and the slow drive, `rails.gd` the meshes, `rails_view.gd` what moves on them, and the numbers are in `feel.gd`. A table is saved with the three pieces and nothing else about them: a thing on a hook is in the file as the load of its wagon. A game from before refuses such a table.

## Musical track

Its eight bars are a scale of five tones that rises from the red bar to the pink one, so whatever rings together sounds well. Bars are 0.375 cells apart, also from one piece to the next, so the beat stays even over several pieces.

- **A train plays each bar that the middle of a car comes over**, the engine at full level and each wagon half as loud. From the red end the scale goes up, and from the pink end it goes down, so a turned piece plays the other way round. A faster train plays faster. A train that stands, or that a finger puts onto the bars, rings nothing. The rescue train plays too.
- **A finger rings the bar that it comes down on, and each bar that it strokes over**, however fast. It does not play while it holds a toy, draws, erases or moves the floor. Two fingers that both come down on musical track play, and do not slide or zoom the floor as they do elsewhere.
- **A piece in a line** stays there while a finger rests on a bar or strokes slowly along the bars, and so does a train on it. To take it out, rest on it and pull across the bars.
- **A piece that is joined to nothing** can be played and taken: a stroke along the bars plays, a stroke across them takes the piece, and so does any way after a short rest. A tap rings the bar and turns the piece.

`chimes.gd` decides which bar rings, `rails.gd` has the meshes, `rails_view.gd` the bars that dip and the notes that rise, and `sound.gd` plays the one file `bar.wav` at eight pitches. A table is saved with the piece and nothing else about it. A game from before refuses such a table.

## The castle

The castle is in the yellow drawer. Its track comes in on the floor, climbs once round the mountain, goes over its own way in on a bridge, and leaves on the floor in the same line. It goes into straight track, and its bridge is always on the side where the train goes out.

- **One train at a time.** With crashes off, a train that wants in waits before the castle until the other is off it, from whichever end. With crashes on, two trains can meet on the climb and tumble off. All their cars land on the floor beside the mountain.
- **A finger takes what it sees.** A car on the climb takes its train, and a tower, a wall or the slope takes the castle. A train that is hidden behind the mountain cannot be touched through it.
- **A castle that someone lifts** or erases throws its trains off, and one that is put over a wreck makes the wreck jump aside.
- On the way in, a train goes below the bridge and is hidden for a moment there, as in a tunnel.

`climb.gd` has the way of the track, its height and what a finger hits. `castle.gd` has the mesh. A game from before refuses a table with a castle.

## Night

Play begins in the morning. After 8 minutes it gets dark within 40 seconds, after 4 more minutes it gets light again, and so on. The [page of the settings](#settings) turns the night off, and on again with a dusk right away. A start, also after a crash of the app, is always a morning.

- Windows and lamps shine, each engine has a headlight with a beam, also the one of the rescue train, and hearts stay red. A faint light goes with the shepherd, who is black and could not be found on the dark floor.
- Racks, drawers, shelf and bins stay as bright as by day. A toy in a hand carries light with it and its windows shine, and so does a finger on the table.
- Night is only a picture: trains, animals and people do the same as by day. The time of day stands still while a page or the speed test is open. Pictures of saved tables are always by day.

No lamp is a real light. One sheet lies between the table and the controls and darkens the finished picture of the day. A small picture of 480×270 says how bright each place is, and lamps and beams are painted into that, so more lamps cost hardly more. What is made of glass is drawn once more over the sheet. By day nothing of this is drawn. Only the first frame after a start draws it once, too pale to see, because the first time takes long and that frame is long anyway.

`night.gd` has the times and the sheet, and `LAMPS` in `view.gd` where each kind of piece shines. A new piece with windows needs only an entry there: `Shapes.glow()` finds glass and lamps by their paint, one toy in each frame of the first dusk.

## Engines and wagons

**To choose an engine**, open the blue drawer and drag the train out that you want. Each engine there has the color with which it will come. Once every color is on the table, all are pale and no more come out.

| Engine | What it looks like | Its usual wagons |
|---|---|---|
| Steam engine | A round boiler with a black funnel | A box, and a flat wagon at the end |
| Diesel | A high cab behind a short yellow nose, with fans on the roof and small puffs of smoke | Coaches with a cream roof |
| Tank engine | Short, with a high cream cab and water tanks at its sides | Logs and tankers by turns |
| Red express | Scarlet and black with gold trim | A tender with coal, then dark red coaches with warm windows |
| Engine with the smoke stack | A wide black stack that puffs, a red cab roof, a cowcatcher, and red wheels of two sizes | A coal car, an open wagon, and the red caboose at the end |
| Bullet train | White, with a long sloping nose, and no smoke | White coaches with passengers at the windows |
| Electric engine | A cab in the middle with a current collector on its roof, and no smoke | Coaches with a cream roof and passengers at the windows |

**To mix wagons**, tap the picture of the train between minus and plus in its menu: the last wagon, in the yellow frame, becomes the next of the eleven kinds: box, coach, logs, tanker, tender, dark red coach, open wagon, flat wagon, coal car, bullet coach and electric coach. Plus then hangs on one more of the same kind.

**The caboose** has its own key beside plus. A tap hangs on the red one with the lookout on its roof and the conductor at its railing, the next tap makes it the yellow one with the striped awning, the girl and her dog, and the next takes it off. A train has at most one, and it is always the last wagon: plus hangs new wagons before it, minus takes the wagon before it, and the picture between them changes that one too. Only when no other wagon is left does minus take the caboose. It is one of the 15 wagons, so its key is pale if the train has none and there is no room for one more. Both keep their own colors in every train, as the open wagon does, which is always red.

**Color and kind:** the color says which train it is, for its button, its horn and its bell. Every engine can have every color, and the button shows its shape. The red express is always scarlet and shows the color of its train on the roofs. Red goes to other engines only when no other color is left, so an express gets it as long as it is free, and the first other train is blue. In the same way the engine with the smoke stack takes turquoise if that is free, the bullet train purple and the electric engine green.

A table from before there were kinds loads as it was. In a file, a train has `engine` if it is no steam engine, and `kinds` if someone chose a wagon or the train has a caboose. A game from before refuses a table with a new engine or wagon, and starts with an empty one. Which drawers are open is not saved. A new save takes the place of the last one only once it is read back whole, so a full disk leaves the last table as it was. `stock.gd` has the kinds, their usual wagons and their meshes, and `bodies.gd` draws the new ones; the wagons of a new train are in `NEW_WAGONS` in `hands.gd`. The paint of the express is in `SCARLET`, `MAROON` and `mark()`. To add a kind, add it to the numbers, names and meshes there, and its picture to `follow.gd`. The blue drawer then has it too.

## Following a train, and its menu

Every train on the track has a button in its color on the shelf. A tap on it selects the train: the screen keeps its engine in the middle, however long the train is and also when the engine pushes, a pinch zooms, and its menu takes the place of the buttons of all trains. To select another train, close the menu first.

| In the menu | What it does |
|---|---|
| The train in a frame | Brings the screen back to the train. While the screen follows it, a tap deselects it. |
| The train between two arrows | Sends the train the other way. The green arrow is at the end that goes ahead. A train that drives brakes first, and one that stands stays there and starts in the new direction. Nothing turns around: the engine pushes the wagons. |
| Lever | Four steps: stop, slow, normal and fast. The color shows the step. A tap on a step sets it at once, and a finger can slide along. |
| Minus and plus | Take the last wagon off, or hang one more on the end, none to 15. The picture between them shows how many there are and of which kind, in rows of five. A tap on it changes the kind of the last one before the caboose. Plus is pale while there is no free track behind the train for one more. |
| Caboose | Gives the train a red caboose, then the yellow one, then none. It shows the one that the train has, or a pale one. |
| Horn | Blows a steam whistle, once short and once long |
| Bell | Rings four times |
| Cross | Deselects the train and closes the menu |

**Speed.** Slow is 1 cell in a second, normal 2 and fast 3.5 (`SPEEDS` in `feel.gd`). Each train keeps its step when the menu closes, when someone lifts it and puts it back, and after a restart. A tap on a train and the lever do the same: a tap that stops it moves the lever to stop, where a ring marks the old step, and the next tap sends it off at that step. A train that is parked stays where it is and does not turn round by itself. After a restart all trains are parked, as before.

**Wagons.** A new train from the drawer has two, and the one with the smoke stack three. A train keeps its wagons in a hand, but it needs enough track to land: 5.5 cells with five wagons, 15 with 15. In the drawer it becomes a new one again, also if it is dropped where it has no room.

A very long train goes round a ring that is at least 15.3 cells long. Turntables and drawbridges in its way move only once its last wagon is off them, so in a ring that is not much longer than the train they never do. At slow, it takes 15 seconds to go over a level crossing, so some of the cars that wait there turn round.

The horn and the bell sound at once when a finger comes down. Each train has its own pitch, one step of a scale higher than the one before it, from red to gray over one octave. A new tap on the horn cuts off the horn that still sounds and begins it again, for all trains, and so does the bell. So many taps never get louder. With the sound turned off they are silent. The pitches are in `feel.gd`.

**The screen stops following** when fingers slide the floor, when someone draws or erases, and with the button that shows all track. The menu stays, and the button of the train at its left end brings the camera back. While the screen follows, that button deselects the train. The menu also goes when the train loses its track or is taken off it. The frame on the button shows that the screen follows. The code is in `follow.gd`.

**The eye.** While the screen follows a train, a tap on one of the two eyes hides all that lies over the table: the racks and drawers, the buttons, also those of the switches, and the menu. Only the eyes stay, pale, one near each long side. Another tap brings all back, and so does everything that ends the following. A touch where something is hidden goes to the table, so a finger that slides the floor or draws there also brings the controls back. What a finger holds stays in it, and lands on the table even above a hidden drawer. Board's settings button and its menu work as always.

## Saved tables

"Saved tables" is the first entry in Board's menu. It opens a page with nine places. Each saved table has a picture of its own toys there, and below it the day on which it was last saved. A table stays in its place.

- **Save:** the first free place shows the table of now, pale, with a green plus. A tap puts it there. The plus is there only if people have changed something since the last save. What walks, drives and sails by itself does not count, also not when someone moves it by hand.
- **Continue:** a tap on a picture. The table lies on the floor as it was saved, with all trains parked. The table that was there before is saved first, in its own place or in the first free one. If that cannot be done, nothing changes, and the page says why.
- **Yellow frame:** the table on the floor. A tap on it, or the cross, goes back to play.
- **A saved table grows.** What is built on it after it was continued is saved with it, when another table is continued or the table is cleared. To keep a state as it is, tap the plus: the old place keeps it, and play goes on in the new one.
- **Throw away:** pull a picture onto one of the two bins that come up. The arrow brings back the last one, also after a restart.
- **A new table:** "Clear the table" saves a table that has a place there, and then the floor is empty. A table that was never saved takes no place, and only the arrow on the shelf brings it back. A table whose toys were all erased by hand stays in its place, and what is built after that is a new one.

While the page is open, all trains, people and boats stand still, and the sound rests. Sound, crashes and the sizes of the toys belong to the game, not to a table.

**Files.** `user://table.json` is the table on the floor, and `"place"` in it says which place it has. The places are `user://tables/1.json` to `9.json`, each with a `.jpg`, and the last one thrown away is `thrown.json`. There is no list: a place is taken if its `.json` is there. `"saved"` in a file of a place is the day, as `2027-01-31`; the floor's own file has none. A file without it, or with one that is no day, opens all the same and shows no day. So does a table from before there were places. A table that cannot be read, or is from a newer game, stays where it is and can be thrown away.

No table is lost if the app is killed or the disk is full. Each file is written beside the old one, read back and only then put in its place, and the file of the floor always changes last. `saved.gd` has all of this, `tables.gd` is the page, and `view.gd` takes the pictures.

## Settings

Touch Board's settings button at the top right, then "Settings". A page with four large cards covers the table. Each has a picture and words for both long sides, and a tap changes it at once.

| Card | What it is at first | Other |
|---|---|---|
| Moon | Night comes | Always day |
| Two engines | Trains wait | Trains crash |
| Loudspeaker | Sound | Quiet |
| Three ducks | Toys: in scale | Toys: smaller, Toys: big |

A cross at each end closes the page. While it is open, all stands still, also the time of day. Several people can tap different cards at once, and a finger that slides off its card changes nothing.

Board remembers all four in `user://settings.cfg`, apart from the table. A value there that makes no sense counts as the one at first. `settings_page.gd` draws the page, and `main.gd` does what a card says.

## The wooden look

`shapes.gd`, `scenery.gd` and `stock.gd` make all meshes in code, and `wood.gdshader` and `floor.gdshader` draw them with the one grain picture `grain.png`, which `make_grain.gd` makes. The train that a saved table calls `orange` is yellow.

## Sound

| What happens | Sound |
|---|---|
| A piece is laid, the game adds pieces to join two ends, or a tap sets a switch or turns its button, moves a turntable or a drawbridge, or turns a piece | a soft wooden click |
| A piece or a train is put down, put away or thrown away, or a piece is erased | a knock |
| A wagon is hung on, or taken off | a click, or a knock |
| A tap chooses the kind of a wagon | a click |
| A tap or the lever starts a train, or it leaves a station | a short wooden whistle |
| A finger comes down on the horn | a steam whistle with three tones at once, a short blow and a long one, 2.2 seconds |
| A finger comes down on the bell | a deep brass bell, four strokes that ring on, 3.8 seconds |
| A train hits the end of the track | a bump |
| Trains crash | a knock |
| The rescue train comes | a short wooden whistle |
| It puts a car on the track | a knock |
| The shepherd woofs, every 30 to 60 seconds and when she sends sheep into a field | one low, friendly woof, softer than the horn |
| An engine, a wagon or a finger comes onto a bar of the musical track | the note of that bar, softer than the whistle. A wagon rings half as loud |
| Trains drive | a quiet rolling for each train, higher for a fast one and lower for a slow one. Eight together are as loud as the file `roll.wav` by itself |

**Left and right.** Every sound comes from where it happens on the screen. The rolling, the horn and the bell of a train come from its engine and wander with it, however long the train is and also when the engine pushes. At the edge of the screen the near speaker gets three times (9.5 dB) as much as the far one, so people on every side hear all of it. In the middle both get the same. The louder speaker never gets more than it would without stereo, also with eight trains at one edge.

A train outside the picture is heard from the nearer edge, half as loud 600 pixels beyond it, and softer further away. When the camera jumps, the sound glides to its new place in 0.3 seconds. While the camera follows a train, the others roll half as loud.

The game takes the left speaker to be on the left for someone who sees Board's settings button at the top right. A short sound stays where it began if the camera moves.

Many pieces laid at once are one click, and clicks that follow each other fast are softer. The numbers for that are in `feel.gd`.

**On or off:** tap the loudspeaker on the [page of the settings](#settings).

**Under Board's menu** the sound rests. Board tells a game when the menu closes, but not when it opens. So the sound stops when a finger touches the settings button, and comes back when the menu closes or at the next touch on the table. The speed test is silent too.

`sound.gd` watches the table and decides what is heard; only the buttons of the horn and the bell call for a sound themselves. The files in `sounds/` are made by `sounds/make.gd`. The lengths of the horn and the bell are those of the purple train in the middle of the scale; a higher train is shorter and a lower one longer. To change one, change its numbers there and run `bash build.sh sounds`.

## Speed test

"Speed test" in Board's menu measures the time for each frame on a full table: eight trains, with every engine and both cabooses, four fingers that draw, switches, crossings, bridges, trees, houses, animals, people, one of each vehicle from the fire engine to the tractor, and a field with an open gate, with all their small motions. The farmer there feeds the animals near him. One of the trains has people on all seats of two open wagons. Since these vehicles, the other four boats and the field came, its numbers are not to be compared with older ones. One row follows a train, so that the whole floor moves in every frame. The next one adds a lake of 112 cells with ten boats, two of each kind, below the road, and shows all of it from further away, so its numbers are to be compared with the row of 600 cells, not with the first. The next one draws the first table with the controls and four open drawers above it; the other rows draw no controls. The last one is the first table at night.

## Build on this Mac

Use Godot 4.6.3 with its Android export templates, Temurin 17, and the Android SDK paths in `build.sh`.

```sh
bash build.sh test               # all tests
bash build.sh play               # a window; the mouse is a finger
bash build.sh sounds             # makes the files in sounds/ again
bash build.sh pictures <folder>  # saves pictures of the game
bash build.sh apk                # build/wooden-trains-debug.apk, and checks its signer
```

`prepare.sh` runs first every time. It takes the Board SDK from `../sdk/`, the Android template from the installed export templates, and the Arcade model from `scrap-salvo/public/model.tflite` in the main checkout. The SDK reads no touches without a model, although this game uses only fingers.

**Signing key.** `build.sh apk` works only with the one key that all Godot games share. If it is missing here, the script stops and prints the command that copies it.

The typeface is Roboto, under the license in `font/OFL.txt`.
