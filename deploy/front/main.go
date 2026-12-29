// The door of the Desiri server. It owns the open UDP port, answers "are you there", lets in only what comes
// from an address that proved itself and looks like the game's own traffic, keeps every limit per address, and
// passes the rest to Godot on this machine's loopback. It also starts Godot, and starts it again if it stops.
//
//	front [-listen :8810] [-ws :8811] [-rooms 8830] -- godot-server args...
//	front -ask host:8810        ask a server, print its answer, exit 0 if a game is up
package main

import (
	"bufio"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"net/netip"
	"os"
	"os/exec"
	"os/signal"
	"runtime"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"syscall"
	"time"
)

func setting(name string, usual int) int {
	if n, err := strconv.Atoi(os.Getenv(name)); err == nil {
		return n
	}
	return usual
}

var (
	maxFlows     = setting("DESIRI_FLOWS", 32)          // connections to the match everybody shares; for rooms see rooms.go
	maxPerHouse  = setting("DESIRI_FLOWS_PER_HOUSE", 6) // from one address, wherever they go
	newPerMinute = setting("DESIRI_NEW_PER_MINUTE", 20) // and new ones from it
	asksPerSec   = setting("DESIRI_ASKS_PER_SECOND", 10)
	packetRate   = setting("DESIRI_PACKETS_PER_SECOND", 240) // an honest client sends about 70
	byteRate     = setting("DESIRI_BYTES_PER_SECOND", 48000) // and 10 thousand bytes
	commandRate  = setting("DESIRI_COMMANDS_PER_SECOND", 600)
	blockTime    = time.Duration(setting("DESIRI_BLOCK_SECONDS", 120)) * time.Second
)

const (
	quiet     = 15 * time.Second // without a packet a flow is gone,
	goodbye   = 2 * time.Second  // or after a goodbye, so that those who come and go do not fill the places
	maxHouses = 20000            // addresses remembered at once
	badLimit  = 150              // refused packets before a flow is cut,
	badFades  = 10               // so many forgiven a second: honest play has none at all
)

// ---- limits

type bucket struct {
	left float64
	at   time.Time
}

func (b *bucket) take(n, rate, burst float64, now time.Time) bool {
	if b.at.IsZero() {
		b.left = burst
	} else {
		b.left = min(burst, b.left+now.Sub(b.at).Seconds()*rate)
	}
	b.at = now
	if b.left < n {
		return false
	}
	b.left -= n
	return true
}

func (b *bucket) full(rate, burst float64, now time.Time) bool {
	return b.at.IsZero() || b.left+now.Sub(b.at).Seconds()*rate >= burst
}

type person struct { // everything from one address
	asks, joins bucket
	opens       bucket // rooms,
	wrong       bucket // and secrets that were none
	flows       int
	sockets     int    // open WebSockets, with or without a flow
	hosts       bucket // games on their own computers, see meet.go,
	finds       bucket // ways to one,
	lists       bucket
	lines       int // and what is open for that
	relays      int
	blocked     time.Time
	seen        time.Time
}

// Whether nothing would be lost by forgetting them.
func (p *person) idle(now time.Time) bool {
	return p.flows == 0 && p.sockets == 0 && p.lines == 0 && p.relays == 0 && now.After(p.blocked) &&
		p.hosts.full(float64(gamesPerHour)/3600, float64(gamesPerHour), now) &&
		p.opens.full(float64(roomsPerHour)/3600, float64(roomsPerHour), now) && p.wrong.full(float64(wrongPerMinute)/60, float64(wrongPerMinute), now)
}

// ---- one Godot, and one connection to it

type game struct {
	at      *net.UDPAddr // where it listens
	state   atomic.Pointer[status]
	heardAt atomic.Int64
	most    int  // connections,
	flows   int  // and those there are, with front.mu
	ending  bool // nobody new, with front.mu
}

