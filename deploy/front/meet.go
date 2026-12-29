package main

// The meeting point for games that run on a player's own computer. It knows which there are, gives each a code of four
// letters, says those that want it in a list, and introduces a guest to a host: both get each other's addresses and a
// token that only they know, and then find to each other without it (net/link.gd). Where routers do not allow that, the
// two are put through here, packet by packet. All of it is in memory only. The other end is net/meet.gd.
//
// It is reached by WebSocket like everything else, and told apart by the first message:
//
//	"DESIRI@" version {JSON}                    a line: from then on every message, both ways, is JSON as below
//	"DESIRI~" version flags id(8) token(16)     one end of a relay (flags 1: the host's). Once both are there each gets
//	                                            "DESIRI~", and then every message is a packet for the other one
//
//	{do: host, code, secret, ...the game}  ->  {is: hosting, code, secret, pass}   code and secret: the one it had before
//	{do: now, ...the game, at, hard}           what has changed, and where the host can be reached
//	{do: close}
//	{do: list}                             ->  {is: list, games: [...], playing}
//	{do: find, code, pass, key, at, hard, ask}
//	                                       ->  {is: meet, id, token, sure, unsure, direct, hard, code, pass, ask}, and the
//	                                           host gets {is: guest, ...the same without the last three}. Or
//	                                           {is: no, why, ask}. ask: whatever the guest calls the question
//	{do: up, id}  {do: gone, id}               a host: that guest is there, is not any more
//	{do: out, id}                              and that one was removed: this game is none for them from now on
//	{do: here}                             ->  {is: here}
//	                                           {is: relay, id} to the host: that guest comes through the middle
//
// Everything said here is a stranger's. A guest's addresses go to the host they asked for and the other way round, and
// nowhere else; codes, secrets, tokens and whole addresses are never logged.

import (
	"crypto/rand"
	"crypto/subtle"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"net/netip"
	"sort"
	"strings"
	"sync"
	"time"
)

var (
	maxLines       = setting("DESIRI_MEET_LINES", 400)
	linesPerHouse  = setting("DESIRI_MEET_LINES_PER_HOUSE", 8)
	maxGames       = setting("DESIRI_GAMES", 150)
	gamesPerHouse  = setting("DESIRI_GAMES_PER_HOUSE", 4) // open at once, by one address
	gamesPerHour   = setting("DESIRI_GAMES_PER_HOUR", 30) // opened by it
	findsPerMinute = setting("DESIRI_FINDS_PER_MINUTE", 30)
	listsPerMinute = setting("DESIRI_LISTS_PER_MINUTE", 90)
	allWrong       = setting("DESIRI_ALL_WRONG_PER_MINUTE", 120) // codes that were none, from everybody
	maxRelays      = setting("DESIRI_RELAYS", 20)
	relaysPerGame  = setting("DESIRI_RELAYS_PER_GAME", 9)
	relayEnds      = setting("DESIRI_RELAY_ENDS_PER_STREET", 12)
	relayRate      = setting("DESIRI_RELAY_BYTES_PER_SECOND", 80000)       // from a host to one guest,
	relayUpRate    = setting("DESIRI_RELAY_UP_BYTES_PER_SECOND", 48000)    // from a guest,
	relayAll       = setting("DESIRI_ALL_RELAY_BYTES_PER_SECOND", 1200000) // and all together
	grace          = time.Duration(setting("DESIRI_GAME_GRACE_SECONDS", 20)) * time.Second
)

const (
	letters     = "BCDFGHJKMNPRSTWXYZ" // no vowels: no words come out. None that look like another
	codeSize    = 4
	greetTime   = 30 * time.Second // an introduction nobody made use of
	relayGone   = 15 * time.Second // a relay may lose an end for so long,
	relayOver   = 5 * time.Second  // and stays so long after its game, for what is said last
	relaySize   = 9 + 8 + 16
	mostInList  = 100
	greetsAhead = 20 // guests on their way to one game,
	aheadHouse  = 7  // and from one house: nobody shuts others out that way
	mostGuests  = 32 // that a host may say it has: more than net/link.gd takes
	mostOut     = 64 // addresses that were removed from a game
)

