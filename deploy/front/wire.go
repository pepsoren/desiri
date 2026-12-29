package main

// What is said on the wire before ENet: a question, an answer, a ticket. See net/door.gd for the other end.
//
//	question  "DESIRI?" version nonce(8), padded to 256 bytes
//	answer    "DESIRI!" version nonce(8) ticket(16) flags people places key(8) len+version len+link   never longer than the question
//	ticket    "DESIRI+" version ticket(16)       no reply, ever: the way into the match everybody shares
//
// And about private rooms (rooms.go). None of it is answered without a good ticket:
//
//	opening   "DESIRI*" version ticket(16) nonce(8) RSA-2048 public key as PEM, padded to 512 bytes
//	key       "DESIRI=" version ticket(16) HMAC-SHA256(secret, ticket)(32) len+room      no reply: the way into that room
//	asking    the same, then nonce(8), padded to 256 bytes: is that key any good?
//	about     "DESIRI#" version nonce(8) how [room-secret for that public key(256)]     answers opening and asking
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
	openingSize  = 512
	sealedSize   = 256
	proofSize    = 32
	keyStart     = 8 + ticketSize + proofSize // of a key's room
)

// How it stands with a room.
const (
	roomYes   = iota
	roomNo    // no such room, or a wrong secret: which of them is not said
	roomWait  // it is starting, ask again
	roomFull  // no place in it, or no room left
	roomLater // too many from this address
)

type status struct {
	Up      bool   `json:"up"`
	Full    bool   `json:"full"`
	People  int    `json:"people"`
	Places  int    `json:"places"`
	Key     string `json:"key"` // 16 hex digits
	Version string `json:"version"`
	Link    string `json:"link,omitempty"`
	Rooms   int    `json:"rooms"` // these two are told to this machine alone
	Inside  int    `json:"in_rooms"`
}

func isQuestion(b []byte) bool {
	return len(b) == questionSize && string(b[:7]) == "DESIRI?" && b[7] == wireVersion
}

func isTicket(b []byte) bool {
	return len(b) == 8+ticketSize && string(b[:7]) == "DESIRI+" && b[7] == wireVersion
}

func isOpening(b []byte) bool {
	return len(b) == openingSize && string(b[:7]) == "DESIRI*" && b[7] == wireVersion
}

func readOpening(b []byte) (ticket, nonce, key []byte) {
	return b[8 : 8+ticketSize], b[8+ticketSize : 16+ticketSize], b[16+ticketSize:]
}

func isKey(b []byte) bool {
	return len(b) > keyStart && len(b) == keyStart+1+int(b[keyStart]) && string(b[:7]) == "DESIRI=" && b[7] == wireVersion
}

func isAsking(b []byte) bool {
	return len(b) == questionSize && string(b[:7]) == "DESIRI=" && b[7] == wireVersion && keyStart+1+int(b[keyStart])+8 <= len(b)
}

// Of a key, or of an asking: only that has a nonce.
func readKey(b []byte) (ticket, proof []byte, room string, nonce []byte) {
	end := keyStart + 1 + int(b[keyStart])
	return b[8 : 8+ticketSize], b[8+ticketSize : keyStart], string(b[keyStart+1 : end]), b[end:min(end+8, len(b))]
}

func roomAnswer(nonce []byte, how byte, sealed []byte) []byte {
	b := append(make([]byte, 0, 17+len(sealed)), "DESIRI#"...)
	b = append(b, wireVersion)
	b = append(b, nonce...)
	b = append(b, how)
	return append(b, sealed...)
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
// `bye`: they say that they are leaving.
func enetCommands(b []byte) (n int, bye, ok bool) {
	return enetRead(b, false)
}

// The same for what comes from the game's server, `fromServer`: that one does send pieces.
func enetRead(b []byte, fromServer bool) (n int, bye, ok bool) {
	if len(b) < 2 || len(b) > maxDatagram {
		return 0, false, false
	}
	id := binary.BigEndian.Uint16(b)
	if id&0x4000 != 0 { // compressed: not used
		return 0, false, false
	}
	o := 2
	if id&0x8000 != 0 {
		o = 4
	}
	if len(b) <= o {
		return 0, false, len(b) == o
	}
	start := o
	for o < len(b) {
		if len(b)-o < 4 {
			return n, bye, false
		}
		size, data := 0, -1
		switch b[o] & 0x0f {
		case 1: // acknowledge
			size = 8
		case 2: // connect: nobody says anything before that
			if fromServer || o != start {
				return n, bye, false
			}
			size = 48
		case 3: // the server's answer to it
			if !fromServer {
				return n, bye, false
			}
			size = 44
		case 4: // disconnect
			size, bye = 8, true
		case 5: // ping
			size = 4
		case 6: // reliable
			size, data = 6, 4
		case 7, 9: // unreliable, unsequenced
			size, data = 8, 6
		case 8, 12: // a piece
			if !fromServer {
				return n, bye, false
			}
			size, data = 24, 6
		case 10: // bandwidth limit
			size = 12
		case 11: // throttle
			size = 16
		default:
			return n, bye, false
		}
		if len(b)-o < size {
			return n, bye, false
		}
		if data >= 0 {
			size += int(binary.BigEndian.Uint16(b[o+data:]))
		}
		o += size
		n++
	}
	return n, bye, o == len(b)
}

// The number an ENet gives the connection it asks for, if that is a hello that enetCommands found good. A second number
// from the same place is a second connection for ENet, and holds another of its places.
func helloOf(b []byte) (id uint32, is bool) {
	o := 2
	if len(b) >= 2 && b[0]&0x80 != 0 {
		o = 4
	}
	if len(b) < o+48 || b[o]&0x0f != 2 {
		return 0, false
	}
	return binary.BigEndian.Uint32(b[o+40:]), true
}
