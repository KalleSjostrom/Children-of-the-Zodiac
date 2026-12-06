class_name ParticleSystemPacket
extends RefCounted
## Port of particleSystem.ParticleSystemPacket: a group of particle systems
## with individual start delays (ms).
##
## Step C of the battle, part 5 (docs/ARCHITECTURE.md section 15): the time
## of its systems (their delays, the steps of the original's 30 a second, the
## GPU systems' game time, the ready times) is its EffectPacket node's while a
## battle runs it: update makes the node (the battle's BattleEffects runs it)
## and steps it where the legacy stepped; draw reads the delays; release lets
## go of it when the packet leaves its list. The fields below keep the state
## while no node runs it.

var systems = []
var delays = {}
var answerdAlready: bool = false
var added: bool = false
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
##   boolean add()  [marks the packet as added, returns true]
func add(i = null, system = null, delay = null):
	if i == null:
		added = true
		return added
	if delay == null:
		# add(system, delay)
		systems.append(i)
		delays[i] = int(system)
	else:
		systems.insert(int(i), system)
		delays[system] = int(delay)

func draw(g):
	# TODO (original): called when systems.size() == 0...
	if systems.size() > 0: # Shouldn't be needed.
		if useStartStop:
			systems[0].start(g)
		for ps in systems:
			var delay: int = node.delay_of(ps) if node != null else delays[ps]
			if delay <= 0:
				ps.draw(g)
		if useStartStop:
			systems[systems.size() - 1].end(g)

## elaspsedTime in seconds (delays are in ms). The particles fade per update
## but move per second, so the port steps the systems as the original's real
## frame rate did (Values.originalFrameStep). Step C of the battle, part 5:
## the node takes the step (EffectPacket.step, for the frame's game time:
## elaspsedTime's in a seeded run), made at the first update; the battle's
## logic reads the waits right after.
func update(elaspsedTime):
	if node == null:
		_startNode()
	if node != null:
		node.step()


## The battle's effects run the packet's node from its state, which it takes
## back when the node goes.
func _startNode() -> void:
	var effects := BattleEffects.running()
	assert(effects != null, "ParticleSystemPacket: a packet steps in a battle")
	if effects == null:
		return
	node = effects.run_packet(systems, delays, stepTime)
	node.ended.connect(_nodeEnded)
	for ps in systems:
		ps.runOn(node)


## The packet leaves its list (dead, cleared, a new animation): its node goes.
func release() -> void:
	if node != null:
		node.free()


func _nodeEnded() -> void:
	for ps in systems:
		delays[ps] = node.delay_of(ps)
		ps.runEnded(node)
	stepTime = node.step_time()
	node = null

func isDestroyed():
	var destroyed: bool = true
	var i: int = 0
	while i < systems.size() and destroyed:
		destroyed = systems[i].isDestroyed()
		i += 1
	return destroyed

func isDead():
	var dead: bool = true
	var i: int = 0
	while i < systems.size() and dead:
		dead = systems[i].isDead()
		i += 1
	return dead

func isReady():
	if answerdAlready:
		return false
	var ready: bool = true
	var i: int = 0
	while i < systems.size() and ready:
		ready = systems[i].isReady()
		i += 1
	if ready:
		answerdAlready = true
	return ready

func getColor():
	return systems[0].getColor()

func isAdded():
	return added