func (g *game) up(now time.Time) bool {
	return now.UnixNano()-g.heardAt.Load() < int64(4*time.Second)
}

func (g *game) hangs(began, now time.Time) bool {
	last := time.Unix(0, g.heardAt.Load())
	if last.Before(began) {
		last = began.Add(startTime) // it may take a while to start
	}
	return now.Sub(last) > 10*time.Second
}

type flow struct {
	to       *game
	house    netip.Addr
	game     *net.UDPConn // to Godot; its local port is how Godot knows this one
	out      func([]byte) // to the player
	seen     atomic.Int64
	bye      atomic.Bool
	mu       sync.Mutex
	packets  bucket
	bytes    bucket
	commands bucket
	hello    uint32 // of its one ENet
	greeted  bool
	bad      float64
	badAt    time.Time
	over     sync.Once
	gone     chan struct{}
}

type front struct {
	mu      sync.Mutex
	houses  map[netip.Addr]*person
	flows   map[netip.AddrPort]*flow // UDP only
	byPort  map[uint16]*flow         // all, by the port Godot sees
	allAsks bucket
	sockets int
	tickets tickets
	udp     *net.UDPConn
	game    // the match everybody shares
	rooms   map[int]*room
	meet    meeting // of games on other people's computers
	key     atomic.Pointer[[]byte]
	link    string

	command  []string // starts a Godot
	roomPort int      // the first one's, 0 for no rooms
	nobody   string   // the secret of a room that is not there
	stopping bool     // with mu
	stop     chan struct{}
	running  sync.WaitGroup // every Godot

	refused, blocked, asked atomic.Int64
}

func (f *front) person(a netip.Addr, now time.Time) *person { // with mu held
	p := f.houses[a]
	if p == nil {
		if len(f.houses) >= maxHouses { // somebody makes addresses up: forget one that has nothing going on
			for old, x := range f.houses {
				if x.idle(now) {
					delete(f.houses, old)
					break
				}
			}
			if len(f.houses) >= maxHouses {
				return nil
			}
		}
		p = &person{}
		f.houses[a] = p
	}
	p.seen = now
	return p
}

// Everybody an address counts as: its house, and its street if that is something else. Whoever has one line of the new
// kind has 65536 houses, so the street is held to the same limits, with twice the room. Nil: no place to remember them.
type counted []*person

func (f *front) counted(a netip.Addr, now time.Time) counted { // with mu held
	c := counted{f.person(house(a), now)}
	if s := street(a); s != house(a) {
		c = append(c, f.person(s, now))
	}
	for _, p := range c {
		if p == nil {
			return nil
		}
	}
	return c
}

// Whether there are fewer than `most` of these.
func (c counted) below(most int, which func(*person) *int) bool {
	for i, p := range c {
		if *which(p) >= most*(i+1) {
			return false
		}
	}
	return true
}

func (c counted) add(n int, which func(*person) *int) {
	for _, p := range c {
		*which(p) += n
	}
}

func (c counted) take(n, rate, burst float64, now time.Time, which func(*person) *bucket) bool {
	for i, p := range c {
		if !which(p).take(n/float64(i+1), rate, burst, now) {
			return false
		}
	}
	return true
}

func sockets(p *person) *int { return &p.sockets }

func short(a netip.Addr) string { // for the log: enough to tell two apart, not enough to find anyone
	if a.Is4() {
		b := a.As4()
		return fmt.Sprintf("%d.%d.x.x", b[0], b[1])
	}
	b := a.As16()
	return fmt.Sprintf("%02x%02x:%02x%02x::x", b[0], b[1], b[2], b[3])
}

func (f *front) status(now time.Time) status {
	s := status{}
	if p := f.state.Load(); p != nil {
		s = *p
	}
	s.Up = f.up(now)
	s.Link = f.link
	return s
}

