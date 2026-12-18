class_name Dialog
extends RefCounted
## Port of villages.utils.Dialog: manages a dialog between player and
## villager. A singleton (Dialog.getDialog()).
##
## Bridge (phase 3 step B, docs/ARCHITECTURE.md section 12): the dialog box
## and the message box are UI nodes (scenes/ui/Dialog.tscn, SignBox.tscn).
## Each draw method hands its node what it would have drawn, where it would
## have drawn it (UiOrder.show), with the state changes its drawing made
## (the font size, the colours, the bound textures; the shown image's alpha
## still steps here). The legacy drawing (--legacy=dialog, the layout tables
## xs, ys, handX and handY) is removed (closing phase 3, plan 8.4).

const DIALOG_VIEW := "res://scenes/ui/Dialog.tscn"
const SIGN_VIEW := "res://scenes/ui/SignBox.tscn"

const FIRST = 0
const SECOND = 1
static var dialog = null
var dialogSec = null
static var DIALOG_1: String = ImageHandler.addPermanentlyLoadNow(
		Values.MenuImages + "dialog/dialog1.png")
static var DIALOG_2: String = ImageHandler.addPermanentlyLoadNow(
		Values.MenuImages + "dialog/dialog2.png")
var hand = ""
var alternatives = null
var index: int = 0
var xChoice: int = 0
var yChoice: int = 0
var secondHasBeenShown: bool = false
var end: bool = false
var responses = null
var questionNumer: int = 0
var input: int = 0
var current: int = 0
var inputNr = [0, 0, 0, 0]
var alpha: float = 0.0
var speed: float = 0.03

func _init() -> void:
	hand = MenuHand.handRight


## Gets the dialog object (singleton; created on first use).
static func getDialog():
	if dialog == null:
		dialog = Dialog.new()
	return dialog


## Resets the internal values for drawing back to default.
func resetDialog():
	secondHasBeenShown = false
	end = false
	input = 0
	index = 0
	inputNr = [0, 0, 0, 0]
	alternatives = null
	current = 0
	xChoice = 0
	yChoice = 0


## Moves the pointer hand, if the current dialog is a question.
func move(i):
	if dialogSec[index].isInputQ():
		moveInputQ(i)
	else:
		moveQuestion(i)


func moveInputQ(i):
	xChoice = -1
	if i == GameMode.UP or i == GameMode.DOWN:
		inputNr[current] += 1 if i == GameMode.UP else -1
		inputNr[current] = (inputNr[current] + 10) % 10
	else:
		if i == GameMode.RIGHT:
			current += 1
		else:
			current -= 1
		current = (current + 4) % 4


func moveQuestion(i):
	if isQuestion():
		if i == GameMode.UP or i == GameMode.UP + 2:
			yChoice = absi(yChoice - 1)
			if alternatives[xChoice + yChoice * 2] == " ":
				yChoice = absi(yChoice - 1)
		else:
			xChoice = absi(xChoice - 1)
			if alternatives[xChoice + yChoice * 2] == " ":
				xChoice = absi(xChoice - 1)


func isQuestion():
	# dialogSec is null before the first dialog is set (e.g. pressing cross
	# on a trigger door whose dialog was shown in an earlier visit).
	return dialogSec != null and index < dialogSec.size() and dialogSec[index].question


func isFinished():
	if alpha > 0:
		if alpha >= 2:
			speed = -speed
		return false
	elif dialogSec != null and index < dialogSec.size() - 1 and not end:
		var DS = dialogSec[index]
		end = DS.end
		if not end:
			index += 1
		if not dialogSec[index].first and not secondHasBeenShown:
			secondHasBeenShown = true
		return end
	return true


func checkIsFinished():
	return not (index < dialogSec.size() - 1 and not end)


## Java overloads: setDS(ArrayList<DialogSequence> ds, HashMap responses) and
## setDS(DialogSequence ds).
func setDS(ds, responses = null):
	if not (ds is Array):
		var list := []
		list.append(ds)
		setDS(list, null)
		return
	resetDialog()
	dialogSec = ds
	self.responses = responses


## Java overloads: draw(Graphics g) and
## draw(g, boolean first, String name, String fl, String sl, boolean small).
## (The private draw(g, String name, String fl, String sl, int pos, boolean
## small) drew the latter's lines; it went with the legacy drawing.)
func draw(st, first = null, name = null, fl = null, sl = null, small = null):
	if first == null and name == null and fl == null:
		_drawCurrent(st)
	else:
		_drawDialog(st, first, name, fl, sl, small)


