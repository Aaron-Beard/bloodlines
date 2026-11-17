class_name Balance
extends RefCounted
## this document should contain all constants that will be used in the game for balancing purposes
## basically if any bare number would ever be used in a formula, it's kept here as a named constant

## explaining terminology
## attribute: patience (pat), fervor (fer), intuition (int)
## attribute scaling: a unit's scaling factor for the associated attribute (low, moderate, high)
## combat points: points that contribute to the scaling of offense or defense stats
## percentages are always written as a decimal; 50% is written as 0.50
## if HP percentage is referenced, it refers to MAX HP unless specified otherwise
## most numbers in here are placeholders until playtesting, so don't treat them as final

# STATS
# all six stats (armor, pen, accuracy, dodge, speed, shield recharge rate) are calculated the same way
# stat = level * (attribute scaling + fruit bonus + points bonus) * that stat's global mult
# fruit and point bonus are both calculated as bonus = (number of fruits || points) * (bonus per fruit || point)

## what multiplier applies to low/moderate/high scaling for an attribute
## in order in the array from lowest to highest
## [0] is low while [2] is high
const ATTRIBUTE_SCALING: Array[float] = [1.0, 1.5, 2.0]

## attribute scaling added for a given stat added per fruit consumed by a unit
## if constant is 0.025, then 40 fruits adds 1.0 to the scaling for a given stat
## numerator is equivalent to going from low to moderate or moderate to high
## denominator is how many fruits to get that equivalent boost
const ATTRIBUTE_SCALING_PER_FRUIT: = 0.5 / 20.0

## how much scaling one combat point (off/def) is worth
## this contributes additively with fruit bonus and attribute scaling
## 1 point is +1% max HP or hit size, so 50 points is worth one attribute step (0.5)
## placeholder until playtesting
const COMBAT_POINT_RATIO: = 0.01

## total combat points a player form has at each tier, base points plus the bonus pool
## in order of baby, intermediate, final: 50, 75, 100
## each evolution adds half an attribute step's worth, that's the reward for reaching a new form

## base offense + base defense every player form of a tier shares, only the split is different
## in order of baby, intermediate, final, placeholders until playtesting
const BASE_POINTS_TOTAL_BY_TIER: Array[int] = [40, 60, 80]

## points the player spends between offense and defense, always fully spent
## the same for every player form of a tier, 20% of the tier's total so a form's own split stays strong
## in order of baby, intermediate, final, placeholders until playtesting
## enemy forms have no pool, their points are written straight into the form
const BONUS_POOL_BY_TIER: Array[int] = [10, 15, 20]

# max HP = BASE_HP_PER_LEVEL * level * (1 + COMBAT_POINT_RATIO * defense points)

## max HP per level for a unit with no points invested in defense
## this is basically the base HP all units get by default per level
## placeholder, lowered from 100 in demo testing
const BASE_HP_PER_LEVEL: = 25.0

# hit = base_power * level * (1 + COMBAT_POINT_RATIO * offense points) * GLOBAL_BASE_POWER_MULT

## multiplies every skill's base power, so every hit and heal gets bigger or smaller
## armor and pen are multiplied by this too, so armor still takes the same share of each hit
## this works as the inverse of scaling HP: doubling this and BASE_HP_PER_LEVEL together gives the same fights
## raising it on its own makes fights shorter, lowering it makes them longer
const GLOBAL_BASE_POWER_MULT: = 1.0

## damage multiplier when attack results in graze
## this is a multiplier for damage dealt
## therefore 0.75 means 25% of damage was negated, and 75% still goes through
const GRAZE_DAMAGE_MULT: = 0.55

# armor = level * (patience scaling + fruit scaling + defense points scaling)
#         * GLOBAL_ARMOR_MULT * GLOBAL_BASE_POWER_MULT

# pen = level * (intuition scaling + fruit scaling + offense points scaling)
#       * GLOBAL_PEN_MULT * GLOBAL_BASE_POWER_MULT

# armor_left = armor - pen (never less than 0)

# damage = hit * (hit / (hit + armor left))
# this one looks weird but it's basically taking the normal hit size
# then multiply it by the share of hit + armor that is made up by the hit
# so it's always no greater than 1 (no armor in comparison to hit)
# and always greater than 0 (infinitely more armor than hit size)
# if the armor left is 10 and hit size is 10, then armor makes up half the total, so 50% reduction
# other multipliers like crit and graze occur after this formula is applied

## multiplies every unit's armor, and nothing else
## armor is measured in skill base power: at 5.0, 1.0 patience scaling balances against 5 base power
## raising this number increases the effectiveness of armor in relation to hit size
const GLOBAL_ARMOR_MULT: = 5.0