// The answer to a question, or nil if this address asks too much.
func (f *front) reply(q []byte, from netip.Addr) []byte {
	now := time.Now()
	h := house(from)
	f.mu.Lock()
	ok := f.allAsks.take(1, 500, 1000, now)
	if ok {
		p := f.person(h, now)
		ok = p != nil && now.After(p.blocked) && p.asks.take(1, float64(asksPerSec), float64(asksPerSec*2), now)
	}
	f.mu.Unlock()
	if !ok {
		return nil
	}
	f.asked.Add(1)
	key := make([]byte, 8)
	if k := f.key.Load(); k != nil {
		key = *k
	}
	a := answer(q, f.status(now), f.tickets.make(from, now.Unix()/60), key)
	if from.Unmap().IsLoopback() { // the scripts: a restart would throw these out as well
		rooms, people := f.inRooms()
		a = append(a, byte(rooms), byte(min(people, 255)))
	}
	return a
}

// A new connection for whoever showed a good ticket (b is one), or the key to a room. nil if there is no place.
func (f *front) open(from netip.Addr, b []byte, out func([]byte)) *flow {
	now := time.Now()
	ticket := b[8 : 8+ticketSize]
	if !f.tickets.good(from, ticket, now) {
		f.refused.Add(1)
		return nil
	}
	h := house(from)
	f.mu.Lock()
	defer f.mu.Unlock()
	p := f.person(h, now)
	if p == nil || now.Before(p.blocked) || p.flows >= maxPerHouse {
		f.refused.Add(1)
		return nil
	}
	to := &f.game
	if isKey(b) {
		_, proof, name, _ := readKey(b)
		r, _ := f.proven(p, name, ticket, proof, now)
		if r == nil {
			return nil
		}
		to = &r.game
	}
	if to.flows >= to.most || !p.joins.take(1, float64(newPerMinute)/60, float64(newPerMinute), now) {
		f.refused.Add(1)
		return nil
	}
	c, err := net.DialUDP("udp4", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1)}, to.at)
	if err != nil {
		return nil
	}
	fl := &flow{to: to, house: h, game: c, out: out, gone: make(chan struct{})}
	fl.seen.Store(now.UnixNano())
	p.flows++
	to.flows++
	f.byPort[c.LocalAddr().(*net.UDPAddr).AddrPort().Port()] = fl
	go func() { // what Godot says to them
		b := make([]byte, 65536)
		for {
			n, err := c.Read(b)
			if err != nil {
				select {
				case <-fl.gone:
					return
				default: // Godot is starting again: nobody listens for a moment
					time.Sleep(20 * time.Millisecond)
					continue
				}
			}
			out(b[:n])
		}
	}()
	return fl
}

func (f *front) shut(fl *flow) {
	fl.over.Do(func() {
		close(fl.gone)
		fl.game.Close()
		f.mu.Lock()
		delete(f.byPort, fl.game.LocalAddr().(*net.UDPAddr).AddrPort().Port())
		for a, x := range f.flows {
			if x == fl {
				delete(f.flows, a)
			}
		}
		if p := f.houses[fl.house]; p != nil {
			p.flows--
		}
		fl.to.flows--
		f.mu.Unlock()
	})
}

func (f *front) block(fl *flow, why string) {
	f.mu.Lock()
	if p := f.houses[fl.house]; p != nil {
		p.blocked = time.Now().Add(blockTime)
	}
	f.mu.Unlock()
	f.blocked.Add(1)
	say("blocked %s: %s", short(fl.house), why)
	f.shut(fl)
}

