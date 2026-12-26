extends RefCounted
## Where the shared server is. All are asked at the same time and the quickest answer wins.

const PORT := 8810
const UDP := [
	"shoot.tethr.lol", # the house, from anywhere (any name that points there will do)
	"192.168.100.3", # in the house
	"home-server", # over Tailscale
]
const WEB := "wss://shoot.tethr.lol/desiri" ## Tried when none of them answers.
const LINKS := ["tethr.lol"] ## Newer builds are only ever fetched from here.
