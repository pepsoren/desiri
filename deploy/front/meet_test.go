package main

import (
	"bufio"
	"encoding/binary"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/netip"
	"slices"
	"strings"
	"testing"
	"time"
)

const key1 = "0011223344556677"

// A front with nothing but the WebSocket side, and people at addresses of their own choice, as Caddy would write them.
type hall struct {
	t *testing.T
	f *front
	s *httptest.Server
}

func open(t *testing.T) *hall {
	f := &front{houses: map[netip.Addr]*person{}, flows: map[netip.AddrPort]*flow{}, byPort: map[uint16]*flow{}, rooms: map[int]*room{}}
	s := httptest.NewServer(http.HandlerFunc(f.serveWS))
	t.Cleanup(s.Close)
	return &hall{t, f, s}
}

func set[T any](t *testing.T, what *T, to T) {
	was := *what
	*what = to
	t.Cleanup(func() { *what = was })
}

type caller struct {
	t *testing.T
	c net.Conn
	r *bufio.Reader
}

func (h *hall) call(from string) *caller {
	h.t.Helper()
	c, err := net.Dial("tcp", h.s.Listener.Addr().String())
	if err != nil {
		h.t.Fatal(err)
	}
	h.t.Cleanup(func() { c.Close() })
	fmt.Fprintf(c, "GET /desiri HTTP/1.1\r\nHost: x\r\nConnection: Upgrade\r\nUpgrade: websocket\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: MDAwMDAwMDAwMDAwMDAwMA==\r\nX-Forwarded-For: 9.9.9.9, %s\r\n\r\n", from)
	r := bufio.NewReader(c)
	a, err := http.ReadResponse(r, nil)
	if err != nil || a.StatusCode != 101 {
		return nil
	}
	return &caller{h.t, c, r}
}

func (c *caller) send(b []byte) {
	f := []byte{0x82, 0x80 | 126, 0, 0, 0, 0, 0, 0}
	binary.BigEndian.PutUint16(f[2:], uint16(len(b)))
	c.c.Write(append(f, b...))
}

// Nil: the connection has ended, or nothing came.
func (c *caller) read() []byte {
	c.c.SetReadDeadline(time.Now().Add(400 * time.Millisecond))
	h := make([]byte, 4)
	if _, err := io.ReadFull(c.r, h[:2]); err != nil {
		return nil
	}
	n := int(h[1])
	if n == 126 {
		io.ReadFull(c.r, h[2:4])
		n = int(binary.BigEndian.Uint16(h[2:]))
	}
	b := make([]byte, n)
	io.ReadFull(c.r, b)
	return b
}

type said map[string]any

func (c *caller) hear() said {
	b := c.read()
	if b == nil {
		return nil
	}
	s := said{}
	if json.Unmarshal(b, &s) != nil {
		return nil
	}
	return s
}

// A line to the meeting point, and its first words.
func (h *hall) line(from string, w said) (*caller, said) {
	h.t.Helper()
	c := h.call(from)
	if c == nil {
		return nil, nil
	}
	b, _ := json.Marshal(w)
	c.send(append([]byte("DESIRI@\x01"), b...))
	return c, c.hear()
}

func (c *caller) ask(w said) said {
	b, _ := json.Marshal(w)
	c.send(b)
	return c.hear()
}

// Until all that was said before has been looked at.
func (c *caller) settle() {
	for m := c.ask(said{"do": "here"}); m != nil && m["is"] != "here"; m = c.hear() {
	}
}

func (c *caller) tell(w said) {
	b, _ := json.Marshal(w)
	c.send(b)
}

func a_game(w said) said {
	g := said{"do": "host", "host": "Ana", "map": "city", "bots": "normal", "people": 1, "places": 10, "listed": true, "key": key1, "at": []string{"1.1.1.1:5000", "192.168.1.7:5000"}}
	for k, v := range w {
		g[k] = v
	}
	return g
}

func finding(code any, w said) said {
	g := said{"do": "find", "code": code, "key": key1, "at": []string{"2.2.2.2:6000", "192.168.1.9:6000"}}
	for k, v := range w {
		g[k] = v
	}
	return g
}