// One datagram from a player with a flow, on its way to Godot.
func (f *front) pass(fl *flow, b []byte) {
	now := time.Now()
	n, bye, ok := enetCommands(b)
	hello, greets := helloOf(b)
	fl.mu.Lock()
	ok = ok && !(greets && fl.greeted && hello != fl.hello)
	if ok {
		ok = fl.packets.take(1, float64(packetRate), float64(packetRate*2), now) &&
			fl.bytes.take(float64(len(b)), float64(byteRate), float64(byteRate*2), now) &&
			fl.commands.take(float64(n), float64(commandRate), float64(commandRate*2), now)
	}
	if ok && greets {
		fl.hello, fl.greeted = hello, true
	}
	fl.bad = max(0, fl.bad-badFades*now.Sub(fl.badAt).Seconds())
	fl.badAt = now
	if !ok {
		fl.bad++
	}
	cut := fl.bad > badLimit
	fl.mu.Unlock()
	if cut {
		f.block(fl, "flood")
		return
	}
	if !ok {
		f.refused.Add(1)
		return
	}
	fl.seen.Store(now.UnixNano())
	fl.bye.Store(bye)
	shorten(b)
	fl.game.Write(b)
}

// ---- the two ways in

func (f *front) serveUDP() {
	b := make([]byte, 2048)
	for {
		n, from, err := f.udp.ReadFromUDPAddrPort(b)
		if err != nil {
			continue
		}
		p := b[:n]
		f.mu.Lock()
		fl := f.flows[from]
		if fl != nil && isEntry(p) && (fl.bye.Load() || !f.leadsTo(p, fl.to)) && f.tickets.good(from.Addr(), p[8:8+ticketSize], time.Now()) {
			// that port was somebody's who went, perhaps elsewhere: this is another ENet
			f.mu.Unlock()
			f.shut(fl)
			fl = nil
		} else {
			f.mu.Unlock()
		}
		if a, asked := f.said(p, from.Addr()); asked {
			if a != nil {
				f.udp.WriteToUDPAddrPort(a, from)
			}
		} else if fl != nil && !isEntry(p) {
			f.pass(fl, p)
		} else if fl == nil && isEntry(p) {
			to := from
			if fl = f.open(from.Addr(), p, func(b []byte) { f.udp.WriteToUDPAddrPort(b, to) }); fl != nil {
				f.mu.Lock()
				f.flows[from] = fl
				f.mu.Unlock()
			}
		} else {
			f.refused.Add(1)
		}
	}
}

// If b is something to be answered: the answer, nil for silence.
func (f *front) said(b []byte, from netip.Addr) (answer []byte, asked bool) {
	switch {
	case isQuestion(b):
		return f.reply(b, from), true
	case isOpening(b):
		return f.opening(b, from), true
	case isAsking(b):
		return f.aboutRoom(b, from), true
	}
	return nil, false
}

func isEntry(b []byte) bool {
	return isTicket(b) || isKey(b)
}

// Whether that entry is to this game. With mu held.
func (f *front) leadsTo(b []byte, to *game) bool {
	if isTicket(b) {
		return to == &f.game
	}
	_, _, name, _ := readKey(b)
	for _, r := range f.rooms {
		if &r.game == to {
			return r.name == name
		}
	}
	return false
}