## multiplies every unit's pen, and nothing else
## at half of GLOBAL_ARMOR_MULT, equal investment in pen vs armor would cause pen to pierce half the armor
## at the same value as GLOBAL_ARMOR_MULT, equal investment would cause pen to ignore armor entirely
## raise this number if armor is not able to be penetrated
## lower this number if pen is ignoring too much armor globally
const GLOBAL_PEN_MULT: = 2.5

# accuracy = level * (PAT bonus + fruit bonus + off bonus) * GLOBAL_ACCURACY_MULT
# dodge = level * (FER bonus + fruit bonus + def bonus) * GLOBAL_DODGE_MULT
# average level = (attacker level + defender level) / 2
# final hit chance = base_hit_chance + (HIT_CHANCE_PER_ACCURACY_DODGE_GAP * (accuracy - dodge) / average level)
# this value is rolled twice 
# two successes is a hit, two misses is a miss, one of each is a grazing hit

## constant factor governing how much hit chance is gained or lost from difference in accuracy and dodge
const HIT_CHANCE_PER_ACCURACY_DODGE_GAP: = 0.12

## multiplies every unit's accuracy, and nothing else
## if this number is high, accuracy values go up globally
## if it is lowered, accuracy values go down globally
const GLOBAL_ACCURACY_MULT: = 1.0

## multiplies every unit's dodge, and nothing else
## if this number is high, dodge values go up globally
## if it is lowered, dodge values go down globally
const GLOBAL_DODGE_MULT: = 1.0

## global lower bound for minimum final hit chance
const FINAL_HIT_CHANCE_MIN: = 0.25

## global upper bound for maximum final hit chance
## left as 100% for now, but can be lowered if we ever want there to always be a miss chance
const FINAL_HIT_CHANCE_MAX: = 1.0

# crit chance = BASE_CRIT_CHANCE
#               + level * (PAT scaling * CRIT_CHANCE_PER_PAT
#                          + offense points * CRIT_CHANCE_PER_OFFENSE_POINT)
# crit damage mult = BASE_CRIT_DAMAGE_MULT
#                    + level * (INT scaling * CRIT_DAMAGE_MULT_PER_INT
#                               + offense points * CRIT_DAMAGE_MULT_PER_OFFENSE_POINT)
# only a clean hit can crit, a graze never does
# no upper limit on crit chance: anything above 1.0 always crits
# no fruit part: there is no crit fruit

## base crit chance all units have regardless of level
const BASE_CRIT_CHANCE: = 0.05

## crit chance gained per level per 1.0 scaling of PAT
## PAT gives double what offense does, so crit is part of a high PAT species' identity
## test and watch: level 30, high PAT, 100 offense comes to 95%
const CRIT_CHANCE_PER_PAT: = 0.010

## crit chance gained per level per point of offense
## test and watch, see CRIT_CHANCE_PER_PAT
const CRIT_CHANCE_PER_OFFENSE_POINT: = 0.0001

## base damage multiplier for critical hits
const BASE_CRIT_DAMAGE_MULT: = 1.5

## crit damage mult gained per level per 1.0 scaling of INT
const CRIT_DAMAGE_MULT_PER_INT: = 0.020

## crit damage mult gained per level per point of offense
## cut by the same factor as CRIT_CHANCE_PER_OFFENSE_POINT, no crit damage target set yet
## level 30, high INT, 100 offense comes to 3.3x
const CRIT_DAMAGE_MULT_PER_OFFENSE_POINT: = 0.0002

# speed = level * (FER scaling + fruit scaling + offense points scaling) * GLOBAL_SPEED_MULT
# cooldown = AV_BASE / speed * the skill's cooldown_mult
# AV (action value) is the fight's clock: the unit with the least AV left acts next

## this number actually doesn't do anything. 
## if it is doubled or halved, the math should all still work the same
## it is just an arbitrarily large constant that other numbers will divide it by
const AV_BASE: = 10000.0

## global multiplier for all units speed
## changing this won't affect unit speed against each other and will always be the same relative speed calculation
## this is only to weight against the global shield recharge stat
## if recharge is too high relative to speed, nobody will ever take damage
## if speed is too high relative to recharge, no shield will ever recharge 
## generally leave this as 1 and just change shield recharge if you are worried about shield recharge rates
const GLOBAL_SPEED_MULT: = 1.0

# shield recharge speed = level * (INT scaling + fruit scaling + defense points scaling)
#                      * GLOBAL_SHIELD_RECHARGE_MULT
# AV per shield charge = AV_BASE / shield recharge speed

