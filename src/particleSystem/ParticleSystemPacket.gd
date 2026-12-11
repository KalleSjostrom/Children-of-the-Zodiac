class_name ParticleSystemPacket
extends RefCounted
## Port of particleSystem.ParticleSystemPacket: a group of particle systems
## with individual start delays (ms).
##
## Step C of the battle, part 5 (docs/ARCHITECTURE.md section 15): the time
## of its systems (their delays, the steps of the original's 30 a second, the
## GPU systems' game time, the ready times) is its EffectPacket node's while a
## battle runs it: startNode makes the node when the packet joins its list
## (the battle's BattleEffects runs it), update steps it where the legacy
## stepped, draw reads the delays, release lets go of it when the packet
## leaves its list. The fields below keep the state while no node runs it.
## Part 7: the battle waits on the node's signals (impact, ready_for_next,
## finished), not on reads of the packet (isDestroyed, isReady, isDead).

var systems = []
var delays = {}
var useStartStop: bool = false
# Not in Java: milliseconds not yet simulated (see update).
var stepTime: float = 0.0
## The node that runs the packet (update) until release or its battle's end;
## null otherwise.
var node: EffectPacket = null

## Java overloads: ParticleSystemPacket() [= true] and (boolean useStartStop).
func _init(p_useStartStop = null) -> void:
	useStartStop = true if p_useStartStop == null else bool(p_useStartStop)

## Java overloads:
##   add(ParticleSystem system, int delay)
##   add(int i, ParticleSystem system, int delay)
## (boolean add(), which marked the packet's impact as handled, is the node's
## impact signal since step C of the battle, part 7.)
func add(i = null, system = null, delay = null):
	if delay == null:
		# add(system, delay)
		systems.append(i)
		delays[i] = int(system)
	else:
		systems.insert(int(i), system)
		delays[system] = int(delay)

## Draws the systems (in a battle, from the identity: BattleDrawState st).
func draw(st: BattleDrawState):
	# TODO (original): called when systems.size() == 0...
	if systems.size() > 0: # Shouldn't be needed.
		if useStartStop:
			systems[0].start(st)
		for ps in systems:
			var delay: int = node.delay_of(ps) if node != null else delays[ps]
			if delay <= 0:
				ps.draw(st)
		if useStartStop:
			systems[systems.size() - 1].end(st)

## elaspsedTime in seconds (delays are in ms). The particles fade per update
## but move per second, so the port steps the systems as the original's real
## frame rate did (Values.originalFrameStep). Step C of the battle, part 5:
## the node takes the step (EffectPacket.step, for the frame's game time:
## elaspsedTime's in a seeded run) and emits the waits' signals.
func update(elaspsedTime):
	assert(node != null, "ParticleSystemPacket: a packet steps on its node (startNode)")
	if node != null:
		node.step()


## The packet joins a battle's list (BattleAnimation, BattleEnemy): the
## battle's effects run its node from its state, which it takes back when the
## node goes; the list's owner connects to the node's waits.
func startNode() -> EffectPacket:
	var effects := BattleEffects.running()
	assert(effects != null, "ParticleSystemPacket: a packet steps in a battle")
	if effects == null:
		return null
	node = effects.run_packet(systems, delays, stepTime)
	node.ended.connect(_nodeEnded)
	for ps in systems:
		ps.runOn(node)
	return node


## The packet leaves its list (dead, cleared, a new animation): its node goes
## (after its step, not in its signals: the list's owner marks it there).
func release() -> void:
	if node != null:
		node.free()


func _nodeEnded() -> void:
	for ps in systems:
		delays[ps] = node.delay_of(ps)
		ps.runEnded(node)
	stepTime = node.step_time()
	node = null

func getColor():
	return systems[0].getColor()
