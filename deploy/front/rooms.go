package main

// Private rooms: a Godot of its own for a group of friends, started when somebody asks for one and stopped when they
// have gone. Who opens one gets its name and a secret, and gives both to friends as a code (net/join_code.gd). Who comes
// with a code proves that they know the secret without saying it. One Godot is kept warm, so that opening takes no time.

import (
	"crypto/hmac"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/hex"
	"encoding/pem"
	"fmt"
	"net"
	"net/netip"
	"os/exec"
	"time"
)

var (
	maxRooms       = setting("DESIRI_ROOMS", 6)
	roomsPerHouse  = setting("DESIRI_ROOMS_PER_HOUSE", 2) // open at once, by one address
	roomsPerHour   = setting("DESIRI_ROOMS_PER_HOUR", 6)  // opened by it
	flowsPerRoom   = setting("DESIRI_FLOWS_PER_ROOM", 16) // as many as Godot takes: ten, and some to be told that it is full
	wrongPerMinute = setting("DESIRI_WRONG_PER_MINUTE", 10)
	keepWarm       = setting("DESIRI_WARM_ROOM", 1) != 0
	nobodyCame     = time.Duration(setting("DESIRI_ROOM_UNUSED_SECONDS", 60)) * time.Second
	nobodyLeft     = time.Duration(setting("DESIRI_ROOM_EMPTY_SECONDS", 120)) * time.Second
)

const startTime = 20 * time.Second // a Godot may take before it says its first word

// All of it but `game` is guarded by front.mu.
type room struct {
	game
	number int  // of its port, and in the log: the name is part of the code
	given  bool // to somebody. Not: the warm one
	name   string
	secret string
	house  netip.Addr // who opened it,
	nonce  string     // with which question,
	sealed []byte     // and the answer
	inside time.Time  // when somebody was last in it, or else when it was given
	used   bool       // somebody has been
}

// ---- opening

// The answer to somebody who wants a room, or nil for silence. They ask again until it is not "wait".
func (f *front) opening(b []byte, from netip.Addr) []byte {
	now := time.Now()
	ticket, nonce, key := readOpening(b)
	if !f.tickets.good(from, ticket, now) {
		f.refused.Add(1)
		return nil
	}
	h := house(from)
	f.mu.Lock()
	defer f.mu.Unlock()
	p := f.person(h, now)
	if p == nil || now.Before(p.blocked) || !p.asks.take(1, float64(asksPerSec), float64(asksPerSec*2), now) {
		return nil
	}
	for _, r := range f.rooms {
		if r.given && r.house == h && r.nonce == string(nonce) {
			if !r.up(now) {
				return roomAnswer(nonce, roomWait, nil)
			}
			return roomAnswer(nonce, roomYes, r.sealed)
		}
	}
	block, _ := pem.Decode(key)
	if block == nil {
		return nil
	}
	parsed, err := x509.ParsePKIXPublicKey(block.Bytes)
	public, ok := parsed.(*rsa.PublicKey)
	if err != nil || !ok || public.Size() != sealedSize || public.E != 65537 {
		return nil
	}
	given, theirs := 0, 0
	for _, r := range f.rooms {
		if r.given {
			given++
			if r.house == h {
				theirs++
			}
		}
	}
	if given >= maxRooms || f.stopping {
		return roomAnswer(nonce, roomFull, nil)
	}
	if theirs >= roomsPerHouse || !p.opens.take(1, float64(roomsPerHour)/3600, float64(roomsPerHour), now) {
		return roomAnswer(nonce, roomLater, nil)
	}
	r := f.warm()
	if r == nil {
		if r = f.start(); r == nil {
			return roomAnswer(nonce, roomFull, nil)
		}
	}
	name, secret := make([]byte, 4), make([]byte, 16)
	rand.Read(name)
	rand.Read(secret)
	r.name, r.secret = hex.EncodeToString(name), base64.RawURLEncoding.EncodeToString(secret)
	if r.sealed, err = rsa.EncryptPKCS1v15(rand.Reader, public, []byte(r.name+"-"+r.secret)); err != nil {
		return nil
	}
	r.given, r.house, r.nonce, r.inside = true, h, string(nonce), now
	say("room %d opened by %s, %d open", r.number, short(h), given+1)
	if !r.up(now) {
		return roomAnswer(nonce, roomWait, nil)
	}
	return roomAnswer(nonce, roomYes, r.sealed)
}

// The one nobody has yet. With mu held.
func (f *front) warm() *room {
	for _, r := range f.rooms {
		if !r.given && !r.ending {
			return r
		}
	}
	return nil
}

// ---- coming in