## global multiplier for shield recharge rates
## this must be primarily weighed against global speed mult
const GLOBAL_SHIELD_RECHARGE_MULT: = 0.2

## this is the maximum amount of shield charges a unit can have
## this is based solely on your inherent scaling for INT
## in order of low, moderate, high
const SHIELD_CAPACITY_BY_INT: Array[int] = [1, 2, 3]

## how many shield charges a unit begins each fight with
## this is based solely on your inherent scaling for INT
## in order of low, moderate, high
const SHIELD_CHARGES_AT_START_BY_INT: Array[int] = [0, 1, 2]

# every buff or debuff stack multiplies
# a buff stack multiplies by the ratio, a debuff stack divides by it,
# so one of each cancels out exactly
# buffs and debuffs are counted separately, up to EFFECT_STACK_LIMIT of each

## multiplier for one stack of any given buff/debuff
## applies to buffs and debuffs for basic stats
## armor, pen, speed, etc
const BUFF_STAT_RATIO: = 5.0 / 4.0

## multiplier for damage done and taken buffs/debuffs
## intentionally weaker since those are more universal stats
## can be changed to the same as buff stat ratio if later wished
const BUFF_DAMAGE_RATIO: = 9.0 / 8.0

## this is the maximum amount of stacks of any unique buff/debuff a unit can have at once
const EFFECT_STACK_LIMIT: = 3

## duration in turns that any buff/debuff lasts if not otherwise specified
## counted in the affected unit's own turns, so faster units burn through them quicker
const DEFAULT_EFFECT_DURATION: = 3

## percentage of max hp that damage over time and heal over time affects
## changing this number will globally make dots and hots stronger or weaker
## dot and hot both ignore armor and shield, and they can never crit
## damage taken up or down stacks still apply to the damage taken from dots
const DOT_HOT_HP_PERCENT: = 0.05

# sudden death: a failsafe mechanic to prevent infinite length fights
# baseline turn = AV_BASE / (level * GLOBAL_SPEED_MULT)
# counters start after SUDDEN_DEATH_START_BASELINE_TURNS,
# then one more every SUDDEN_DEATH_BASELINE_TURNS_PER_COUNTER
# sudden death counters can never be cleansed or purged
# each counter multiplies a unit's defenses (armor, dodge, shield recharge) by (1 - SUDDEN_DEATH_DEFENSE_LOSS_PER_COUNTER)
# and its damage taken by (1 + SUDDEN_DEATH_DAMAGE_TAKEN_PER_COUNTER), so 4 counters is 0.95^4 and 1.05^4
# multiplying per counter means defenses shrink but never reach 0, and damage taken keeps growing so a fight always ends
# each counter also takes SUDDEN_DEATH_MAX_HP_PER_COUNTER of max hp off a unit at the end of its own turns
# realistically this should never be relevant unless a player is intentionally stalling a fight for some reason

## baseline turns that pass before sudden death starts to take effect
## this is not the actual turns that occur in a fight
## it's just measured in a certain amount of turns that a hypothetical baseline unit would take
const SUDDEN_DEATH_START_BASELINE_TURNS: = 30.0

## baseline turns between sudden death counters being added after they start
const SUDDEN_DEATH_BASELINE_TURNS_PER_COUNTER: = 2.5

## share of what's left of each defense taken off per counter of sudden death
const SUDDEN_DEATH_DEFENSE_LOSS_PER_COUNTER: = 0.05

## damage taken goes up by this share per counter of sudden death, on top of the last counter
const SUDDEN_DEATH_DAMAGE_TAKEN_PER_COUNTER: = 0.05

## share of max hp a unit loses at the end of each of its own turns, per sudden death counter
## nothing changes it: no shield, armor, damage taken stacks or crit, and no on damage parts
## so even a unit that blocks or heals every hit still goes down in the end
const SUDDEN_DEATH_MAX_HP_PER_COUNTER: = 0.01

## share of what's left of healing received taken off per counter of sudden death
## for now set to 0
## can be changed later if healing needs to be nerfed during sudden death
## unlikely to be necessary
const SUDDEN_DEATH_HEALING_LOSS_PER_COUNTER: = 0.00

# after combat, each unit heals based on its current state:
# if hp > 0: hp += missing hp * POST_COMBAT_MISSING_HP_HEAL_PERCENT
# else:      hp = max hp * POST_COMBAT_MISSING_HP_HEAL_PERCENT * REVIVE_TO_HEAL_RATIO
# a revived unit gets no heal that fight

## percentage of missing HP that living units heal after a fight by default
const POST_COMBAT_MISSING_HP_HEAL_PERCENT: = 0.30