func want(t *testing.T, got, wanted any, what string) {
	t.Helper()
	if fmt.Sprint(got) != fmt.Sprint(wanted) {
		t.Errorf("%s: %v, not %v", what, got, wanted)
	}
}

func TestIntroduction(t *testing.T) {
	h := open(t)
	host, a := h.line("1.1.1.1", a_game(nil))
	code := a["code"].(string)
	want(t, len(code), 4, "letters")
	want(t, strings.Trim(code, letters), "", "others than ours")
	guest, l := h.line("2.2.2.2", said{"do": "list"})
	want(t, l["playing"], 1, "people")
	g := l["games"].([]any)[0].(map[string]any)
	want(t, []any{g["code"], g["host"], g["map"], g["people"], g["key"]}, []any{code, "Ana", "city", 1, key1}, "the list")
	text, _ := json.Marshal(l)
	if strings.Contains(string(text), "1.1.1.1") || strings.Contains(string(text), a["secret"].(string)) || strings.Contains(string(text), a["pass"].(string)) || strings.Contains(string(text), "at") && strings.Contains(string(text), "5000") {
		t.Error("the list says too much: ", string(text))
	}
	m, to := guest.ask(finding(code, nil)), host.hear()
	want(t, []any{m["is"], m["sure"], m["unsure"], m["direct"], m["pass"]}, []any{"meet", []string{"1.1.1.1:5000"}, []string{}, true, a["pass"]}, "what the guest hears")
	want(t, []any{to["is"], to["sure"], to["unsure"], to["id"], to["token"], to["pass"]}, []any{"guest", []string{"2.2.2.2:6000"}, []string{}, m["id"], m["token"], nil}, "what the host hears")
	brother, _ := h.line("1.1.1.1", said{"do": "here"})
	m = brother.ask(finding(code, said{"at": []string{"1.1.1.1:7000", "192.168.1.8:7000"}}))
	want(t, m["sure"], []string{"1.1.1.1:5000", "192.168.1.7:5000"}, "in the same house also the addresses inside")
	host.hear()
	m = guest.ask(finding(code, said{"at": []string{"8.8.8.8:6000", "9.9.9.9:6000", "7.7.7.7:6000"}}))
	want(t, host.hear()["unsure"], []string{"8.8.8.8:6000", "9.9.9.9:6000"}, "addresses that are not where the line comes from")
	host.tell(a_game(said{"do": "now", "hard": true}))
	host.ask(said{"do": "here"})
	want(t, guest.ask(finding(code, said{"hard": true}))["direct"], false, "two moody routers")
	host.hear()
	want(t, guest.ask(finding(code, said{"at": []string{"192.168.1.9:6000"}}))["direct"], false, "a guest that knows no address of its own outside")
	host.hear()
	want(t, []any{guest.ask(finding(code, nil))["is"], guest.ask(finding(code, nil))["is"], guest.ask(finding(code, nil))["is"], guest.ask(finding(code, nil))["why"]}, []any{"meet", "meet", "meet", "later"}, "one house, more and more on their way")
	other, _ := h.line("4.4.4.4", said{"do": "here"})
	want(t, other.ask(finding(code, nil))["is"], "meet", "and somebody else")
}

func TestAnswers(t *testing.T) {
	h := open(t)
	host, a := h.line("1.1.1.1", a_game(said{"at": nil, "listed": false}))
	guest, l := h.line("2.2.2.2", said{"do": "list"})
	want(t, len(l["games"].([]any)), 0, "a game with a code only in the list")
	want(t, l["playing"], 1, "but its people count")
	code, pass := a["code"], a["pass"]
	why := func(w said) any { return guest.ask(finding(code, w))["why"] }
	want(t, why(nil), "moment", "a host that has not said where it is")
	host.tell(a_game(said{"do": "now", "people": 10}))
	host.ask(said{"do": "here"})
	want(t, why(nil), "full", "ten in it")
	host.tell(a_game(said{"do": "now"}))
	host.ask(said{"do": "here"})
	want(t, why(said{"key": "8811223344556677"}), "old", "another version")
	want(t, why(said{"pass": pass}), nil, "invited")
	want(t, why(said{"pass": strings.Repeat("A", 22)}), "over", "invited to another game that had this code")
	want(t, guest.ask(finding("BBBB", said{"pass": pass}))["why"], "over", "invited to one that is gone")
	want(t, guest.ask(finding("BBBB", nil))["why"], "none", "a wrong code")
	want(t, []any{guest.ask(finding("BBBB", said{"ask": "7"}))["ask"], guest.ask(finding(code, said{"ask": "8", "pass": pass}))["ask"]}, []any{"7", "8"}, "every answer says to what")
	host.tell(said{"do": "close"})
	host.settle()
	want(t, why(nil), "none", "after the host closed it")
}