func (f *front) serveWS(w http.ResponseWriter, r *http.Request) {
	// Only Caddy reaches this port. It writes the visitor's address last, over whatever they sent.
	from, err := netip.ParseAddrPort(r.RemoteAddr)
	if err != nil {
		return
	}
	addr := from.Addr()
	if via := r.Header.Values("X-Forwarded-For"); len(via) > 0 {
		list := strings.Split(via[len(via)-1], ",")
		if a, err := netip.ParseAddr(strings.TrimSpace(list[len(list)-1])); err == nil {
			addr = a
		}
	}
	f.mu.Lock()
	who := f.counted(addr, time.Now())
	ok := who != nil && time.Now().After(who[0].blocked) && who.below(2*maxPerHouse, sockets) && f.sockets < 4*maxFlows &&
		who[0].asks.take(1, float64(asksPerSec), float64(asksPerSec*2), time.Now())
	if ok {
		who.add(1, sockets)
		f.sockets++
	}
	f.mu.Unlock()
	if !ok {
		http.Error(w, "Later", http.StatusTooManyRequests)
		return
	}
	uncount := sync.OnceFunc(func() {
		f.mu.Lock()
		who.add(-1, sockets)
		f.sockets--
		f.mu.Unlock()
	})
	defer uncount()
	s, err := upgrade(w, r)
	if err != nil {
		return
	}
	defer s.c.Close()
	send := make(chan []byte, 128)
	done := make(chan struct{})
	defer close(done)
	go func() {
		for {
			select {
			case b := <-send:
				if s.write(b) != nil {
					s.c.Close()
					return
				}
			case <-done:
				return
			}
		}
	}()
	out := func(b []byte) {
		c := append([]byte(nil), b...)
		for {
			select {
			case send <- c:
				return
			default: // they cannot keep up: old news is worth least
				select {
				case <-send:
				default:
				}
			}
		}
	}
	var fl *flow
	defer func() {
		if fl != nil {
			f.shut(fl)
		}
	}()
	b := make([]byte, 2048)
	for i := 0; ; i++ {
		n, err := s.read(b)
		if err != nil {
			return
		}
		p := b[:n]
		if i == 0 && (isMeet(p) || isRelay(p)) { // another matter, with limits of its own
			uncount()
			if isMeet(p) {
				f.serveMeet(s, addr, p, out)
			} else {
				f.serveRelay(s, addr, p, out)
			}
			return
		}
		a, asked := f.said(p, addr)
		switch {
		case asked:
			if a != nil {
				out(a)
			}
		case isEntry(p):
			if fl == nil {
				fl = f.open(addr, p, out)
			}
			if fl == nil {
				return
			}
		case fl != nil:
			f.pass(fl, p)
			select {
			case <-fl.gone:
				return
			default:
			}
		default:
			return
		}
	}
}

// ---- what Godot tells the front, once a second: who is on, and whom to cut off

func (f *front) serveStatus(c *net.UDPConn) {
	b := make([]byte, 4096)
	for {
		n, _, err := c.ReadFromUDPAddrPort(b)
		if err != nil {
			continue
		}
		var m struct {
			status
			Game int `json:"port"` // which of them says it
			Cut  []struct {
				Port uint16 `json:"port"`
				Why  string `json:"why"`
			} `json:"cut"`
		}
		if json.Unmarshal(b[:n], &m) != nil {
			continue
		}
		g := &f.game
		f.mu.Lock()
		for _, r := range f.rooms {
			if r.at.Port == m.Game {
				g = &r.game
			}
		}
		f.mu.Unlock()
		if g == &f.game {
			if m.Game != g.at.Port && m.Game != 0 { // the last word of a room that is gone
				continue
			}
			if k, err := hex.DecodeString(m.Key); err == nil && len(k) == 8 {
				f.key.Store(&k)
			}
		}
		s := m.status
		g.state.Store(&s)
		g.heardAt.Store(time.Now().UnixNano())
		for _, x := range m.Cut {
			f.mu.Lock()
			fl := f.byPort[x.Port]
			f.mu.Unlock()
			if fl != nil && fl.to == g {
				f.block(fl, x.Why)
			}
		}
	}
}

func (f *front) sweep() {
	told := [3]int64{}
	for i := 1; ; i++ {
		time.Sleep(time.Second)
		now := time.Now()
		var old []*flow
		f.mu.Lock()
		for _, fl := range f.byPort {
			if silent := time.Duration(now.UnixNano() - fl.seen.Load()); silent > quiet || silent > goodbye && fl.bye.Load() {
				old = append(old, fl)
			}
		}
		if i%10 == 0 {
			for a, p := range f.houses {
				if now.Sub(p.seen) > time.Minute && p.idle(now) {
					delete(f.houses, a)
				}
			}
		}
		f.sweepMeeting(now)
		flows, houses := len(f.byPort), len(f.houses)
		f.mu.Unlock()
		for _, fl := range old {
			f.shut(fl)
		}
		if i%60 == 0 {
			t := [3]int64{f.refused.Load(), f.blocked.Load(), f.asked.Load()}
			if t[0]-told[0] > 100 || t[1] != told[1] {
				say("last minute: %d refused, %d blocked, %d questions, %d connections, %d addresses", t[0]-told[0], t[1]-told[1], t[2]-told[2], flows, houses)
			}
			told = t
		}
	}
}