## this is the ratio of the post combat healing that dead units revive at
## for instance if post combat healing is 30% and this stat is set to 50%
## then a dead unit revives at 15% health after a fight
const REVIVE_TO_HEAL_RATIO: = 0.50

# a unit's free skills never count against EQUIPPED_SKILL_LIMIT

## number of skills a unit can have chosen to use in battle at once from its total pool of skills
const EQUIPPED_SKILL_LIMIT: = 4

## number of total skills in the pool to pick from for a unit
## increases as units rank up to higher evolution forms
## in order of baby, intermediate, final
## free skills are not counted, every species of a tier has exactly this many
const SKILL_POOL_SIZE_BY_TIER: Array[int] = [6, 8, 10]

# augment rarity: each augment offered rolls the upgrade chance twice
# no success = common, one = uncommon, two = rare
# upgrade chance = AUGMENT_UPGRADE_BASE_CHANCE + level * AUGMENT_UPGRADE_CHANCE_PER_LEVEL
# boss augments are a separate pool and are never rolled

## base chance for augments offered to upgrade to a tier higher
const AUGMENT_UPGRADE_BASE_CHANCE: = 0.05

## increased chance for augments to upgrade based on level
const AUGMENT_UPGRADE_CHANCE_PER_LEVEL: = 0.03


# run
# a run is a fixed list of floors per act, see run_map.gd
# every number here is a placeholder until playtesting

## the level every party unit starts a run at
const RUN_STARTING_LEVEL: = 1

## the gold a run starts with
const RUN_STARTING_GOLD: = 0

## how many units a new run's party starts with
const RUN_STARTING_PARTY_SIZE: = 1

## a new baby joins the party after each of this many first won fights, while the party has room
## with a party of 1 and 3 here, the party is full at 4 after the third fight
const RECRUIT_AFTER_FIRST_FIGHTS: = 3

## how many babies a recruit offer lets you pick from, never the same baby twice
const RECRUIT_CHOICES: = 3

## levels the whole party gains for each fight won
const LEVELS_PER_WON_FIGHT: = 1

## enemies in a regular fight for each unit in the party
## milestone fights are always the boss form alone
const ENEMIES_PER_PARTY_UNIT: = 1

## the most enemies a regular fight can have, whatever the party size
## never above the positions on a team
const MAX_ENEMIES_PER_FIGHT: = 2

## how many levels above the party a miniboss and a boss fight at, placeholder, tuned with the enemy forms so a full party of 4 wins about 70%
const MINIBOSS_LEVEL_BONUS: = 2
const BOSS_LEVEL_BONUS: = 5

## how many fights a combat floor lets you pick from
## a miniboss or boss floor only ever has the one fight
const COMBAT_OPTIONS_PER_FLOOR: = 3
const MILESTONE_COMBAT_OPTIONS: = 1

## how many of a fight's enemies its card shows before you pick it, the rest stay hidden
const PREVIEW_ENEMIES_SHOWN: = 1

## percentage of missing HP every unit heals when the party rests
const REST_MISSING_HP_HEAL_PERCENT: = 0.50

# rewards after a won fight
# every number here is a placeholder until playtesting

## how many augments a won fight offers, you put one on a skill or sell one for gold
## a miniboss or boss offers this many from the boss augments instead of rolling rarities
const AUGMENT_CHOICES: = 3

## the gold an augment sells for instead of being put on, by rarity: common, uncommon, rare
const AUGMENT_DECLINE_GOLD: Array[int] = [10, 20, 35]

## the gold a boss augment sells for
const BOSS_AUGMENT_DECLINE_GOLD: = 50

## the gold every won fight gives, on top of selling an augment
const FIGHT_WIN_GOLD: = 10

## fruits every won fight gives, their stats rolled when the fight is offered and shown on its card
const FRUITS_PER_COMBAT: = 2

## whether a fight's card shows the fruits it gives and the rarities of the augments it offers
const PREVIEW_SHOWS_FRUITS: = true
const PREVIEW_SHOWS_AUGMENT_RARITIES: = true

# merchant and events on non-combat floors
# every number here is a placeholder until playtesting

## what a merchant stocks each visit: this many fruits and this many augments, plus the heal
const MERCHANT_FRUITS: = 2
const MERCHANT_AUGMENTS: = 3

## a fruit's price at the merchant
const MERCHANT_FRUIT_PRICE: = 25

## an augment's price at the merchant, by rarity: common, uncommon, rare
const MERCHANT_AUGMENT_PRICE: Array[int] = [30, 50, 80]

## the merchant's heal: its price, and the part of every unit's missing hp it heals
const MERCHANT_HEAL_PRICE: = 20
const MERCHANT_HEAL_MISSING_HP_PERCENT: = 0.25
