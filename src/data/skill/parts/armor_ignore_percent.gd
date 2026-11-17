class_name ArmorIgnorePercent
extends SkillPart
## the hit ignores a share of the target's armor, worked out before pen comes off
## two of them multiply together, so 0.35 and 0.35 leave 0.65 * 0.65 of the armor, 58% ignored
## that way stacking them gets close to all the armor but never past it
## only works up to on hit, since armor gets worked out right after

## formula, the percent of armor ignored, written as a share like the other parts: 0.35 for 35%, never 35
## past 1.0 it's the same as 1.0, all of the armor, and the content check flags a plain number past 1.0
@export var share: String = "0.0"


## multiplies this target's armor mult by the share that's still counted
func apply(context: SkillContext) -> void:
	context.mults.armor_mult *= maxf(0.0, 1.0 - Formula.evaluate(share, context))


## like "ignores 35% armor", or the formula when it isn't a plain number
func describe() -> String:
	if share.is_valid_float():
		return "ignores %d%% armor" % roundi(share.to_float() * 100.0)
	return "ignores %s of armor" % share