type hosted struct {
	Code    string  `json:"code"`
	Host    string  `json:"host"`
	Map     string  `json:"map"`
	Bots    string  `json:"bots"`
	People  int     `json:"people"`
	Places  int     `json:"places"`
	Playing bool    `json:"playing"`
	Key     string  `json:"key"`
	Crews   *[2]int `json:"crews,omitempty"` // people on the leader's side and on the other,
	Score   *[2]int `json:"score,omitempty"` // and in the same order, during a match

	secret, pass string // of the host, and of those who are invited
	listed       bool
	house        netip.Addr
	line         *line     // nil while it is away,
	lost         time.Time // since then
	began        time.Time
	at           []netip.AddrPort
	told, hard   bool // it has said where it is; its router gives it a port for everybody
	greets       bucket
	guests       map[string]*greeting // that are up, by the host's word
	out          map[netip.Addr]bool  // who was removed, see refuses()
	over         time.Time            // it has closed
}

type line struct {
	from  netip.Addr
	out   func([]byte)
	shut  func()
	game  *hosted
	words bucket
}

// Two who have been introduced. The ends are the guest's and the host's of a relay.
type greeting struct {
	id      string
	token   []byte
	game    *hosted
	house   netip.Addr   // the guest's
	inside  []netip.Addr // what they are called in there, if it is the host's as well
	began   time.Time
	ends    [2]*end
	relayed bool
	up      bool // the host has said so
	lost    time.Time
}

type end struct {
	out  func([]byte)
	shut func()
}

type meeting struct { // guarded by front.mu
	games   map[string]*hosted
	greets  map[string]*greeting
	lines   int
	relays  int
	wrong   bucket
	lists   bucket
	bytes   bucket
	list    []byte
	listAt  time.Time
	started sync.Once
}

type words struct {
	Do      string   `json:"do"`
	Code    string   `json:"code"`
	Secret  string   `json:"secret"`
	Pass    string   `json:"pass"`
	Host    string   `json:"host"`
	Map     string   `json:"map"`
	Bots    string   `json:"bots"`
	People  int      `json:"people"`
	Places  int      `json:"places"`
	Playing bool     `json:"playing"`
	Listed  bool     `json:"listed"`
	Key     string   `json:"key"`
	Crews   *[2]int  `json:"crews"`
	Score   *[2]int  `json:"score"`
	At      []string `json:"at"` // nothing: as it was
	Hard    bool     `json:"hard"`
	Ask     string   `json:"ask"`
	ID      string   `json:"id"`
}

func isMeet(b []byte) bool {
	return len(b) > 8 && string(b[:7]) == "DESIRI@" && b[7] == wireVersion
}

func isRelay(b []byte) bool {
	return len(b) == relaySize && string(b[:7]) == "DESIRI~" && b[7] == wireVersion && b[8] <= 1
}

func same(a, b string) bool {
	return subtle.ConstantTimeCompare([]byte(a), []byte(b)) == 1
}

func (m *meeting) begin() {
	m.started.Do(func() { m.games, m.greets = map[string]*hosted{}, map[string]*greeting{} })
}

func pick(n int) string {
	b := make([]byte, n)
	rand.Read(b)
	return base64.RawURLEncoding.EncodeToString(b)
}

func newCode() string {
	out := make([]byte, 0, codeSize)
	b := make([]byte, 1)
	for len(out) < codeSize {
		rand.Read(b)
		if int(b[0]) < 256-256%len(letters) { // each as likely as the others
			out = append(out, letters[int(b[0])%len(letters)])
		}
	}
	return string(out)
}

// As net/names.gd: nothing that draws nothing, turns the line round or climbs out of it.
func cleanName(text string) string {
	out := []rune{}
	for i, c := range []rune(text) {
		if i >= 64 {
			break
		}
		if c >= 32 && (c < 0x7F || c > 0x9F) && (c < 0x300 || c > 0x36F) && (c < 0x200B || c > 0x200F) && (c < 0x2028 || c > 0x202E) &&
			(c < 0x2060 || c > 0x206F) && (c < 0xD800 || c > 0xF8FF) && (c < 0xFE00 || c > 0xFE0F) && c != 0xFEFF && (c < 0xFFF0 || c > 0xFFFF) && c < 0xE0000 {
			out = append(out, c)
		}
	}
	name := []rune(strings.TrimSpace(string(out)))
	if name = name[:min(len(name), 16)]; len(name) == 0 {
		return "Player"
	}
	return strings.TrimSpace(string(name))
}