func TestLineDrops(t *testing.T) {
	set(t, &grace, 300*time.Millisecond)
	h := open(t)
	host, a := h.line("1.1.1.1", a_game(nil))
	guest, _ := h.line("2.2.2.2", said{"do": "here"})
	host.c.Close()
	time.Sleep(50 * time.Millisecond)
	want(t, guest.ask(finding(a["code"], nil))["why"], "moment", "while the host is away")
	thief, b := h.line("3.3.3.3", a_game(said{"code": a["code"], "secret": strings.Repeat("A", 22)}))
	if b["code"] == a["code"] {
		t.Error("a code taken without its secret")
	}
	thief.c.Close()
	host, b = h.line("5.5.5.5", a_game(said{"code": a["code"], "secret": a["secret"]}))
	want(t, []any{b["code"], b["pass"]}, []any{a["code"], a["pass"]}, "back with the secret")
	second, b := h.line("1.1.1.1", a_game(said{"code": a["code"], "secret": a["secret"]}))
	want(t, b["code"], a["code"], "back before the old line was noticed to be dead")
	if host.read() != nil {
		t.Error("the old line lives on")
	}
	second.c.Close()
	time.Sleep(400 * time.Millisecond)
	h.f.mu.Lock()
	h.f.sweepMeeting(time.Now())
	left := h.f.meet.games[a["code"].(string)]
	h.f.mu.Unlock()
	if left != nil {
		t.Error("a game stays though its host is gone")
	}
}

func TestGuessing(t *testing.T) {
	set(t, &wrongPerMinute, 5)
	set(t, &allWrong, 12)
	set(t, &findsPerMinute, 600)
	h := open(t)
	_, open := h.line("1.1.1.1", a_game(nil))
	_, hidden := h.line("1.1.1.2", a_game(said{"listed": false}))
	guess := func(from string, n int) (out []any) {
		c, _ := h.line(from, said{"do": "here"})
		for range n {
			out = append(out, c.ask(finding("AAAA", nil))["why"])
		}
		return append(out, c.ask(finding(hidden["code"], nil))["is"])
	}
	want(t, guess("2001:db8:1:1::1", 6), []any{"none", "none", "none", "none", "none", "later", "no"}, "guessing")
	want(t, guess("2001:db8:1:2::1", 1), []any{"later", "no"}, "from the street next to it")
	want(t, guess("2.2.2.2", 4), []any{"none", "none", "none", "none", "meet"}, "from elsewhere")
	want(t, guess("2.2.2.3", 4), []any{"none", "none", "none", "later", "no"}, "from everywhere")
	c, _ := h.line("2.2.2.4", said{"do": "here"})
	near, _ := h.line("2001:db8:1:2::7", said{"do": "here"})
	want(t, []any{near.ask(finding(open["code"], nil))["is"], near.ask(finding(hidden["code"], said{"pass": hidden["pass"]}))["is"]}, []any{"meet", "meet"}, "a neighbour of who guesses: a listed one, an invitation")
	want(t, []any{c.ask(finding(open["code"], nil))["is"], c.ask(finding(hidden["code"], said{"pass": hidden["pass"]}))["is"], c.ask(finding(hidden["code"], nil))["why"]},
		[]any{"meet", "meet", "later"}, "while many guess: a listed one, an invitation, a bare code")
}