## Java: draw(Graphics g).
func _drawCurrent(st) -> void:
	var DS = dialogSec[index]
	if DS.inputQ:
		drawInputQuestion(st, DS)
		questionNumer = DS.questionNr
	elif DS.question and not end:
		_drawQuestion(st, DS.first, DS.alternatives)
		questionNumer = DS.questionNr
	elif DS.getGift() != null:
		drawGift(st, DS)
	elif DS.image:
		st.color = Color(1, 1, 1, alpha)
		# Drawn above the screen (y -384 to -192): nothing shows.
		st.skip_image(Fade.black_image())
		if speed > 0 and alpha <= 2:
			alpha += speed
		elif speed < 0 and alpha >= 0:
			alpha += speed
			if alpha <= 0:
				alpha = 0.0
				isFinished()
		st.color = Color(1, 1, 1, alpha - 1)
		_show_image(st, DS.getImage())
	else:
		_drawDialog(st, DS.first, DS.name, DS.firstLine, DS.secondLine, DS.whisper)


func drawInputQuestion(st, ds):
	input = inputNr[0] * 1000 + inputNr[1] * 100 + inputNr[2] * 10 + inputNr[3]
	xChoice = -1
	TextState.set_size(26)
	_show_input_question(st, ds)


## Draws the current dialog in the sequence as a message.
func drawAsMessage(st):
	var DS = dialogSec[index]
	drawMessages(st, DS.firstLine, DS.secondLine, true)


## Java: draw(Graphics g, boolean first, String name, String fl, String sl, boolean small).
func _drawDialog(st, first: bool, name, fl, sl, small) -> void:
	var fontSize: int = TextState.size
	if fontSize != 30:
		TextState.set_size(30)
	TextState.set_color(JColor.black)
	_show_dialog(st, first, name, fl, sl, small)
	if fontSize != 30:
		TextState.set_size(fontSize)


## Draws a message, like "The door is closed". If the second line equals ""
## the first line is centered in height.
func drawMessages(st, fl, sl, loadIdent):
	if loadIdent:
		st.view = Transform3D.IDENTITY
		st.set_additive(false)
		st.set_alpha_greater(0.1)
	TextState.set_color(JColor.black)
	_show_messages(st, fl, sl)


func drawGift(st, ds):
	if ds.getName() != null and ds.getName().strip_edges() != "":
		Dialog.getDialog().draw(st, ds.first, ds.name, ds.firstLine, ds.secondLine, ds.whisper)
	else:
		Dialog.getDialog().drawMessages(st, ds.firstLine, ds.secondLine, true)
	var content = ds.getGift().getContent()
	if content != null:
		if content is Card:
			DeckPage.drawCardInfo(st, content, 530)


## Java: static drawGift(Graphics g, String first, String second, Loot l).
static func drawGiftStatic(st, first, second, l):
	Dialog.getDialog().drawMessages(st, first, second, true)
	var content = l.getContent()
	if content != null:
		if content is Card:
			DeckPage.drawCardInfo(st, content, 530)


## Java: private drawQuestion(Graphics g, boolean first, String[] alt). (The
## public drawQuestion with a title had no caller; it went with the legacy
## drawing.)
func _drawQuestion(st, first, alt) -> void:
	alternatives = alt
	TextState.set_size(26)
	_show_question(st, alt)


func shouldTrigger():
	return not end


func loadResponse():
	var idx: int
	if xChoice == -1:
		if questionNumer == input:
			idx = input
		else:
			idx = 0
	else:
		idx = questionNumer + (xChoice + yChoice * 2) + 1
		var ds = dialogSec[self.index]
		var priceChoices = ds.getPrices()
		var gold: int = Load.getPartyItems().getGold()
		var i: int = xChoice + yChoice * 2
		var p: int = priceChoices[i]
		if p > 0 and p > gold:
			idx = questionNumer + 5
	var r = responses.get(idx)
	var res := []
	for i in range(r.size()):
		res.append(r[i])
	for i in range(self.index + 1, dialogSec.size()):
		res.append(dialogSec[i])
	res.insert(0, dialogSec[self.index])
	self.index = 0
	dialogSec = res


func getGift():
	return dialogSec[index].getGift()


func getTriggers():
	return dialogSec[index].getTriggers()


func getBeforeTriggers():
	return dialogSec[index].getBeforeTriggers()


func getTriggerAdds():
	return dialogSec[index].getTriggerAdds()


func getTakeName():
	return dialogSec[index].takeName


func getTakeAmount():
	return dialogSec[index].takeAmount


func _to_string():
	return str(dialogSec[index].firstLine)


func getCurrentAlternative():
	return null if alternatives == null else alternatives[xChoice + yChoice * 2]


