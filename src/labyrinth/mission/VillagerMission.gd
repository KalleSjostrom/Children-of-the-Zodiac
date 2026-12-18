class_name VillagerMission
extends Mission
## Port of labyrinth.mission.VillagerMission.

var string = "Rescued: "
const DONE_CRITERION = 4

func init(info):
	setDatabaseName(info[MissionFactory.DATABASE_NAME])
	if getStatus() == -1:
		setStatus(0)
	addTriggers(info)

func draw(st, alpha = null, angle = null, origin = null, lastOrigin = null):
	st.start_text()
	super.update()
	TextState.set_size(40)
	TextState.set_color(1)
	var status: int = getStatus()
	if isFinished(status):
		show_line(st, "Mission done!", int(800 + getXtrans() * 300))
	else:
		show_line(st, string + str(status) + "/" + str(DONE_CRITERION), int(800 + getXtrans() * 300))
	st.finish_text()

func initDraw(g: Graphics):
	pass

func isFinished(status):
	return status == DONE_CRITERION