func TestLimits(t *testing.T) {
	set(t, &gamesPerHouse, 2)
	set(t, &maxGames, 3)
	set(t, &linesPerHouse, 3)
	set(t, &gamesPerHour, 3)
	h := open(t)
	one, _ := h.line("1.1.1.1", a_game(nil))
	h.line("1.1.1.1", a_game(nil))
	three, a := h.line("1.1.1.1", a_game(nil))
	want(t, a["why"], "later", "a third game from one house")
	if _, a = h.line("1.1.1.1", said{"do": "here"}); a != nil {
		t.Error("a fourth line from one house")
	}
	one.tell(said{"do": "close"})
	one.ask(said{"do": "here"})
	want(t, three.ask(a_game(nil))["is"], "hosting", "after one was closed")
	three.tell(said{"do": "close"})
	want(t, three.ask(a_game(nil))["why"], "later", "a fourth in the hour")
	h.line("1.1.1.2", a_game(nil))
	h.line("1.1.1.3", a_game(nil))
	_, a = h.line("1.1.1.4", a_game(nil))
	want(t, a["why"], "full", "more than there may be")
	flood, _ := h.line("1.1.1.5", said{"do": "here"})
	for range 60 {
		flood.tell(said{"do": "here"})
	}
	n := 0
	for flood.read() != nil {
		n++
	}
	if n > 45 {
		t.Error("a flood of words is answered: ", n)
	}
	for _, bad := range []string{`{"do":"nothing"}`, `{`, `[]`, `{"do":"now","people":"many"}`, `{"do":"now","at":[1]}`} {
		c, _ := h.line("1.1.1.6", said{"do": "here"})
		c.send([]byte(bad))
		if b := c.read(); b != nil {
			t.Error("an answer to ", bad, ": ", string(b))
		}
		c.c.Close()
		time.Sleep(20 * time.Millisecond)
	}
	h.f.mu.Lock()
	want(t, h.f.sockets, 0, "of the places for the shared server taken")
	h.f.mu.Unlock()
}

func TestWhatIsSaidOfAGame(t *testing.T) {
	h := open(t)
	c, _ := h.line("1.1.1.1", a_game(said{"host": "\u202eAna\n\u200b" + strings.Repeat("x", 400), "map": "../../etc", "bots": "<b>", "people": -5, "places": 1000, "key": "zz",
		"crews": []int{-3, 99}, "score": []int{1, 2}}))
	g := c.ask(said{"do": "list"})["games"].([]any)[0].(map[string]any)
	want(t, []any{g["host"], g["map"], g["bots"], g["people"], g["places"], g["key"]}, []any{"Ana" + strings.Repeat("x", 13), "", "", 0, 10, ""}, "cleaned")
	want(t, []any{g["crews"], g["score"]}, []any{[]int{0, 5}, nil}, "the people of each crew, and no score in the lobby")
	for _, x := range []struct{ crews, score, crewsOut, scoreOut any }{
		{[]int{2, 1}, []int{3, 4}, []int{2, 1}, []int{3, 4}},
		{[]int{1, 2, 3}, []int{1 << 40, -1}, []int{1, 2}, []int{5, 0}},
		{nil, nil, nil, nil},
	} {
		h := open(t)
		c, _ := h.line("1.1.1.1", a_game(said{"playing": true, "crews": x.crews, "score": x.score}))
		g := c.ask(said{"do": "list"})["games"].([]any)[0].(map[string]any)
		want(t, []any{g["crews"], g["score"]}, []any{x.crewsOut, x.scoreOut}, "during a match")
	}
	want(t, cleanName(" \u200b "), "Player", "a name of nothing")
}

