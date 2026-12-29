extends RefCounted
## Where the shared server is. All are asked at the same time and the quickest answer wins.

const SERVERS := ["home"] ## As a join code names them (net/join_code.gd): the one below.
const MEET := "meet" ## And this one is a game on a player's own computer (net/meet.gd): not one of ours.
const PORT := 8810
const UDP := [
	"shoot.tethr.lol", # the house, from anywhere (any name that points there will do)
	"192.168.100.3", # in the house
	"home-server", # over Tailscale
]
const WEB := "wss://shoot.tethr.lol/desiri" ## Tried when none of them answers. The meeting point for hosted games is there as well.
const STARS := ["stun.l.google.com:19302", "stun.cloudflare.com:3478"] ## Tell a machine what it is called outside (STUN). Two, by different people: a router that gives each another port is found out.
const LINKS := ["tethr.lol"] ## Newer builds are only ever fetched from here.