# Bridge (phase 3 step B): the draw methods without the drawing, on the
# drawing state st (phase 5's UI part: a floor's or a boss area's own, g.state
# in every other mode). Each makes the state changes of the drawing it
# replaces in the same order (drawImage binds its texture: DrawState.skip_image;
# drawString leaves setColor(color); startText and finishText run) and hands
# the UI node what it would have drawn: the colours (images take the current
# colour, text the text colour; drawMultiString's alpha is startText's), the
# material of the 2D state and the font.

## _drawDialog without the legacy drawing (of its lines too): a speech on the paper
## of its side.
func _show_dialog(st, first: bool, name, fl, sl, small) -> void:
	var tint: Color = st.color
	var mat = st.canvas_material()
	if first:
		if secondHasBeenShown:
			st.skip_image(DIALOG_2)
		st.skip_image(DIALOG_1)
	else:
		st.skip_image(DIALOG_1)
		st.skip_image(DIALOG_2)
	var pos: int = FIRST if first else SECOND
	var speaker := ""
	var speakerColor: Color = TextState.color_at(1.0)
	if name != null and name != "":
		speaker = str(name) + ":"
		st.set_grey(st.grey)
	var size: int = 24
	TextState.set_size(size if small else size + 6)
	var lines := PackedStringArray([_text(fl), _text(sl)])
	var lineColor: Color
	if sl == "" and (name == null or name == ""):
		lineColor = TextState.color_at(1.0)
		lines[1] = ""
		if fl != null:
			st.set_grey(st.grey)
	else:
		st.start_text()
		lineColor = TextState.color_at(st.text_alpha)
		st.finish_text()
	var view = UiOrder.show(DIALOG_VIEW, UiOrder.UI)
	if view == null:
		return
	view.begin(mat, TextState.bold())
	view.show_papers(pos, secondHasBeenShown or not first, tint)
	view.show_speech(pos, speaker, speakerColor, lines, lineColor, true if small else false)


## _drawQuestion without the drawing: the alternatives on paper 1, the hand
## at the choice.
func _show_question(st, alt) -> void:
	var tint: Color = st.color
	var mat = st.canvas_material()
	if secondHasBeenShown:
		st.skip_image(DIALOG_2)
	st.skip_image(DIALOG_1)
	st.start_text()
	var color: Color = TextState.color_at(st.text_alpha)
	st.finish_text()
	var handTint: Color = st.color
	st.skip_image(hand)
	var view = UiOrder.show(DIALOG_VIEW, UiOrder.UI)
	if view == null:
		return
	view.begin(mat, TextState.bold())
	view.show_papers(FIRST, secondHasBeenShown, tint)
	view.show_question(PackedStringArray([_text(alt[0]), _text(alt[1]), _text(alt[2]),
			_text(alt[3])]), color, Vector2i(xChoice, yChoice), handTint)


## drawInputQuestion without the drawing (after its state changes): the
## title, the digits, the hand at the current digit.
func _show_input_question(st, ds) -> void:
	var tint: Color = st.color
	var mat = st.canvas_material()
	if secondHasBeenShown:
		st.skip_image(DIALOG_2)
	st.skip_image(DIALOG_1)
	st.start_text()
	var color: Color = TextState.color_at(st.text_alpha)
	st.finish_text()
	var handTint: Color = st.color
	st.skip_image(hand)
	var view = UiOrder.show(DIALOG_VIEW, UiOrder.UI)
	if view == null:
		return
	view.begin(mat, TextState.bold())
	view.show_papers(FIRST, secondHasBeenShown, tint)
	view.show_input(_text(ds.name), PackedInt32Array(inputNr), color, current, handTint)


## drawCenteredImage(name, 0) without the drawing: the shown image.
func _show_image(st, name) -> void:
	var tint: Color = st.color
	var mat = st.canvas_material()
	var t = st.skip_image(name)
	if t == null:
		return
	var view = UiOrder.show(DIALOG_VIEW, UiOrder.UI)
	if view == null:
		return
	view.begin(mat, TextState.bold())
	view.show_image(t.getGodotTexture(), tint)


## drawMessages without the drawing (after its state changes): the message
## box.
func _show_messages(st, fl, sl) -> void:
	var tint: Color = st.color
	var mat = st.canvas_material()
	st.skip_image(DIALOG_1)
	TextState.set_size(MenuValues.MENU_FONT_SIZE_LARGE)
	st.start_text()
	var color: Color = TextState.color_at(st.text_alpha)
	st.finish_text()
	var view = UiOrder.show(SIGN_VIEW, UiOrder.UI)
	if view == null:
		return
	view.show_message(_text(fl), _text(sl), sl == "", color, tint, mat, TextState.bold())


## A drawn string as the node shows it: drawString and drawMultiString draw
## nothing for null.
static func _text(s) -> String:
	return "" if s == null else str(s)