func TestAddresses(t *testing.T) {
	bad := []string{"127.0.0.1:5000", "0.0.0.0:5000", "224.0.0.1:5000", "255.255.255.255:5000", "192.168.1.255:5000", "10.0.0.0:5000", "169.254.1.1:5000", "1.1.1.1:53", "1.1.1.1:0", "1.1.1.1", "a.b:5000",
		"[::1]:5000", "[::]:5000", "[fe80::1]:5000", "[fe80::1%eth0]:5000", "[ff02::1]:5000", "[::ffff:127.0.0.1]:5000", "[::ffff:1.1.1.1]:5000", "[2002:7f00:1::]:5000", "[2001::1]:5000", "[fd00::1]:5000", "240.0.0.1:5000",
		"100.64.0.1:5000", "100.101.102.103:41641", "100.127.255.254:5000", "198.18.0.1:5000", "198.19.255.1:5000", "192.0.0.1:5000", "[64:ff9b::a00:1]:5000"}
	want(t, len(places(bad)), 0, "of those nobody may be sent to")
	want(t, len(places([]string{"1.1.1.1:5000", "192.168.1.7:5000", "10.0.0.5:5000", "[2a00:1:2::3]:5000", "100.63.0.1:5000", "100.128.0.1:5000", "198.17.0.1:5000", "192.0.2.1:5000"})), 8, "of those that may")
	many := []string{}
	for i := range 100 {
		many = append(many, fmt.Sprintf("8.8.8.%d:5000", i+1))
	}
	sure, unsure := toldOf(places(many), netip.MustParseAddr("8.8.8.8"), false)
	want(t, []int{len(sure), len(unsure)}, []int{1, 2}, "targets out of a hundred")
}

// A packet of the game with that in it.
func packet(text string) []byte {
	return append([]byte{0, 0, 7, 0, 0, 1, 0, 1, 0, byte(len(text))}, text...)
}

func enter(m said, side byte) []byte {
	id, _ := hex.DecodeString(m["id"].(string))
	token, _ := hex.DecodeString(m["token"].(string))
	return slices.Concat([]byte("DESIRI~\x01"), []byte{side}, id, token)
}

func TestRelay(t *testing.T) {
	set(t, &relaysPerGame, 1)
	h := open(t)
	host, a := h.line("1.1.1.1", a_game(nil))
	guest, _ := h.line("2.2.2.2", said{"do": "here"})
	m := guest.ask(finding(a["code"], nil))
	host.hear()
	g := h.call("2.2.2.2")
	bad := enter(m, 0)
	bad[len(bad)-1] ^= 1
	g.send(bad)
	if g.read() != nil || g.read() != nil {
		t.Error("a wrong token")
	}
	g = h.call("2.2.2.2")
	g.send(enter(m, 0))
	want(t, host.hear(), said{"is": "relay", "id": m["id"]}, "the host is called")
	o := h.call("1.1.1.1")
	o.send(enter(m, 1))
	want(t, []string{string(g.read()), string(o.read())}, []string{"DESIRI~", "DESIRI~"}, "both are there")
	g.send(packet("up"))
	o.send(packet("down"))
	want(t, []string{string(o.read()), string(g.read())}, []string{string(packet("up")), string(packet("down"))}, "packets")
	g.send([]byte("GET / HTTP/1.1"))
	o.send([]byte("GET / HTTP/1.1"))
	if a, b := o.read(), g.read(); a != nil || b != nil {
		t.Error("something else goes through: ", string(a), string(b))
	}
	g.c.Close()
	time.Sleep(30 * time.Millisecond)
	g = h.call("2.2.2.2")
	g.send(enter(m, 0))
	want(t, []string{string(g.read()), string(o.read())}, []string{"DESIRI~", "DESIRI~"}, "one end drops and is back")
	g.send(packet("again"))
	want(t, string(o.read()), string(packet("again")), "and goes on")
	m2 := guest.ask(finding(a["code"], nil))
	host.hear()
	g2 := h.call("2.2.2.2")
	g2.send(enter(m2, 0))
	if g2.read() != nil || host.read() != nil {
		t.Error("more relays than one game may have")
	}
	b := append([]byte{0, 0, 7, 0, 0, 1, 0, 1, 3, 222}, make([]byte, 990)...)
	for i, way := range [][2]*caller{{g, o}, {o, g}} {
		most, n := []int{relayUpRate, relayRate}[i], 0
		for range 400 {
			way[0].send(b)
		}
		for x := way[1].read(); x != nil; x = way[1].read() {
			n += len(x)
		}
		if n > 2*most+most/2 || n < most {
			t.Error("bytes through at once: ", n)
		}
	}
	h.f.mu.Lock()
	for _, x := range h.f.meet.greets {
		x.began = x.began.Add(-time.Hour)
	}
	h.f.mu.Unlock()
	g.c.Close()
	o.c.Close()
	time.Sleep(30 * time.Millisecond)
	h.f.mu.Lock()
	for _, x := range h.f.meet.greets {
		x.lost = x.lost.Add(-time.Hour)
	}
	h.f.sweepMeeting(time.Now())
	want(t, []int{len(h.f.meet.greets), h.f.meet.relays}, []int{0, 0}, "left over")
	for _, p := range h.f.houses {
		if p.relays != 0 {
			t.Error("ends that are gone still count")
		}
	}
	h.f.mu.Unlock()
}

