class_name Tutorial
extends RefCounted
## Port of menu.tutorial.Tutorial: a tutorial (book of chapters) loaded from a
## .tut file, shown once (status kept in the Database).

## Bridge (phase 3 step B): the UI node of the top layer.
const TUTORIAL_VIEW := "res://scenes/ui/Tutorial.tscn"
const IMAGE_HEIGHT = 260
const IMAGE_X = 240.0
var active: bool = false
var index: int = -1
var chapter = null
var loader = null
var book = {}
var title = null

func _init(name = null, alwaysShow = null) -> void:
	book = {}
	name = name.to_lower()
	var filename: String = name + ".tut"
	var status: int = Database.getStatusFor(filename)

	var exist: bool = status == 1
	if not exist and alwaysShow:
		exist = status == 2
	if exist:
		exist = GameResourceLoader.getResourceLoader().exists(Values.Tutorials + filename)
		if exist:
			loader = ColorTextLoader.new(int(IMAGE_X) + AbstractPage.xoffset, IMAGE_HEIGHT + 100)
			loader.parseFile(filename)
			book = loader.getBook()
			title = loader.getTitle()
			Database.addStatus(filename, 2)
			if status == 1:
				var cc = loader.getCurrentChapter()
				cc.addRow(true, 0, 0, "This information is now available in the menu.", null, null)
				cc.setSound(Chapter.LAST_PAGE, SoundMap.MENU_QUEST_LOG_ENTRY)
	setActive(exist)

func increment():
	index += 1
	chapter = book.get(index)
	return chapter != null

func setActive(active):
	self.active = active
	if active:
		crossedPressed()

func crossedPressed():
	chapter = book.get(index)
	var done: bool = chapter == null
	if not done:
		done = chapter.next()
	if done:
		chapter = null
	return done

## The page over the frame, on the drawing state st (a floor's door, the
## menu's tutorial page, the stores: g.state).
func drawTopLayer(st):
	if active and chapter != null:
		_show_page(st, false)


## The page in a battle's top layer, on the battle's drawing state (the top
## layer's next Tutorial node: BattleLayers.show_top).
func show_top_page(st: DrawState) -> void:
	if active and chapter != null:
		_show_page(st, true)


## Bridge (phase 3 step B, docs/ARCHITECTURE.md section 12): drawTopLayer's
## drawing without the drawing, on the drawing state st: the same state
## changes (fadeOldSchoolColor's colours and bind, the paper's bind, the font
## sizes, the text colours, startText and finishText; Row.place_rows), and
## the UI node scenes/ui/Tutorial.tscn shows the page where it would have
## been drawn: the frame's next on the UI layer (UiOrder.show), or in a
## battle's top layer (top: BattleLayers.show_top). The legacy drawing
## (--legacy=tutorials) is removed (closing phase 3, plan 8.4).
func _show_page(st: DrawState, top: bool) -> void:
	var mat := st.canvas_material()
	st.color = Color(1, 1, 1, .5)
	var dimTint := st.color
	st.skip_image(Fade.black_image())
	st.color = Color(1, 1, 1, 1)
	var x: int = int(IMAGE_X) + AbstractPage.xoffset
	var paperTint := st.color
	var paper := st.skip_image(AbstractPage.images[15])
	TextState.set_size(34)
	TextState.set_color(0)
	var l = chapter.getCurrentPage()
	st.start_text(1.0, 0.0)
	var titleColor := TextState.color_at(st.text_alpha)
	st.finish_text()
	TextState.set_size(26)
	var bold := TextState.bold()
	var rows := Row.place_rows(st, l)
	var view = BattleLayers.show_top(TUTORIAL_VIEW) if top else UiOrder.show(TUTORIAL_VIEW, UiOrder.UI)
	if view != null:
		view.show_page(dimTint, paper.getGodotTexture() if paper != null else null,
				Vector2i(x - 35, IMAGE_HEIGHT), paperTint, Dialog._text(title), titleColor,
				rows.words, rows.icons, mat, bold)
