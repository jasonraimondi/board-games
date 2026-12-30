extends RefCounted

## One stroke of a finger that lays track behind itself, and closes the gap when it lifts.

const Feel := preload("res://feel.gd")
const Kinds := preload("res://kinds.gd")
const Layout := preload("res://layout.gd")
const STRIDE := 0.25

## By heading, for a straight, a right curve and a left curve: the piece, its cells from the cell ahead, and the step to its far joint.
static var _ways := _all_ways()

var layout: Layout
var from: Vector2
var finger: Vector2
## The joint that the first piece is entered through.
var start: Vector3i
var goes_on := false
var is_drawing := false
## Each entry is a piece's id and the joint after it.
var laid := []
var _plan := {}
var _planned_for := []

static func _all_ways() -> Array:
	var all := []
	for heading in 4:
		var ways := []
		for way in [["straight", heading, 0], ["curve", heading, 0], ["curve", (heading + 1) % 4, 1]]:
			var ends := Kinds.ends(way[0], Vector2i.ZERO, way[1])
			var entry := Kinds.opposite(ends[way[2]])
			var far: Vector3i = ends[1 - way[2]]
			var cell := -Kinds.cell_ahead(entry)
			ways.append({"kind": way[0], "turn": way[1], "cell": cell, "cells": Kinds.cells(way[0], cell, way[1]),
				"step": Vector2i(far.x - entry.x, far.y - entry.y), "heading": far.z})
		all.append(ways)
	return all

## Returns null where no track can start. `others` are the strokes of the other fingers.
static func begin(on: Layout, at: Vector2, others := []) -> RefCounted:
	var stroke := new()
	stroke.layout = on
	stroke.from = at
	stroke.finger = at
	var is_bare := on.is_free(Vector2i(at.floor()))
	var in_use := others.map(func(other): return other.end())
	var nearest := Feel.REACH_END
	for end in on.open_ends() if is_bare else on.loose_ends():
		var distance := at.distance_to(Kinds.place_of(end) + Vector2(Kinds.STEPS[end.z]) / 2)
		if distance <= nearest and end not in in_use:
			nearest = distance
			stroke.start = end
			stroke.goes_on = true
	if stroke.goes_on:
		stroke._take_over(others)
	return stroke if stroke.goes_on or is_bare else null

## The line up to here becomes part of this stroke, as if the finger that drew it had never lifted.
func _take_over(others: Array) -> void:
	var held := {}
	for other in others:
		for entry in other.laid:
			held[entry[0]] = true
	var entry := layout.next(Kinds.opposite(start))
	while entry != Vector2i.ZERO and not held.has(entry.x):
		laid.append([entry.x, start])
		start = Kinds.opposite(layout.ends(entry.x)[1 if entry.y > 0 else 0])
		entry = layout.next(Kinds.opposite(start))
	laid.reverse()

## Someone has lifted this piece out of the line, and the stroke goes on with the part after it.
func lose(id: int) -> void:
	for i in laid.size():
		if laid[i][0] == id:
			start = laid[i][1]
			laid = laid.slice(i + 1)
			goes_on = true
			return

func end() -> Vector3i:
	return laid.back()[1] if laid else start

func move(to: Vector2) -> void:
	var before := finger
	for i in ceili(before.distance_to(to) / STRIDE):
		finger = finger.move_toward(to, STRIDE)
		_follow()

func _follow() -> void:
	if not is_drawing and from.distance_to(finger) < Feel.START:
		return
	is_drawing = true
	if laid.is_empty() and not goes_on:
		var travel := finger - from
		if travel.length() < Feel.START:
			return
		var heading := (0 if travel.x > 0 else 2) if absf(travel.x) > absf(travel.y) else (1 if travel.y > 0 else 3)
		var middle := Vector2i(from.floor()) * 2 + Vector2i.ONE - Kinds.STEPS[heading]
		start = Vector3i(middle.x, middle.y, heading)
	while _lay() or _take_back() or _turn_out():
		pass

func _lay() -> bool:
	var joint := end()
	var ahead := Kinds.cell_ahead(joint)
	var nearest := finger.distance_to(Kinds.place_of(joint)) - Feel.NEARER
	var best := {}
	for way in _ways[joint.z]:
		var distance := finger.distance_to(Kinds.place_of(_after(joint, way)))
		if distance <= nearest and way.cells.all(func(cell): return layout.is_free(ahead + cell)):
			nearest = distance
			best = way
	if best.is_empty():
		return false
	laid.append([layout.put(best.kind, ahead + best.cell, best.turn), _after(joint, best)])
	return true

func _take_back() -> bool:
	if laid.is_empty():
		return false
	var before: Vector3i = laid[-2][1] if laid.size() > 1 else start
	var distance := finger.distance_to(Kinds.place_of(end()))
	if distance > Feel.REACH_TAKE_BACK and layout.next(end()) != Vector2i.ZERO:
		return false
	if finger.distance_to(Kinds.place_of(before)) > distance - Feel.NEARER:
		return false
	if not layout.take(laid.back()[0]):
		return false
	laid.pop_back()
	if laid.is_empty():
		from = finger
		goes_on = layout.next(Kinds.opposite(start)) != Vector2i.ZERO
	return true