// Whoever is both ends of a relay has a line for anything.
func TestRelayForItself(t *testing.T) {
	h := open(t)
	host, a := h.line("1.1.1.1", a_game(nil))
	n, all := 0, []*caller{}
	for i := range 4 { // all of them one customer's
		from := fmt.Sprintf("2001:db8:1:%x::1", i+1)
		c, _ := h.line(from, said{"do": "here"})
		for range 3 {
			m := c.ask(finding(a["code"], nil))
			if m["is"] != "meet" {
				t.Fatal(m)
			}
			x, y := h.call(from), h.call(from)
			x.send(enter(m, 0))
			y.send(enter(m, 1))
			if string(x.read()) == "DESIRI~" {
				n++
				all = append(all, x, y)
			}
		}
	}
	want(t, n, relayEnds/2, "relays with both ends in one street")
	x, y := all[2], all[3]
	y.read()
	for range 4 * badLimit {
		x.send([]byte("not the game's"))
	}
	for range 3 {
		if b := x.read(); b != nil {
			t.Error("still there after much that is not the game's: ", string(b))
		}
	}
	if x.send(packet("x")); y.read() != nil {
		t.Error("and still carries")
	}
	host.tell(said{"do": "close"})
	host.settle()
	sweep := func(after time.Duration) int {
		h.f.mu.Lock()
		defer h.f.mu.Unlock()
		h.f.sweepMeeting(time.Now().Add(after))
		return h.f.meet.relays
	}
	want(t, sweep(relayOver/2), n, "just after the game: what is said last goes through")
	want(t, sweep(relayOver+time.Second), 0, "relays after their game")
}

// One customer has 65536 houses, and takes nothing away from the others with them.
func TestOneStreet(t *testing.T) {
	h := open(t)
	host, a := h.line("1.1.1.1", a_game(nil))
	at := func(i int) string { return fmt.Sprintf("2001:db8:1:%x::1", i+1) }
	games, there := 0, []*caller{}
	for i := range 60 {
		if c, b := h.line(at(i), a_game(said{"listed": false})); b != nil {
			there = append(there, c)
			if b["is"] == "hosting" {
				games++
			}
		}
	}
	want(t, []int{games, len(there)}, []int{2 * gamesPerHouse, 2 * linesPerHouse}, "games and lines")
	ways := 0
	for i := range 40 {
		if there[i%len(there)].ask(finding(a["code"], nil))["is"] == "meet" {
			ways++
		}
	}
	want(t, ways, 2*aheadHouse, "introductions to one game")
	good, _ := h.line("7.7.7.7", said{"do": "here"})
	want(t, good.ask(finding(a["code"], nil))["is"], "meet", "and somebody else")
	ids := []any{}
	for m := host.hear(); m != nil; m = host.hear() {
		ids = append(ids, m["id"])
	}
	want(t, len(ids), ways+1, "of whom the host heard")
	for _, id := range ids[:2] {
		host.tell(said{"do": "up", "id": id})
	}
	host.ask(said{"do": "here"})
	next, _ := h.line("2001:db8:2::1", said{"do": "here"})
	want(t, next.ask(finding(a["code"], nil))["is"], "meet", "somebody from the next street")
	h.f.mu.Lock()
	h.f.houses[street(netip.MustParseAddr(at(0)))].finds = bucket{}
	h.f.mu.Unlock()
	want(t, there[len(there)-1].ask(finding(a["code"], nil))["is"], "meet", "who is there is not on their way any more")
}

