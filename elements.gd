extends RefCounted

# Elemental data lives outside the combat loop so profiles and reactions can grow
# without adding element-specific branches to every character skill.
const ORDER=["fire","lightning","light","wind"]
const NAME={"fire":"热能","lightning":"电磁","light":"光束","wind":"风压"}
const SHORT={"fire":"热","lightning":"电","light":"光","wind":"风"}
const COLOR={
	"fire":Color("#f07858"),
	"lightning":Color("#8d77dc"),
	"light":Color("#efc96d"),
	"wind":Color("#62bfa0")
}

const REACTIONS={
	"fire|lightning":{"name":"热失控","kind":"burst"},
	"fire|light":{"name":"热蚀穿甲","kind":"shred"},
	"fire|wind":{"name":"燃弧扩散","kind":"splash"},
	"light|lightning":{"name":"光电协振","kind":"energy"},
	"lightning|wind":{"name":"电离锁定","kind":"slow"},
	"light|wind":{"name":"折光过载","kind":"expose"}
}

static func reaction_key(a,b):
	return str(a)+"|"+str(b) if str(a)<str(b) else str(b)+"|"+str(a)

static func reaction(a,b):
	return REACTIONS.get(reaction_key(a,b),{})

static func next_infusion(primary,current):
	var choices=[""]
	for element in ORDER:
		if element!=primary:choices.append(element)
	var index=choices.find(str(current))
	return choices[(index+1)%choices.size()]
