package main

// What is said on the wire before ENet: a question, an answer, a ticket. See net/door.gd for the other end.
//
//	question  "DESIRI?" version nonce(8), padded to 256 bytes
//	answer    "DESIRI!" version nonce(8) ticket(16) flags people places key(8) len+version len+link   never longer than the question
//	ticket    "DESIRI+" version ticket(16)       no reply, ever
//
// The answer is the only thing sent to an address that has not proved it is real, and it is smaller than what
// was asked, so the server is no use for flooding others. The ticket proves the address: only whoever got the
// answer there knows it. Without one, nothing reaches the game.

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/binary"
	"net/netip"
	"time"
)

const (
	wireVersion  = 1
	questionSize = 256
	ticketSize   = 16
	flagUp       = 1
	flagFull     = 2
	maxDatagram  = 1400
)

type status struct {
	Up      bool   `json:"up"`
	Full    bool   `json:"full"`
	People  int    `json:"people"`
	Places  int    `json:"places"`
	Key     string `json:"key"` // 16 hex digits
	Version string `json:"version"`
	Link    string `json:"link,omitempty"`
}

func isQuestion(b []byte) bool {
	return len(b) == questionSize && string(b[:7]) == "DESIRI?" && b[7] == wireVersion
}

func isTicket(b []byte) bool {
	return len(b) == 8+ticketSize && string(b[:7]) == "DESIRI+" && b[7] == wireVersion
}

// who an address belongs to: one house has one v4 address, or a whole /64
func house(a netip.Addr) netip.Addr {
	a = a.Unmap().WithZone("")
	if a.Is4() {
		return a
	}
	p, _ := a.Prefix(64)
	return p.Addr()
}

type tickets struct{ secret [32]byte }

func (t *tickets) make(a netip.Addr, minute int64) []byte {
	m := hmac.New(sha256.New, t.secret[:])
	b := house(a).As16()
	m.Write(b[:])
	binary.Write(m, binary.LittleEndian, minute)
	return m.Sum(nil)[:ticketSize]
}

func (t *tickets) good(a netip.Addr, ticket []byte, now time.Time) bool {
	m := now.Unix() / 60
	return hmac.Equal(ticket, t.make(a, m)) || hmac.Equal(ticket, t.make(a, m-1))
}

func answer(q []byte, s status, ticket []byte, key []byte) []byte {
	b := append(make([]byte, 0, questionSize), "DESIRI!"...)
	b = append(b, wireVersion)
	b = append(b, q[8:16]...)
	b = append(b, ticket...)
	var f byte
	if s.Up {
		f |= flagUp
	}
	if s.Full {
		f |= flagFull
	}
	b = append(b, f, byte(min(s.People, 255)), byte(min(s.Places, 255)))
	b = append(b, key...)
	for _, part := range []struct {
		s   string
		max int
	}{{s.Version, 16}, {s.Link, 160}} {
		p := part.s
		if len(p) > part.max {
			p = ""
		}
		b = append(b, byte(len(p)))
		b = append(b, p...)
	}
	return b
}

// The longest packet the two ends may send each other. Not every line carries ENet's own 1392.
const longest = 1200

// Both ends keep to the size in the player's hello, so a smaller one is written into it.
// Only for a datagram that enetCommands found good.
func shorten(b []byte) {
	o := 2
	if binary.BigEndian.Uint16(b)&0x8000 != 0 {
		o = 4
	}
	if len(b) >= o+48 && b[o]&0x0f == 2 && binary.BigEndian.Uint32(b[o+8:]) > longest {
		binary.BigEndian.PutUint32(b[o+8:], longest)
	}
}

// Reads one ENet datagram the way ENet will, and counts its commands. Refuses what a Desiri client never
// sends: pieces of big packets (they reserve memory), commands that do not add up, anything unknown.
func enetCommands(b []byte) (int, bool) {
	if len(b) < 2 || len(b) > maxDatagram {
		return 0, false
	}
	id := binary.BigEndian.Uint16(b)
	if id&0x4000 != 0 { // compressed: not used
		return 0, false
	}
	o := 2
	if id&0x8000 != 0 {
		o = 4
	}
	if len(b) <= o {
		return 0, len(b) == o
	}
	n := 0
	for o < len(b) {
		if len(b)-o < 4 {
			return n, false
		}
		size, data := 0, -1
		switch b[o] & 0x0f {
		case 1: // acknowledge
			size = 8
		case 2: // connect
			size = 48
		case 4: // disconnect
			size = 8
		case 5: // ping
			size = 4
		case 6: // reliable
			size, data = 6, 4
		case 7, 9: // unreliable, unsequenced
			size, data = 8, 6
		case 10: // bandwidth limit
			size = 12
		case 11: // throttle
			size = 16
		default:
			return n, false
		}
		if len(b)-o < size {
			return n, false
		}
		if data >= 0 {
			size += int(binary.BigEndian.Uint16(b[o+data:]))
		}
		o += size
		n++
	}
	return n, o == len(b)
}