func word(s string) string { // a map, a kind of bots
	if len(s) > 16 || strings.Trim(s, "abcdefghijklmnopqrstuvwxyz_") != "" {
		return ""
	}
	return s
}

// A key of net/version.gd, or nothing.
func gameKey(s string) string {
	if b, err := hex.DecodeString(s); err != nil || len(b) != 8 {
		return ""
	}
	return strings.ToLower(s)
}

// Where a machine may be asked to send something: somebody's house, never itself, a whole network or a service.
func sendable(a netip.AddrPort) bool {
	ip := a.Addr()
	if a.Port() < 1024 || ip.Zone() != "" || ip.Is4In6() || !ip.IsGlobalUnicast() {
		return false
	}
	if ip.Is4() {
		b := ip.As4()
		return b[0] != 0 && b[0] < 224 && !(ip.IsPrivate() && (b[3] == 0 || b[3] == 255)) &&
			!(b[0] == 100 && b[1]&0xc0 == 64) && // inside a carrier or a VPN: nobody outside is reached there
			!(b[0] == 198 && b[1]&0xfe == 18) && !(b[0] == 192 && b[1] == 0 && b[2] == 0) // for measuring, and for the net itself
	}
	b := ip.As16()
	return b[0]&0xe0 == 0x20 && !(b[0] == 0x20 && b[1] == 0x02) && !(b[0] == 0x20 && b[1] == 0x01 && b[2] == 0 && b[3] == 0)
}

func places(texts []string) (out []netip.AddrPort) {
	for _, t := range texts {
		if a, err := netip.ParseAddrPort(t); err == nil && sendable(a) && len(out) < 8 {
			out = append(out, a)
		}
	}
	return
}

// What the other one is told. sure: in the house that the line comes from, and inside that house only if the other one is
// in it too. unsure: they say so, and it could be a victim's; little is sent there.
func toldOf(at []netip.AddrPort, line netip.Addr, home bool) (sure, unsure []string) {
	inside := 0
	sure, unsure = []string{}, []string{}
	for _, a := range at {
		switch {
		case a.Addr().IsPrivate():
			if home && inside < 4 {
				sure = append(sure, a.String())
				inside++
			}
		case house(a.Addr()) == house(line):
			if len(sure)-inside < 2 {
				sure = append(sure, a.String())
			}
		case len(unsure) < 2:
			unsure = append(unsure, a.String())
		}
	}
	return
}

// Who guesses has many addresses of the new kind: a whole /48 counts as one.
func street(a netip.Addr) netip.Addr {
	a = house(a)
	if a.Is4() {
		return a
	}
	p, _ := a.Prefix(48)
	return p.Addr()
}

func (l *line) say(what any) {
	b, _ := json.Marshal(what)
	l.out(b)
}

func (l *line) no(why string) {
	l.say(map[string]string{"is": "no", "why": why})
}

func lines(p *person) *int { return &p.lines }

// ---- a line

func (f *front) serveMeet(s *socket, from netip.Addr, first []byte, out func([]byte)) {
	m := &f.meet
	now := time.Now()
	f.mu.Lock()
	m.begin()
	who := f.counted(from, now)
	if who == nil || now.Before(who[0].blocked) || !who.below(linesPerHouse, lines) || m.lines >= maxLines {
		f.mu.Unlock()
		f.refused.Add(1)
		return
	}
	who.add(1, lines)
	m.lines++
	f.mu.Unlock()
	l := &line{from: from, out: out, shut: func() { s.c.Close() }}
	defer func() {
		f.mu.Lock()
		who.add(-1, lines)
		m.lines--
		if g := l.game; g != nil && g.line == l {
			g.line, g.lost = nil, time.Now()
		}
		f.mu.Unlock()
	}()
	b := make([]byte, 2048)
	n := copy(b, first[8:])
	for {
		var w words
		if !l.words.take(1, 10, 40, time.Now()) || json.Unmarshal(b[:n], &w) != nil || !f.meetWord(l, &w) {
			f.refused.Add(1)
			return
		}
		var err error
		if n, err = s.read(b); err != nil {
			return
		}
	}
}