## Leads a line that has run into something, such as its own hook, out another way: takes up some pieces and lays one that ends nearer.
func _turn_out() -> bool:
	var distance := finger.distance_to(Kinds.place_of(end()))
	if distance <= Feel.LEFT_BEHIND or layout.next(end()) != Vector2i.ZERO:
		return false
	var ids := []
	for cut in range(1, mini(Feel.CLOSE_TAKE_BACK, laid.size() - 1) + 1):
		ids.append(laid[-cut][0])
		if layout.busy.has(laid[-cut][0]):
			return false
		var joint: Vector3i = laid[-cut - 1][1]
		var ahead := Kinds.cell_ahead(joint)
		var most := minf(distance, finger.distance_to(Kinds.place_of(joint))) - Feel.NEARER
		for way in _ways[joint.z]:
			if finger.distance_to(Kinds.place_of(_after(joint, way))) > most:
				continue
			if way.cells.all(func(cell): return layout.is_free(ahead + cell) or layout.owner_of(ahead + cell) in ids):
				for id in ids:
					layout.take(id)
				laid.resize(laid.size() - cut)
				return _lay()
	return false

static func _after(joint: Vector3i, way: Dictionary) -> Vector3i:
	return Vector3i(joint.x + way.step.x, joint.y + way.step.y, way.heading)

## What a lift would do now: {take: [ids], put: [[kind, cell, turn]]}, or nothing.
func plan() -> Dictionary:
	if not is_drawing or laid.is_empty() or layout.next(end()) != Vector2i.ZERO:
		return {}
	var goals := {}
	# An end that is blocked now may be free once some of the stroke is taken back.
	for loose in layout.loose_ends():
		if loose != end() and finger.distance_to(Kinds.place_of(loose)) <= Feel.REACH_CLOSE:
			goals[Kinds.opposite(loose)] = true
	var asked := [end(), layout.version, goals.keys(), laid.filter(func(entry): return layout.busy.has(entry[0]))]
	if asked != _planned_for:
		_planned_for = asked
		_plan = _find_plan(goals) if goals else {}
	return _plan

func close() -> bool:
	var found := plan()
	if found.is_empty():
		return false
	for id in found.take:
		layout.take(id)
	for piece in found.put:
		layout.put(piece[0], piece[1], piece[2])
	return true

func _find_plan(goals: Dictionary) -> Dictionary:
	var may_cut_start := goals.has(start)
	for cut in mini(Feel.CLOSE_TAKE_BACK, laid.size() - 1) + 1:
		for from_start in cut + 1 if may_cut_start else 1:
			var taken := laid.slice(0, from_start) + laid.slice(laid.size() - cut + from_start)
			var ids := taken.map(func(entry): return entry[0])
			if ids.any(func(id): return layout.busy.has(id)):
				continue
			var wanted := goals
			if from_start:
				wanted = {laid[from_start - 1][1]: true}
			var last: Vector3i = laid[laid.size() - cut + from_start - 1][1]
			# The game never adds more than the finger drew, or a short straight would become a loop.
			var found := _search(last, wanted, mini(Feel.CLOSE_PIECES, laid.size()), ids)
			if found:
				return {"take": ids, "put": found}
	return {}

func _search(first: Vector3i, goals: Dictionary, most: int, ignored: Array) -> Array:
	var seen := {first: true}
	# Each entry is a joint, the entry before it, how many pieces led to it, and the last of them.
	var queue := [[first, -1, 0, {}]]
	var at := 0
	while at < queue.size():
		var joint: Vector3i = queue[at][0]
		var count: int = queue[at][2]
		if goals.has(joint):
			return _pieces_to(queue, at)
		if count < most:
			var ahead := Kinds.cell_ahead(joint)
			for way in _ways[joint.z]:
				var after := _after(joint, way)
				if seen.has(after) or not _is_near(after, goals, most - count - 1):
					continue
				if way.cells.all(func(cell): return _can_use(ahead + cell, ignored, queue, at)):
					seen[after] = true
					queue.append([after, at, count + 1, way])
		at += 1
	return []

## No piece goes further than three half cells along an axis.
static func _is_near(joint: Vector3i, goals: Dictionary, pieces: int) -> bool:
	for goal in goals:
		if maxi(absi(goal.x - joint.x), absi(goal.y - joint.y)) <= pieces * 3:
			return true
	return false

func _can_use(cell: Vector2i, ignored: Array, queue: Array, at: int) -> bool:
	var owner := layout.owner_of(cell)
	if owner and owner not in ignored:
		return false
	while queue[at][1] >= 0:
		var before: int = queue[at][1]
		if cell - Kinds.cell_ahead(queue[before][0]) in queue[at][3].cells:
			return false
		at = before
	return true

func _pieces_to(queue: Array, at: int) -> Array:
	var found := []
	while queue[at][1] >= 0:
		var way: Dictionary = queue[at][3]
		at = queue[at][1]
		found.push_front([way.kind, Kinds.cell_ahead(queue[at][0]) + way.cell, way.turn])
	return found
