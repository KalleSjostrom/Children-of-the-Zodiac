class_name WeatherSnowSystem
extends WeatherSystem
## Port of weather.SnowSystem: the snow in the labyrinths.


func getParticle():
	return WeatherSnowParticle.new()


func getTextureName():
	return "snowparticle.png"


func getNumberOfParticles():
	return 10000


func setup(st: BattleDrawState):
	st.alpha_test = true
	st.set_alpha_greater(0)


func getForce():
	return [0.0, -0.003, 0.0]