// False ends the line.
func (f *front) meetWord(l *line, w *words) bool {
	now := time.Now()
	f.mu.Lock()
	defer f.mu.Unlock()
	who := f.counted(l.from, now)
	if who == nil {
		return false
	}
	switch w.Do {
	case "here":
		l.say(map[string]string{"is": "here"})
	case "list":
		if !who.take(1, float64(listsPerMinute)/60, 20, now, func(p *person) *bucket { return &p.lists }) || !f.meet.lists.take(1, 50, 100, now) {
			l.no("later")
			break
		}
		l.out(f.theList(now))
	case "host":
		f.hostGame(l, who, w, now)
	case "now":
		if l.game != nil {
			l.game.take(w)
		}
	case "close":
		if l.game != nil {
			f.endGame(l.game)
		}
	case "up", "gone", "out":
		if l.game != nil {
			f.aboutGuest(l.game, w)
		}
	case "find":
		f.findGame(l, who, w, now)
	default:
		return false
	}
	return true
}

func (g *hosted) take(w *words) {
	g.Host, g.Map, g.Bots, g.Playing, g.listed = cleanName(w.Host), word(w.Map), word(w.Bots), w.Playing, w.Listed
	g.People, g.Places = min(max(w.People, 0), 10), min(max(w.Places, 1), 10)
	g.Crews, g.Score = upToFive(w.Crews), nil
	if g.Playing {
		g.Score = upToFive(w.Score)
	}
	if w.At != nil {
		g.at, g.hard, g.told = places(w.At), w.Hard, true
	}
}

func upToFive(two *[2]int) *[2]int {
	if two == nil {
		return nil
	}
	return &[2]int{min(max(two[0], 0), 5), min(max(two[1], 0), 5)}
}

// What a host says of a guest who was introduced to it.
func (f *front) aboutGuest(g *hosted, w *words) {
	x := g.guests[w.ID]
	if a := f.meet.greets[w.ID]; x == nil && a != nil && a.game == g {
		x = a
	}
	if x == nil {
		return
	}
	switch w.Do {
	case "up":
		if len(g.guests) < mostGuests {
			x.up = true
			g.guests[x.id] = x
		}
	case "out":
		if len(g.out) < mostOut {
			for _, a := range x.inside {
				g.out[a] = true
			}
			g.out[street(x.house)] = true
		}
	}
	if w.Do != "up" {
		delete(g.guests, x.id)
	}
}

// Whether somebody was removed from there. Those in the host's own house are told apart by what they are called inside it;
// who does not say that is taken for the one who was removed.
func (g *hosted) refuses(from netip.Addr, home bool, inside []netip.Addr) bool {
	if !home || len(inside) == 0 {
		return g.out[street(from)]
	}
	for _, a := range inside {
		if g.out[a] {
			return true
		}
	}
	return false
}

// The same house: one address outside, or both speak to us from inside, because the meeting point stands in it.
func together(a, b netip.Addr) bool {
	return house(a) == house(b) || a.Unmap().IsPrivate() && b.Unmap().IsPrivate()
}

func (f *front) hostGame(l *line, who counted, w *words, now time.Time) {
	m := &f.meet
	g := l.game
	if g == nil && w.Code != "" { // back after its line dropped
		if old := m.games[w.Code]; old != nil && same(old.secret, w.Secret) {
			g = old
			if g.line != nil { // the old one has not noticed yet
				g.line.game = nil
				g.line.shut()
			}
		} else if old != nil {
			who[len(who)-1].wrong.take(1, float64(wrongPerMinute)/60, float64(wrongPerMinute), now)
		}
	}
	if g == nil {
		theirs, nearby := 0, 0
		for _, x := range m.games {
			if x.house == house(l.from) {
				theirs++
			}
			if street(x.house) == street(l.from) {
				nearby++
			}
		}
		if len(m.games) >= maxGames {
			l.no("full")
			return
		}
		if theirs >= gamesPerHouse || nearby >= 2*gamesPerHouse ||
			!who.take(1, float64(gamesPerHour)/3600, float64(gamesPerHour), now, func(p *person) *bucket { return &p.hosts }) {
			l.no("later")
			return
		}
		g = &hosted{Code: newCode(), secret: pick(16), pass: pick(16), house: house(l.from), began: now, Key: gameKey(w.Key),
			guests: map[string]*greeting{}, out: map[netip.Addr]bool{}}
		for m.games[g.Code] != nil {
			g.Code = newCode()
		}
		m.games[g.Code] = g
		say("a game opened by %s, %d open", short(g.house), len(m.games))
	}
	g.line, l.game, g.house = l, g, house(l.from)
	g.take(w)
	l.say(map[string]string{"is": "hosting", "code": g.Code, "secret": g.secret, "pass": g.pass})
	for id, x := range m.greets { // who came while it was away
		if x.game == g && x.ends[0] != nil && x.ends[1] == nil {
			l.say(map[string]string{"is": "relay", "id": id})
		}
	}
}

