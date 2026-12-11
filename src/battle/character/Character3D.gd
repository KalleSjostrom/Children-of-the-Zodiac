class_name Character3D
extends Creature3D
## Port of battle.character.Character3D: a party character in the 3D battle.
## It shows information about HP and progress.

var character = null
## Java: static final BufferedImage imW (created lazily, see _getImW()).
static var imW = null


func _init(side = null, c = null) -> void:
	super(side, c)
	setImage(c.getImage())
	character = c
	if character.get2DDeck() == null:
		var deck := GLDeck.new()
		deck.setDeck(character.getDeck(), Character.HAND_SIZE)
		var glWeapon := GLWeapon.new(character)
		deck.setWeaponDeck(glWeapon)
		deck.shuffleAndDeal()
		character.set2DDeck(deck)


static func _getImW() -> Image:
	if imW == null:
		imW = GraphicHelp.getImage(1, 1, JColor.WHITE)
	return imW


## Sets the given image as the texture drawn next to the creature.
func setImage(type, elem = null):
	super.loadTexture(type, 0)
	setSize(0, BattleValues.CREATURE_SCALE)


## Initiates the graphics of the character's deck if needed.
func initCreature(st: BattleDrawState):
	var deck = character.get2DDeck()
	if deck.getNeedUpdate():
		deck.initDraw(st)
		deck.setNeedUpdate(false)


## Draws the character if it is not hidden (see setHideTimer()), else after a
## critical hit the red screen (_show_red_screen), after which the row's
## later members are drawn from the identity.
func draw_at(st: BattleDrawState, mv: Transform3D) -> Transform3D:
	if isVisible():
		var m := mv
		if creature.hasTurn():
			m = BattleDrawState.scaled(BattleDrawState.moved(m, -0.03, -0.02, 0), SCALE)
		super.draw_at(st, m)
	else:
		if criticalHit:
			_show_red_screen(st)
			return Transform3D.IDENTITY
	return mv


## The red screen (Java: loadIdentity, setImageColor(.7, 0, 0, .5),
## drawImage(imW, 0, 0)): the colour, the white image bound and the texture
## coordinate its quad leaves (BattleDrawState.skip_image), and the quad
## drawImage draws (GameTexture.drawPart's corners, glVertex2i at z 0 under
## the 3D projection: behind the near plane, so it never shows) at the
## identity, shown by the PanelQuad in its batch's slot.
func _show_red_screen(st: BattleDrawState) -> void:
	st.color = Color(0.7, 0, 0, 0.5)
	var t: GameTexture = st.skip_image(_getImW())
	if t == null:
		return
	var tc = t.getImageTexCoords()
	var w: int = t.getWidth()
	var h: int = t.getHeight()
	BattleLayers.show_quad([get_instance_id(), &"red"], st.quad(Transform3D.IDENTITY,
			PackedVector3Array([Vector3(0, h, 0), Vector3(w, h, 0), Vector3(w, 0, 0), Vector3(0, 0, 0)]),
			PackedVector2Array([Vector2(tc.left(), tc.bottom()), Vector2(tc.right(), tc.bottom()),
				Vector2(tc.right(), tc.top()), Vector2(tc.left(), tc.top())])))


## Draws the name and life of the character on the info image.
func drawInfo(g):
	var c: Color = JColor.WHITE if character.isAlive() else JColor.RED

	GraphicHelp.drawStringWithBlackFrame(g, getName(), 5, 50, 40, c, 3, Values.BOLD)
	GraphicHelp.drawStringWithBlackFrame(g, "Elem:", 5, 100, 26, c, 3, Values.BOLD)

	var hp: float = creature.getAttribute(Creature.HP)
	var max_: float = creature.getAttribute(Creature.MAX_HP)
	if hp / max_ < 0.2:
		c = JColor.RED
	var s: String = character.getLife()
	var life: String = "Dead" if hp == 0 else s
	GraphicHelp.drawStringWithBlackFrame(g, life, 5, 139, 30, c, 3, Values.BOLD)


## The Java drawImage (the portrait, drawTex) at mv: its quad to the
## PanelQuad in its slot.
func _show_image(st: BattleDrawState, mv: Transform3D) -> void:
	if texture[0] != null:
		BattleLayers.show_quad([get_instance_id(), &"image"],
				st.tex_quad(mv, texture[0].getTexture(), coordList[0]))
