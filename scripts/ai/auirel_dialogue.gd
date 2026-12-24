class_name AuirelDialogue
extends RefCounted
## Every spoken line of the Auirel cast. Actors step through a list in order, so
## asking twice gives a new answer and nobody repeats themselves straight away.

const GREETINGS: Dictionary[StringName, Array] = {
	&"salesman": ["Take a look at this one.", "Eighteen karat. Hold it to the light.",
		"That tray came in this morning.", "Looking for yourself, or for someone special?"],
	&"assistant": ["Hello! Let me know if I can help.", "The ring islands are my favourite.",
		"We gift-wrap for free.", "Shall I check your size?"],
	&"boss": ["My staff will look after you.", "I don't discuss business out here.",
		"You like nice things? So do I.", "Touch nothing in this office."],
	&"bouncer": ["Welcome. Take your time inside.", "Doors stay open till seven.", "Keep it calm in there."],
	&"bouncer2": ["Welcome. Take your time inside.", "Bags stay where I can see them.", "Quiet day. Let's keep it that way."],
	&"security": ["Everything in order?", "Staff only past this point.", "Cameras cover every corner. Just so you know."],
	&"officer": ["Good afternoon.", "Mind the traffic at the crossing.", "See anything odd, you tell me."],
	&"citizen": ["Hey there.", "Best coffee's two streets over.", "That shop? Way out of my budget.",
		"Traffic's awful today, isn't it?"],
	&"citizen2": ["Hi! Love the jacket.", "I only came for the window displays.", "Is it me, or is that ring huge?",
		"One more shop and I'm done. Promise."],
	&"elderly_man": ["Good day to you.", "This was all bakeries once.", "The pigeons know me by name.",
		"In my day we locked our doors at six."],
	&"jogger": ["Can't stop, heart rate!", "Third lap. Don't ask.", "Watch the kerb, it bites."],
	&"office_worker": ["Sorry, I'm on a call in two minutes.", "Is that clock right?",
		"If my boss asks, I was at lunch.", "Taxis never come when you need one."],
	&"courier": ["Parcel for number twelve. Is that you?", "Eleven stops to go.", "Careful, this one's fragile."],
	&"accountant_harold": ["The books balance. Mostly.", "Please, not while I'm counting."],
	&"accountant_nina": ["Receipts go in the tray.", "You're not on my list."],
	&"accountant_victor": ["Numbers don't lie. People do.", "Four hundred and... now I've lost it."],
}
const MASKED: Dictionary[StringName, Array] = {
	&"salesman": ["Sir, could you... take that off, please?"],
	&"assistant": ["Is that... a costume?"],
	&"boss": ["Bold. Coming here with your face covered."],
	&"bouncer": ["Mask off, or you stay outside."],
	&"bouncer2": ["Not with that on your face, pal."],
	&"security": ["Take the mask off. Slowly."],
	&"officer": ["Let me see your face, please."],
}
const MASKED_STRANGER := ["I don't want any trouble.", "Why are you wearing that?", "I didn't see anything."]
const GUNPOINT: Dictionary[StringName, Array] = {
	&"salesman": ["Please! Take whatever you want!", "The keys are in the case, just don't shoot!"],
	&"assistant": ["Oh my god. Please don't.", "I'm not moving, see?"],
	&"boss": ["Do you know whose shop this is?", "Point that somewhere else."],
	&"bouncer": ["Hey! Put that away. Now.", "Last warning."],
	&"bouncer2": ["Gun down, pal.", "Don't be stupid."],
	&"security": ["Drop the weapon!", "Hands where I can see them!"],
	&"officer": ["Police! Lower the weapon!", "Put it on the ground!"],
}
const GUNPOINT_STRANGER := ["He's got a gun!", "Please don't shoot!", "Somebody call the police!", "Whoa, whoa! Easy!"]
const WITNESS := ["Did you see that?!", "What was that noise?", "I'm calling somebody."]
## Opening line and reply between two people passing each other.
const PASSING := [
	["Morning!", "Morning."], ["Lovely weather.", "For once."], ["Excuse me.", "Sorry, go ahead."],
	["Did you see that police car?", "Third one today."], ["Is the jeweller open?", "Till seven, I think."],
	["You dropped something.", "Oh! Thank you."], ["Late again?", "Don't remind me."],
]
const STAFF_CHAT := [
	["The new pieces look good, don't they?", "Yes! I'll get the counter ready."],
	["Did the insurance man call back?", "Tomorrow, he says. Always tomorrow."],
	["Someone left prints on the island again.", "I'll polish it before lunch."],
	["Two rings sold before noon.", "Then the coffee's on you."],
]
const BOSS_CHAT := [
	["Everything in order today?", "Of course. The collection is ready."],
	["Who are the new faces outside?", "Just window shoppers, sir."],
	["How many trays on the floor?", "All of them, as you asked."],
]


static func line(table: Dictionary, role: StringName, stranger: Array, turn: int) -> String:
	var lines: Array = table.get(role, stranger)
	return "" if lines.is_empty() else String(lines[turn % lines.size()])