func (f *front) endGame(g *hosted) { // with mu held
	delete(f.meet.games, g.Code)
	g.over = time.Now()
	if g.line != nil {
		g.line.game = nil
	}
	for id, x := range f.meet.greets {
		if x.game == g && !x.relayed { // a relay stays until what is said last has gone through
			delete(f.meet.greets, id)
		}
	}
	say("a game closed after %s, %d open", time.Since(g.began).Round(time.Second), len(f.meet.games))
}

// Made at most once a second, however many ask.
func (f *front) theList(now time.Time) []byte {
	m := &f.meet
	if m.list != nil && now.Sub(m.listAt) < time.Second {
		return m.list
	}
	shown, playing := []*hosted{}, 0
	for _, g := range m.games {
		playing += g.People
		if g.listed {
			shown = append(shown, g)
		}
	}
	sort.Slice(shown, func(i, k int) bool { return shown[i].began.After(shown[k].began) })
	m.list, _ = json.Marshal(map[string]any{"is": "list", "games": shown[:min(len(shown), mostInList)], "playing": playing})
	m.listAt = now
	return m.list
}

// ---- introductions

func (f *front) findGame(l *line, who counted, w *words, now time.Time) {
	m := &f.meet
	ask := w.Ask[:min(len(w.Ask), 12)] // so that the answer to a question they gave up is not taken for the next one's
	no := func(why string) {
		l.say(map[string]string{"is": "no", "why": why, "ask": ask})
	}
	if !who.take(1, float64(findsPerMinute)/60, float64(findsPerMinute)/2, now, func(p *person) *bucket { return &p.finds }) {
		no("later")
		return
	}
	g := m.games[w.Code]
	// guessing: after a few wrong ones from one place, or many from everywhere, only those are heard for a while whose
	// question tells them nothing: the code is in the list, or they were invited. It may be a neighbour who guesses
	q := who[len(who)-1]
	q.wrong.take(0, float64(wrongPerMinute)/60, float64(wrongPerMinute), now)
	m.wrong.take(0, float64(allWrong)/60, float64(allWrong), now)
	if (q.wrong.left < 1 || m.wrong.left < 1) && w.Pass == "" && (g == nil || !g.listed) {
		no("later")
		return
	}
	if g == nil || w.Pass != "" && !same(w.Pass, g.pass) {
		q.wrong.left = max(0, q.wrong.left-1)
		m.wrong.left = max(0, m.wrong.left-1)
		f.refused.Add(1)
		if w.Pass != "" {
			no("over") // the code may be somebody else's by now: whether it is, is not said
		} else {
			no("none")
		}
		return
	}
	at, home := places(w.At), together(l.from, g.house)
	inside := []netip.Addr{}
	for _, a := range at {
		if home && a.Addr().IsPrivate() {
			inside = append(inside, a.Addr())
		}
	}
	ahead, neighbours, nearby := 0, 0, 0
	for _, x := range m.greets {
		if x.game == g && !x.relayed && !x.up {
			ahead++
			if x.house == house(l.from) {
				neighbours++
			}
			if street(x.house) == street(l.from) {
				nearby++
			}
		}
	}
	switch {
	case g.refuses(l.from, home, inside):
		no("none")
		return
	case g.Key != gameKey(w.Key):
		no("old")
		return
	case g.line == nil || !g.told:
		no("moment")
		return
	case g.People >= g.Places:
		no("full")
		return
	case ahead >= greetsAhead || neighbours >= aheadHouse || nearby >= 2*aheadHouse || !g.greets.take(1, 2, 30, now):
		no("later")
		return
	}
	id, token := make([]byte, 8), make([]byte, 16)
	rand.Read(id)
	rand.Read(token)
	x := &greeting{id: hex.EncodeToString(id), token: token, game: g, house: house(l.from), inside: inside, began: now}
	m.greets[x.id] = x
	theirs, maybeTheirs := toldOf(at, l.from, home)
	hosts, maybeHosts := toldOf(g.at, g.line.from, home)
	tell := func(to *line, is string, sure, unsure []string, direct bool) {
		what := map[string]any{"is": is, "id": x.id, "token": hex.EncodeToString(token), "sure": sure, "unsure": unsure, "direct": direct, "hard": w.Hard || g.hard}
		if is == "meet" {
			what["code"], what["pass"], what["ask"] = g.Code, g.pass, ask
		}
		to.say(what)
	}
	six := func(at []netip.AddrPort) bool { // no router changes anything there
		for _, a := range at {
			if a.Addr().Is6() {
				return true
			}
		}
		return false
	}
	direct := len(theirs)+len(maybeTheirs) > 0 && len(hosts)+len(maybeHosts) > 0 && (home || !(w.Hard && g.hard) || six(at) && six(g.at))
	tell(g.line, "guest", theirs, maybeTheirs, direct)
	tell(l, "meet", hosts, maybeHosts, direct)
}

