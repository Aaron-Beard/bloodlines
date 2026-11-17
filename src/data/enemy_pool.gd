class_name EnemyPool
extends Resource
## the forms an act's fights are built from, one pool per act
## a regular fight picks from regulars, a miniboss or boss fight is one form from its own list

## the act this pool is for, starting at 1
@export var act: int = 1

@export var regulars: Array[Form] = []
@export var minibosses: Array[Form] = []
@export var bosses: Array[Form] = []