// ---- keeping Godot running

func say(format string, a ...any) {
	fmt.Printf("%s front: %s\n", time.Now().UTC().Format("01-02 15:04:05"), fmt.Sprintf(format, a...))
}

// Godot's own words, at most 20 lines a second and 400 letters a line. `who` stands before each.
func echo(r io.Reader, who string) {
	in := bufio.NewReaderSize(r, 4096)
	var lines bucket
	left, noise := 0, false
	for {
		line, more, err := in.ReadLine()
		if err != nil {
			return
		}
		text := string(line[:min(len(line), 400)])
		for more && err == nil {
			_, more, err = in.ReadLine()
		}
		// the engine says this about itself for every node, each time the game goes to sleep
		if strings.Contains(text, "disconnect a nonexistent connection") && strings.Contains(text, "'tree_exited'") {
			noise = true
			continue
		}
		if noise && strings.HasPrefix(strings.TrimSpace(text), "at: _disconnect") {
			continue
		}
		noise = false
		if !lines.take(1, 20, 100, time.Now()) {
			left++
			continue
		}
		if left > 0 {
			say("%d lines left out", left)
			left = 0
		}
		if text != "" {
			fmt.Printf("%s %s%s\n", time.Now().UTC().Format("01-02 15:04:05"), who, text)
		}
	}
}

// Starts a Godot. `ended` says when it is no more.
func launch(command []string, who string) (cmd *exec.Cmd, ended <-chan error, err error) {
	cmd = exec.Command(command[0], command[1:]...)
	r, w := io.Pipe()
	cmd.Stdout, cmd.Stderr = w, w
	cmd.SysProcAttr = &syscall.SysProcAttr{Pdeathsig: syscall.SIGKILL}
	go echo(r, who)
	if err = cmd.Start(); err != nil {
		w.Close()
		return nil, nil, err
	}
	done := make(chan error, 1)
	go func() {
		done <- cmd.Wait()
		close(done)
		w.Close()
	}()
	return cmd, done, nil
}

// Ends one, and comes back when it has.
func finish(cmd *exec.Cmd, ended <-chan error) {
	cmd.Process.Signal(syscall.SIGTERM)
	select {
	case <-ended:
	case <-time.After(3 * time.Second):
		cmd.Process.Kill()
		<-ended
	}
}

// The match everybody shares: started again whenever it ends.
func (f *front) keep() {
	defer f.running.Done()
	wait := time.Second
	for {
		began := time.Now()
		f.heardAt.Store(0)
		cmd, ended, err := launch(f.command, "")
		if err != nil {
			say("cannot start: %v", err)
			os.Exit(1)
		}
		tick := time.NewTicker(time.Second)
	watch:
		for {
			select {
			case err := <-ended:
				say("the game stopped after %s: %v", time.Since(began).Round(time.Second), err)
				break watch
			case <-tick.C:
				if f.hangs(began, time.Now()) {
					say("the game hangs, starting it again")
					cmd.Process.Kill()
				}
			case <-f.stop:
				finish(cmd, ended)
				return
			}
		}
		tick.Stop()
		if time.Since(began) > time.Minute {
			wait = time.Second
		}
		select {
		case <-time.After(wait):
		case <-f.stop:
			return
		}
		wait = min(wait*2, 30*time.Second)
	}
}

// ---- asking, for the health check and the scripts

