class_name InventorySave
extends Inventory
## Port of labyrinth.inventory.Save: a save point in the labyrinth. Arriving
## at it cures the party and shuffles the decks.
##
## Port note: draw(gl, dir = null) with dir != null is Java's
## Save.draw(Graphics g, int dir) (dir is the player angle; Graph calls it
## for save points). dir == null is the inherited Inventory.draw(Graphics).

var save = null


func _init(n = null, dir = null) -> void:
	super(n, dir, 0, "", 0)


func initDraw():
	save = SaveSystem.new(node.getPos().getX(), node.getPos().getZ())


func activate(labyrinth):
	pass


func arrive(labyrinth):
	labyrinth.drawDialog("Your hp is restored and your deck is shuffled!", "Enter the menu to save the game.")
	SoundPlayer.playSound(SoundMap.LABYRINTH_SAVE_PLACE)
	Load.cureParty(1)
	Load.shuffleAllDecks()


## Phase 2 step B and phase 5's dungeon part: the legacy draw(g, dir) as a
## twin (Inventory.place_view): the particles move (SaveSystem.update) and
## the state of their GPU node is placed (SaveSystem.place_particles), with
## the floor's drawing state unlit meanwhile; "particles" holds it.
func place_view(st: BattleDrawState, dir = null):
	if dir == null:
		return super.place_view(st)
	st.lit = false
	save.update()
	var particles: Dictionary = save.place_particles(st, dir)
	st.lit = true
	return {"visible": true, "particles": particles}


func setSettings():
	scale = BattleValues.CARD_SCALE
	zOff = 1.99


func getMapImage():
	return LabyrinthMap.save[0]


func isPassable(dir):
	return true


func isPassableOnThis(dir):
	return isPassable(dir)


func isDirectedTowards(dir):
	return true


func shouldDrawWhenOnlySeen():
	return false


func useMaterial():
	return true