func TestRemoved(t *testing.T) {
	h := open(t)
	host, a := h.line("1.1.1.1", a_game(nil))
	come := func(from string, at ...string) any {
		c, _ := h.line(from, said{"do": "here"})
		m := c.ask(finding(a["code"], said{"at": at, "pass": a["pass"]}))
		c.c.Close()
		if m["is"] == "meet" {
			host.hear()
			return m["id"]
		}
		return m["why"]
	}
	out := func(id any) {
		host.tell(said{"do": "up", "id": id})
		host.tell(said{"do": "out", "id": id})
		host.ask(said{"do": "here"})
	}
	out(come("2.2.2.2", "2.2.2.2:6000", "192.168.1.9:6000"))
	want(t, come("2.2.2.2", "2.2.2.2:6001", "192.168.1.9:6001"), "none", "who was removed comes back")
	want(t, len(come("3.3.3.3", "3.3.3.3:6000", "192.168.1.9:6000").(string)), 16, "somebody else")
	out(come("1.1.1.1", "1.1.1.1:6000", "192.168.1.9:6000"))
	want(t, come("1.1.1.1", "1.1.1.1:6001", "192.168.1.9:6001"), "none", "the same inside the host's house")
	want(t, len(come("1.1.1.1", "1.1.1.1:6001", "192.168.1.8:6001").(string)), 16, "their brother")
	want(t, come("1.1.1.1", "1.1.1.1:6001"), "none", "who does not say which of them it is")
	other, b := h.line("5.5.5.5", a_game(nil))
	other.tell(said{"do": "out", "id": come("4.4.4.4", "4.4.4.4:6000")})
	other.ask(said{"do": "here"})
	want(t, len(come("4.4.4.4", "4.4.4.4:6000").(string)), 16, "another host's word about it")
	c, _ := h.line("2.2.2.2", said{"do": "here"})
	want(t, c.ask(finding(b["code"], nil))["is"], "meet", "another game")
}

// Where the meeting point stands, Caddy sees what everybody is called inside.
func TestItsOwnHouse(t *testing.T) {
	h := open(t)
	host, a := h.line("192.168.100.7", a_game(said{"at": []string{"6.6.6.6:5000", "192.168.100.7:5000"}}))
	c, _ := h.line("192.168.100.8", said{"do": "here"})
	want(t, c.ask(finding(a["code"], said{"at": []string{"6.6.6.6:6000", "192.168.100.8:6000"}}))["sure"], []string{"192.168.100.7:5000"}, "two in it")
	want(t, host.hear()["sure"], []string{"192.168.100.8:6000"}, "and the other way round")
	c, _ = h.line("7.7.7.7", said{"do": "here"})
	m := c.ask(finding(a["code"], said{"at": []string{"7.7.7.7:6000", "192.168.100.9:6000"}}))
	want(t, []any{m["sure"], m["unsure"], host.hear()["sure"]}, []any{[]string{}, []string{"6.6.6.6:5000"}, []string{"7.7.7.7:6000"}}, "one in it and one outside")
}

func TestPings(t *testing.T) {
	h := open(t)
	c, _ := h.line("1.1.1.1", said{"do": "here"})
	ping := []byte{0x89, 0x80, 0, 0, 0, 0}
	for range 5 {
		c.c.Write(ping)
	}
	want(t, c.ask(said{"do": "here"})["is"], "here", "after a few pings")
	for range 100 {
		c.c.Write(ping)
	}
	if c.ask(said{"do": "here"}) != nil {
		t.Error("a flood of pings is borne")
	}
}

func TestHellos(t *testing.T) {
	hello := func(id byte) []byte {
		b := make([]byte, 52)
		b[0], b[1], b[4], b[5], b[47] = 0x8f, 0xff, 0x82, 0xff, id
		return b
	}
	_, _, ok := enetCommands(hello(7))
	id, is := helloOf(hello(7))
	want(t, []any{ok, id, is}, []any{true, 7, true}, "a hello")
	_, _, ok = enetCommands(append(hello(7), hello(8)[4:]...))
	want(t, ok, false, "two in one packet")
	_, _, ok = enetCommands(append([]byte{0x8f, 0xff, 0, 0, 5, 0, 0, 1}, hello(8)[4:]...))
	want(t, ok, false, "one after something else")
	_, is = helloOf(packet("x"))
	want(t, is, false, "something else")
}