func ask(where string) int {
	c, err := net.Dial("udp", where)
	if err != nil {
		fmt.Println(`{"up":false}`)
		return 1
	}
	q := make([]byte, questionSize)
	copy(q, "DESIRI?")
	q[7] = wireVersion
	rand.Read(q[8:16])
	b := make([]byte, 2048)
	for range 3 {
		began := time.Now()
		c.Write(q)
		c.SetReadDeadline(time.Now().Add(time.Second))
		n, err := c.Read(b)
		if err != nil || n < 45 || string(b[:7]) != "DESIRI!" || string(b[8:16]) != string(q[8:16]) {
			continue
		}
		s := status{Up: b[32]&flagUp != 0, Full: b[32]&flagFull != 0, People: int(b[33]), Places: int(b[34]), Key: hex.EncodeToString(b[35:43])}
		o := 43
		for _, to := range []*string{&s.Version, &s.Link} {
			if o < n && o+1+int(b[o]) <= n {
				*to = string(b[o+1 : o+1+int(b[o])])
				o += 1 + int(b[o])
			}
		}
		if o+2 <= n {
			s.Rooms, s.Inside = int(b[o]), int(b[o+1])
		}
		j, _ := json.Marshal(struct {
			status
			Ms float64 `json:"ms"`
		}{s, float64(time.Since(began).Microseconds()) / 1000})
		fmt.Println(string(j))
		if s.Up {
			return 0
		}
		return 1
	}
	fmt.Println(`{"up":false}`)
	return 1
}

func main() {
	listen := flag.String("listen", ":8810", "UDP, open to the world")
	ws := flag.String("ws", "", "TCP for Caddy, empty for none")
	inner := flag.String("game", "127.0.0.1:8820", "where Godot listens")
	tell := flag.String("tell", "127.0.0.1:8821", "where Godot tells who is on")
	rooms := flag.Int("rooms", 0, "the first of the ports for private rooms, 0 for none")
	where := flag.String("ask", "", "ask a server and print its answer")
	flag.Parse()
	if *where != "" {
		os.Exit(ask(*where))
	}
	runtime.GOMAXPROCS(1) // the game keeps a processor of its own, whatever arrives here
	f := &front{houses: map[netip.Addr]*person{}, flows: map[netip.AddrPort]*flow{}, byPort: map[uint16]*flow{}, rooms: map[int]*room{}, link: os.Getenv("DESIRI_BUILD_URL"),
		command: flag.Args(), stop: make(chan struct{}), nobody: rand.Text()}
	rand.Read(f.tickets.secret[:])
	f.most = maxFlows
	must := func(err error) {
		if err != nil {
			say("%v", err)
			os.Exit(1)
		}
	}
	var err error
	f.at, err = net.ResolveUDPAddr("udp4", *inner)
	must(err)
	at, err := net.ResolveUDPAddr("udp", *listen)
	must(err)
	f.udp, err = net.ListenUDP("udp", at)
	must(err)
	f.udp.SetReadBuffer(1 << 20)
	f.udp.SetWriteBuffer(1 << 20)
	at, err = net.ResolveUDPAddr("udp4", *tell)
	must(err)
	c, err := net.ListenUDP("udp4", at)
	must(err)
	go f.serveUDP()
	go f.serveStatus(c)
	go f.sweep()
	if *ws != "" {
		l, err := net.Listen("tcp", *ws)
		must(err)
		go (&http.Server{Handler: http.HandlerFunc(f.serveWS), ReadHeaderTimeout: 5 * time.Second, MaxHeaderBytes: 8192, ErrorLog: log.New(io.Discard, "", 0)}).Serve(l)
	}
	say("listening on %s", *listen)
	stop := make(chan os.Signal, 1)
	signal.Notify(stop, syscall.SIGTERM, syscall.SIGINT)
	if flag.NArg() > 0 {
		f.roomPort = *rooms
		f.running.Add(1)
		go f.keep()
		if f.roomPort > 0 {
			go f.keepOneWarm()
		}
	}
	<-stop
	f.mu.Lock()
	f.stopping = true
	f.mu.Unlock()
	close(f.stop)
	f.running.Wait()
}
