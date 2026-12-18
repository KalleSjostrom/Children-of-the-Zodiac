class_name Fade
extends Control
## The fade over the frame (phase 3 step B, docs/ARCHITECTURE.md section 12),
## on the Transition layer: the quad of the legacy Graphics.fadeOldSchool, a
## colour (fade to black or white) or the image of setFadeImage, at the alpha
## 1 - fade value of the frame. The legacy Fadeable keeps the fade value and
## its timing; the frame's drawing hands this node the quad
## (DrawState.show_fade) where it would have drawn it.
##
## The fade state every mode shares (phase 5's UI part, decision 2; it was
## Graphics' static state): the fade mode and its images.

const TO_BLACK := 0
const TO_WHITE := 1
const TO_IMAGE := 2
const VIEW := "res://scenes/ui/Fade.tscn"

## The fade mode (TO_BLACK, TO_WHITE or TO_IMAGE), and the image of
## TO_IMAGE.
static var mode := TO_BLACK
static var image_name := ""
## The colour of setFadeColor (a cutscene's): the fade's colour, its alpha
## the fade's.
static var colour := Color(1, 1, 1, 1)
static var _black: Image = null
static var _white: Image = null

@onready var _colour: ColorRect = $Colour
@onready var _image: TextureRect = $Image


## setFadeImage: a fade mode (TO_BLACK, TO_WHITE), or an image's path (the
## mode TO_IMAGE).
static func set_image(image) -> void:
	if image is String:
		mode = TO_IMAGE
		image_name = image
	else:
		mode = int(image)


## The black and the white fade images (Java's Graphics.fadeImage and
## whiteFadeImage: 0.125 by 0.125, drawn 8 times their size).
static func black_image() -> Image:
	if _black == null:
		_black = GraphicHelp.getImage(0.125, 0.125, Color.BLACK)
	return _black


static func white_image() -> Image:
	if _white == null:
		_white = GraphicHelp.getImage(0.125, 0.125, Color.WHITE)
	return _white


## The image the fade mode draws (an Image, or the path of TO_IMAGE's), or
## null for an unknown mode.
static func image_now() -> Variant:
	match mode:
		TO_WHITE:
			return white_image()
		TO_BLACK:
			return black_image()
		TO_IMAGE:
			return image_name
	return null


## A colour over the whole screen (its alpha the fade's); mat is the material
## of the legacy drawing (its blending and alpha test,
## DrawState.canvas_material).
func show_colour(colour: Color, mat: Material) -> void:
	material = mat
	_image.visible = false
	_colour.visible = true
	_colour.color = colour


## An image at the top left corner, in tint (its alpha the fade's).
func show_image(texture: Texture2D, tint: Color, mat: Material) -> void:
	material = mat
	_colour.visible = false
	_image.visible = true
	_image.texture = texture
	_image.self_modulate = tint
