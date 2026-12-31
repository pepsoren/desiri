"""A crew mate points at something (game: main/pings.gd): a tongue click, as one mate to another. One for a place
or the cart, two quick ones for an enemy. A mouth and nothing else: nothing rings, so it is not a chime, a hit,
a reload or a menu click. Recordings only.

  . ../audio/env.sh; nice -n 19 $PY ping.py [ping ping_enemy]
"""
from kit import *

CLUCK, SHORT = 691911, 135515


def click(fsid, semis=0, secs=.08):
    return L(src(fsid), pitch=semis, hp=200, lp=9000, dur=secs, fout=secs * .5)[0]


@sound(1, lufs=-21, says='a tongue click: look there')
def ping(i):
    return mix((click(CLUCK), 0, 0), tail=.18, wet=-22, secs=.2)


@sound(1, lufs=-19, says='two quick tongue clicks: an enemy')
def ping_enemy(i):
    return mix((click(CLUCK, 2, .07), 0, -1), (click(SHORT, 0, .07), .09, 0), tail=.18, wet=-22, secs=.3)


if __name__ == '__main__': main()
