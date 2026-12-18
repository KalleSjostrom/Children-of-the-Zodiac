extends Node2D
## Visual test of the OpenGL emulation's 2D (Graphics/GLBackend; its 3D
## part, the lights and the fog went with phase 5's dungeon part: no game
## mode draws 3D through it). Run with
##   godot --path . res://tools/RenderTest.tscn -- --out=<png>
## It draws a few frames and saves a screenshot.

var backend: GLBackend
var g: Graphics
var frame := 0
var out := "user://render_test.png"
var label_img: Image


func _exit_tree() -> void:
	backend.free_all()


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--out="):
			out = String(a).substr(6)
	backend = GLBackend.new(self)
	g = Graphics.new(backend)
	GameEventListener.g = g
	label_img = GraphicHelp.createImage(256, 64)
	var ig := ImageGraphics.new(label_img)
	ig.setColor(Color(0.2, 0.2, 0.6, 0.8))
	ig.fillRect(0, 0, 256, 64)
	ig.setColor(JColor.YELLOW)
	ig.setFont(Values.getFont(Values.BOLD, 30))
	ig.drawString("HP 123/456", 10, 42)


func _process(delta: float) -> void:
	frame += 1
	backend.begin_frame()
	g.beginFrame(false)
	# 2D background
	g.setColor(1)
	g.drawImage(Values.TitleImages + "GameOverKin.jpg", 0, 0)
	g.drawImage(Values.TitleImages + "loggatext.png", 300, 20, 0.5)
	# Additive image
	g.setBlendFunc(Graphics.GL_ONE)
	g.drawImage(Values.Cards + "back.png", 40, 300)
	g.setBlendFunc(Graphics.GL_ONE_MINUS_SRC_ALPHA)
	# Half transparent tinted image with translation/scale
	g.push()
	g.translate(800, 300, 0)
	g.scale(0.5)
	g.setImageColor(1, 0.3, 0.3, 0.6)
	g.drawImage(Values.Cards + "back.png", 0, 0)
	g.pop()
	g.setColor(1)
	# Text
	g.setFontSize(40)
	Graphics.setTextColor(JColor.white)
	g.drawWithShadow("Children of the Zodiac", 280, 200)
	g.setFontSize(24)
	g.drawSingleCenteredText("Centered text 24", 240, 1, 1)
	# Image painted with ImageGraphics
	g.drawImage(label_img, 700, 650)

	# A second layer of 2D.
	g.setFontSize(30)
	Graphics.setTextColor(JColor.orange)
	g.drawString("2D overlay (chunks: %d)" % backend.stats_chunks, 20, 740)
	g.drawImage(label_img, 700, 650)
	g.setBlendFunc(Graphics.GL_ONE)
	g.drawImage(Values.Cards + "back.png", 40, 450)
	g.setBlendFunc(Graphics.GL_ONE_MINUS_SRC_ALPHA)
	g.push()
	g.translate(850, 450, 0)
	g.scale(0.5)
	g.setImageColor(1, 0.3, 0.3, 0.6)
	g.drawImage(Values.Cards + "back.png", 0, 0)
	g.pop()
	g.setColor(1)
	g.fadeOldSchool(0.8)
	backend.end_frame()

	if frame == 20:
		var img := get_viewport().get_texture().get_image()
		img.save_png(out)
		print("saved ", out)
		get_tree().quit()