// ---- through the middle

func relays(p *person) *int { return &p.relays }

func (f *front) serveRelay(s *socket, from netip.Addr, first []byte, out func([]byte)) {
	m := &f.meet
	side, id, token := int(first[8]), hex.EncodeToString(first[9:17]), append([]byte{}, first[17:relaySize]...)
	now := time.Now()
	f.mu.Lock()
	m.begin()
	who := f.counted(from, now)
	x := m.greets[id]
	if who == nil || now.Before(who[0].blocked) || x == nil || subtle.ConstantTimeCompare(x.token, token) != 1 || who[len(who)-1].relays >= relayEnds {
		f.mu.Unlock()
		f.refused.Add(1)
		return
	}
	if !x.relayed {
		there := 0
		for _, o := range m.greets {
			if o.relayed && o.game == x.game {
				there++
			}
		}
		if m.relays >= maxRelays || there >= relaysPerGame {
			f.mu.Unlock()
			f.refused.Add(1)
			return
		}
		x.relayed = true
		m.relays++
	}
	who.add(1, relays)
	me := &end{out: out, shut: func() { s.c.Close() }}
	if old := x.ends[side]; old != nil {
		old.shut()
	}
	x.ends[side] = me
	if x.ends[1-side] != nil {
		me.out([]byte("DESIRI~"))
		x.ends[1-side].out([]byte("DESIRI~"))
	} else if side == 0 && x.game.line != nil {
		x.game.line.say(map[string]string{"is": "relay", "id": id})
	}
	f.mu.Unlock()
	defer func() {
		f.mu.Lock()
		who.add(-1, relays)
		if x.ends[side] == me {
			x.ends[side], x.lost = nil, time.Now()
		}
		f.mu.Unlock()
	}()
	// only the game's own packets, so that it is no use for anything else
	var bytes, bad bucket
	rate := relayUpRate
	if side == 1 {
		rate = relayRate
	}
	b := make([]byte, 2048)
	for {
		n, err := s.read(b)
		if err != nil {
			return
		}
		now := time.Now()
		if _, _, ok := enetRead(b[:n], side == 1); !ok {
			f.refused.Add(1)
			if !bad.take(1, badFades, badLimit, now) {
				return
			}
			continue
		}
		if !bytes.take(float64(n), float64(rate), float64(rate*2), now) {
			continue
		}
		f.mu.Lock()
		to := x.ends[1-side]
		if to != nil && !m.bytes.take(float64(n), float64(relayAll), float64(relayAll), now) {
			to = nil
		}
		f.mu.Unlock()
		if to != nil {
			to.out(b[:n])
		}
	}
}

// Once a second, with mu held.
func (f *front) sweepMeeting(now time.Time) {
	m := &f.meet
	for _, g := range m.games {
		if g.line == nil && now.Sub(g.lost) > grace {
			f.endGame(g)
		}
	}
	for id, x := range m.greets {
		some := x.ends[0] != nil || x.ends[1] != nil
		both := x.ends[0] != nil && x.ends[1] != nil
		if !x.relayed && now.Sub(x.began) > greetTime || x.relayed && !both && now.Sub(x.lost) > relayGone && now.Sub(x.began) > relayGone ||
			x.relayed && !x.game.over.IsZero() && now.Sub(x.game.over) > relayOver {
			if some {
				for _, e := range x.ends {
					if e != nil {
						e.shut()
					}
				}
			}
			if x.relayed {
				m.relays--
			}
			delete(m.greets, id)
		}
	}
}
