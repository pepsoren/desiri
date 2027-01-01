class_name Tuning
extends RefCounted
## Every tunable number in one place. Metres and seconds.

# Round
const PICK_TIME := 45.0 # choosing heroes before a match, when nobody stands in the map yet
const PICK_READY_TIME := 3.0 # what is left of that once every person has locked
const GATHER_TIME := 45.0 # the longest the loading screen with everybody on it waits for the slow ones
const GATHER_LEAST := 5.0 # and the shortest, to see who plays whom
const VOTE_TIME := 30.0 # locked in base before a match's first round: a route, cards, the shop
const VOTE_TIME_LATER := 20.0 # before the other rounds: only a route
const READY_TIME := 10.0 # what is left of a later vote once every person has chosen
const FIRST_READY_TIME := 15.0 # and of the first, the only time cards can still be changed
const LATE_PICK_TIME := 20.0 # to pick a hero for someone who joins after the vote
const PLAY_TIME := 360.0 # capture, haul and steal
const RESULT_TIME := 6.0 # round result on screen
const CAPTURE_WIN_TIME := 2.5 # when a capture has won the match
const MATCH_END_TIME := 40.0 # match winner and everyone's numbers on screen
const AGAIN_TIME := 4.0 # what is left of that once every person has said Again
const SCORE_TO_WIN := 5
const POINTS_CAPTURED := 1 # at once, to whoever takes the point
const POINTS_DELIVERED := 2 # to whoever gets the cart home; for the captor their first point is one of them

# Capture
const POINT_REACH := 7.5 # max |x| and |z| of a player counted as on the point
const CAPTURE_TIME := 27.0 # one player alone; a wiped crew needs about 16 s to be back
const CAPTURE_SPEEDS: Array[float] = [1.0, 1.25, 1.5] # speed with 1, 2, 3+ players
const CAPTURE_DRAIN_TIME := 40.0 # full bar to empty with nobody on the point

# Cart
const CART_REACH := 5.0 # how close counts as "at the cart" (flat distance)
const CART_REACH_HEIGHT := 2.5 # and this close in height
## Overtime: the clock is out while the holders are at the cart on its way home. It ends once none of them has
## been at it for the grace on end, which shrinks evenly from the first number to the second.
const OVERTIME_GRACE := 3.0
const OVERTIME_GRACE_LEAST := 0.5
const OVERTIME_SHRINK_TIME := 60.0 # seconds of overtime until the grace is at its least
const HAUL_TIME := 100.0 # point to base without stops, every route: long enough to be fought over in every part of it
const STEAL_TIME := 5.0 # enemies at the cart with no holder there
const STEAL_DRAIN_TIME := 7.5 # full steal bar to empty when interrupted
const CART_SIZE := Vector3(3.6, 1.6, 4.8) # width, height, length (forward is -z)
# What is solid of it, both from the floor up and round its middle. The shafts in front are not.
const CART_BED := Vector3(3.6, 1.2, 4.6) # with the wheels
const CART_LOAD := Vector3(2.5, 2.1, 4.0)

# Tunnels
const TUNNEL_LINE_X := 31.0 # cart this far out on a crew's half opens tunnels there for the other crew
const TUNNEL_SHUT_X := 29.0 # and they shut only once it is this far back in
const TUNNEL_ENEMY_RADIUS := 12.0 # enemies counted around a tunnel door
const TUNNEL_SIGHT_RADIUS := 30.0 # and, out to here, those who can see it
const TUNNEL_PROTECTION := 2.0 # after first walking out of the room, or until they shoot

# Player
const PLAYER_RADIUS := 0.4
const PLAYER_HEIGHT := 1.8
const PLAYER_EYE := 1.62
const RUN_SPEED := 7.0
const JUMP_SPEED := 7.7 # 1.35 m high, 0.7 s in the air
const WALL_JUMP_SPEED := 9.43 # moving into a wall as you jump: half as high again, enough for a ledge at 2 m
const WALL_REACH := 0.35 # metres from the body to that wall
const GRAVITY := 22.0
const HEALTH := 200
const REGEN_DELAY := 5.0 # out of the fight: not hurt, nobody hurt, no weapon or attack used. Moving is fine
const REGEN_PER_SECOND := 30.0
const RESPAWN_TIME := 6.0
const SPAWN_PROTECTION := 1.5 # at base, or until they shoot

# Gun
const GUN_DAMAGE := 20
const GUN_SHOTS_PER_SECOND := 6.0
const GUN_MAG := 30
const GUN_RELOAD := 1.5
const GUN_SPREAD_DEG := 0.7
const GUN_FULL_RANGE := 25.0 # full damage up to here
const GUN_FALLOFF_RANGE := 50.0 # down to the minimum from here on
const GUN_MIN_DAMAGE_SCALE := 0.5

# Bots. Make them easier with more REACTION and AIM_ERROR, harder with less.
const TEAM_SIZE := 5
const BOT_REACTION := 0.45 # seconds between seeing someone and shooting
const BOT_AIM_ERROR_DEG := 4.5 # how far off their aim wanders
const BOT_TURN_DEG_PER_SECOND := 240.0
const BOT_SIGHT_RANGE := 45.0
const BOT_VIEW_HALF_DEG := 100.0 # they only notice people this far off where they look, until hurt
const BOT_BURST := Vector2(0.5, 1.4) # seconds of shooting, shortest and longest
const BOT_BURST_PAUSE := Vector2(0.2, 0.6) # seconds between bursts
const BOT_RETREAT_HEALTH := 55 # below this they fall back for a moment
const BOT_RETREAT_TIME := 3.0
