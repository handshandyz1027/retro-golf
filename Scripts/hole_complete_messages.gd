extends RefCounted

# Pure message selection shared by the course and putting popups.
# Call once when the hole completes, never during drawing/layout.
static func select_message(strokes: int, par: int, putts: int, from_putting: bool) -> String:
	var difference: int = strokes - par
	# Preserve hole-in-one and eagle-or-better celebrations even with unusual putt data.
	if strokes == 1 or difference <= -2:
		return score_pool(strokes, par).pick_random()
	if from_putting and putts >= 3:
		return putting_pool(putts).pick_random()
	return score_pool(strokes, par).pick_random()

static func score_pool(strokes: int, par: int) -> Array[String]:
	if strokes == 1:
		return ["LEGENDARY!"]
	var difference: int = strokes - par
	if difference <= -3:
		return ["UNBELIEVABLE!"]
	match difference:
		-2:
			return ["INCREDIBLE SHOT!"]
		-1:
			return ["NICE SHOOTING!"]
		0:
			return ["SOLID HOLE!"]
		1:
			return ["NOT OUR BEST WORK.","WE'LL TAKE IT.","COULD'VE BEEN A PAR.","SEEN WORSE.","A LITTLE UNTIDY."]
		2:
			return ["THAT GOT AWAY FROM US.","LET'S NOT DWELL ON THAT.","NOT EXACTLY A CLINIC.","PUT THAT ONE BEHIND US.","THAT'S GOLF, I GUESS."]
		3:
			return ["LET'S KEEP THAT BETWEEN US.","NO NEED TO TELL ANYONE.","THE SCORECARD DOESN'T LIE.","THAT WAS EXPENSIVE.","WE'VE ALL BEEN THERE. SORT OF."]
		4:
			return ["BEST NOT TO DISCUSS IT.","WE CAN DELETE THAT, RIGHT?","THAT'S A LOT OF STROKES.","A MOMENT OF SILENCE.","JUST SIGN THE CARD."]
		_:
			return ["MAYBE DON'T POST THIS ONE.","THE HANDICAP COMMITTEE CALLED.","WE'RE STILL COUNTING?","LET'S JUST MOVE ON.","THAT'S ENOUGH OF THAT."]

static func putting_pool(putts: int) -> Array[String]:
	var messages: Array[String] = []

	match putts:
		0:
			messages = [
				"NO PUTTS NEEDED!",
				"STRAIGHT INTO THE CUP!",
				"WHAT A SHOT!"
			]

		1:
			messages = [
				"PUTTING WIZARD!",
				"DRAINED IT!",
				"ONE AND DONE!",
				"THE PUTTER IS HOT!"
			]

		2:
			messages = [
				"TEXTBOOK TWO-PUTT!",
				"NICE AND EASY!",
				"JOB DONE!"
			]

		3:
			messages = [
				"THREE PUTTS. ONE BROKEN DREAM.",
				"YOU PAID FOR THE WHOLE GREEN, HUH?",
				"THAT WAS THE SCENIC ROUTE.",
				"THE CUP WASN'T GOING ANYWHERE.",
				"SOMEBODY NEEDS A PUTTING LESSON."
			]

		4:
			messages = [
				"YOUR PUTTER HAS REQUESTED A TRADE.",
				"HAVE YOU CONSIDERED MINI GOLF?",
				"EVEN THE FLAG IS EMBARRASSED.",
				"THAT'S A LOT OF WORK FOR ONE HOLE.",
				"PUTTER'S BROKEN!"
			]

		_:
			messages = [
				"THE NEXT GROUP IS PLAYING THROUGH.",
				"ARE YOU PUTTING WITH A POOL NOODLE?",
				"THE GROUNDS CREW WANTS THEIR GREEN BACK.",
				"AT THIS POINT, JUST PICK IT UP.",
				"THE CUP HAS FILED A RESTRAINING ORDER.",
				"YOU MIGHT QUALIFY FOR OVERTIME."
			]

	return messages
