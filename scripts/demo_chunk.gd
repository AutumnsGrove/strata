class_name DemoChunk
extends RefCounted

## S2: the one chunk you can stand on. A fixed, hand-known column — no seed and no noise, because
## generation is S3 (D6, D11). A gentle hill around sea level 64: grass on top, three dirt under it
## and stone down to the world floor at -64.

const DIRT_DEPTH := 3
const BASE_HEIGHT := 64
const HILL_AMPLITUDE := 2.0


## World y of the top solid block of the column at local x, z.
static func height_at(x: int, z: int) -> int:
	var rise := sin(PI * float(x) / 8.0)
	var fall := cos(PI * float(z) / 8.0)
	return BASE_HEIGHT + roundi(HILL_AMPLITUDE * (rise + fall))


static func build(position: Vector2i = Vector2i.ZERO) -> Chunk:
	var chunk := Chunk.new(position)
	for z in Section.SIZE:
		for x in Section.SIZE:
			var surface := height_at(x, z)
			for y in range(Chunk.MIN_Y, surface + 1):
				var depth := surface - y
				var id := BlockTable.STONE
				if depth == 0:
					id = BlockTable.GRASS
				elif depth <= DIRT_DEPTH:
					id = BlockTable.DIRT
				chunk.set_block(x, y, z, id)
	return chunk
