package main

// The least a WebSocket server needs to carry datagrams in binary messages. Caddy stands in front of it.

import (
	"bufio"
	"crypto/sha1"
	"encoding/base64"
	"encoding/binary"
	"errors"
	"io"
	"net"
	"net/http"
	"strings"
	"time"
)

type socket struct {
	c     net.Conn
	r     *bufio.Reader
	pings bucket
}

func upgrade(w http.ResponseWriter, r *http.Request) (*socket, error) {
	key := r.Header.Get("Sec-WebSocket-Key")
	if r.Method != http.MethodGet || !strings.EqualFold(r.Header.Get("Upgrade"), "websocket") || len(key) < 16 || len(key) > 64 ||
		r.Header.Get("Sec-WebSocket-Version") != "13" {
		http.Error(w, "Desiri", http.StatusNotFound)
		return nil, errors.New("not a websocket")
	}
	h, ok := w.(http.Hijacker)
	if !ok {
		return nil, errors.New("no hijack")
	}
	c, rw, err := h.Hijack()
	if err != nil {
		return nil, err
	}
	sum := sha1.Sum([]byte(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"))
	c.SetDeadline(time.Now().Add(5 * time.Second))
	_, err = c.Write([]byte("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: " +
		base64.StdEncoding.EncodeToString(sum[:]) + "\r\n\r\n"))
	if err != nil {
		c.Close()
		return nil, err
	}
	c.SetDeadline(time.Time{})
	return &socket{c: c, r: rw.Reader}, nil
}

// The next binary message. Text, pieces and anything longer than a datagram end the connection.
func (s *socket) read(into []byte) (int, error) {
	for {
		s.c.SetReadDeadline(time.Now().Add(20 * time.Second))
		var h [14]byte
		if _, err := io.ReadFull(s.r, h[:2]); err != nil {
			return 0, err
		}
		op, n := h[0]&0x0f, int(h[1]&0x7f)
		if h[0]&0xf0 != 0x80 || h[1]&0x80 == 0 || n == 127 {
			return 0, errors.New("frame")
		}
		if n == 126 {
			if _, err := io.ReadFull(s.r, h[2:4]); err != nil {
				return 0, err
			}
			n = int(binary.BigEndian.Uint16(h[2:4]))
		}
		if n > len(into) || op >= 8 && n > 125 {
			return 0, errors.New("too long")
		}
		var mask [4]byte
		if _, err := io.ReadFull(s.r, mask[:]); err != nil {
			return 0, err
		}
		if _, err := io.ReadFull(s.r, into[:n]); err != nil {
			return 0, err
		}
		for i := range into[:n] {
			into[i] ^= mask[i&3]
		}
		switch op {
		case 2:
			return n, nil
		case 9, 10: // ping and pong: the datagrams keep it alive, neither needs a word
			if !s.pings.take(1, 3, 10, time.Now()) {
				return 0, errors.New("pings")
			}
		default:
			return 0, io.EOF
		}
	}
}

func (s *socket) write(b []byte) error {
	f := make([]byte, 0, len(b)+4)
	f = append(f, 0x82)
	if len(b) < 126 {
		f = append(f, byte(len(b)))
	} else {
		f = append(f, 126, byte(len(b)>>8), byte(len(b)))
	}
	s.c.SetWriteDeadline(time.Now().Add(5 * time.Second))
	_, err := s.c.Write(append(f, b...))
	return err
}