// The room somebody proves to know the secret of. A room that is not there and a wrong secret are the same to whoever
// asks, also in the time it takes, and after a few of them nothing they say is looked at for a while. With mu held.
func (f *front) proven(p *person, name string, ticket, proof []byte, now time.Time) (*room, byte) {
	p.wrong.take(0, float64(wrongPerMinute)/60, float64(wrongPerMinute), now)
	if p.wrong.left < 1 {
		return nil, roomLater
	}
	secret := f.nobody
	var there *room
	for _, r := range f.rooms {
		if r.given && !r.ending && r.name == name {
			there, secret = r, r.secret
		}
	}
	m := hmac.New(sha256.New, []byte(secret))
	m.Write(ticket)
	if !hmac.Equal(proof, m.Sum(nil)) || there == nil {
		p.wrong.left--
		f.refused.Add(1)
		return nil, roomNo
	}
	return there, roomYes
}

// The answer to "is this code any good", or nil for silence.
func (f *front) aboutRoom(b []byte, from netip.Addr) []byte {
	now := time.Now()
	ticket, proof, name, nonce := readKey(b)
	if !f.tickets.good(from, ticket, now) {
		f.refused.Add(1)
		return nil
	}
	f.mu.Lock()
	defer f.mu.Unlock()
	p := f.person(house(from), now)
	if p == nil || now.Before(p.blocked) || !p.asks.take(1, float64(asksPerSec), float64(asksPerSec*2), now) {
		return nil
	}
	r, how := f.proven(p, name, ticket, proof, now)
	if r != nil && r.flows >= flowsPerRoom {
		how = roomFull
	}
	return roomAnswer(nonce, how, nil)
}

// ---- running them

// Another Godot for a room, nil if there are enough. With mu held.
func (f *front) start() *room {
	if f.stopping || f.roomPort == 0 {
		return nil
	}
	number := 0
	for i := 1; i <= maxRooms && number == 0; i++ {
		if f.rooms[i] == nil {
			number = i
		}
	}
	if number == 0 {
		return nil
	}
	port := f.roomPort + number - 1
	r := &room{number: number}
	r.at = &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1), Port: port}
	r.most = flowsPerRoom
	// of an option said twice the last one counts
	cmd, ended, err := launch(append(append([]string{}, f.command...), fmt.Sprintf("--port=%d", port), "--room"), fmt.Sprintf("%d: ", number))
	if err != nil {
		say("cannot start a room: %v", err)
		return nil
	}
	f.rooms[number] = r
	f.running.Add(1)
	go f.watch(r, cmd, ended)
	return r
}

// Until its Godot has ended. A room does not come back.
func (f *front) watch(r *room, cmd *exec.Cmd, ended <-chan error) {
	defer f.running.Done()
	began := time.Now()
	tick := time.NewTicker(time.Second)
	defer tick.Stop()
	why := ""
	for why == "" {
		select {
		case err := <-ended:
			why = fmt.Sprintf("its game stopped: %v", err)
		case <-tick.C:
			why = f.done(r, began)
		case <-f.stop:
			why = "the end"
		}
	}
	f.mu.Lock()
	r.ending = true // nobody new
	var on []*flow
	for _, fl := range f.byPort {
		if fl.to == &r.game {
			on = append(on, fl)
		}
	}
	given := r.given
	f.mu.Unlock()
	finish(cmd, ended)
	for _, fl := range on {
		f.shut(fl)
	}
	f.mu.Lock()
	delete(f.rooms, r.number)
	f.mu.Unlock()
	if given || why != "the end" {
		say("room %d closed after %s: %s", r.number, time.Since(began).Round(time.Second), why)
	}
}

// Why a room should end now, "" if it should not.
func (f *front) done(r *room, began time.Time) string {
	now := time.Now()
	if r.hangs(began, now) {
		return "it hangs"
	}
	f.mu.Lock()
	defer f.mu.Unlock()
	if !r.given {
		return ""
	}
	if s := r.state.Load(); s != nil && s.People > 0 {
		r.used, r.inside = true, now
	}
	switch away := now.Sub(r.inside); {
	case !r.used && away > nobodyCame:
		return "nobody came"
	case r.used && away > nobodyLeft:
		return "empty"
	}
	return ""
}

// One Godot more than there are rooms given, while there is a place for it. If it does not start, not again at once.
func (f *front) keepOneWarm() {
	wait := time.Second
	for keepWarm && maxRooms > 0 {
		f.mu.Lock()
		began, r := time.Now(), f.warm()
		if r == nil && time.Duration(time.Now().UnixNano()-f.heardAt.Load()) < 4*time.Second { // the match everybody shares comes first
			r = f.start()
		}
		f.mu.Unlock()
		for r != nil && !r.up(time.Now()) && time.Since(began) < startTime {
			time.Sleep(200 * time.Millisecond)
		}
		if r != nil && !r.up(time.Now()) {
			wait = min(wait*2, time.Minute)
		} else {
			wait = time.Second
		}
		select {
		case <-f.stop:
			return
		case <-time.After(wait):
		}
	}
}

// For the health check and the scripts on this machine: rooms given, and people in them.
func (f *front) inRooms() (rooms, people int) {
	f.mu.Lock()
	defer f.mu.Unlock()
	for _, r := range f.rooms {
		if r.given {
			rooms++
			if s := r.state.Load(); s != nil {
				people += s.People
			}
		}
	}
	return
}
