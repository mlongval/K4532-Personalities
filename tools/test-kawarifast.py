#!/usr/bin/env python3
"""Check a running Kawari personality through VICE's text monitor.

usage: test-kawarifast.py NAME   (kawari or kawarifast; the emulator is
                                  already up, monitor on 127.0.0.1:6510)

Run by tools/test-kawarifast.sh, inside the test container.  Text only.
"""
import re, socket, sys, time

NAME = sys.argv[1]
ROMS = '/opt/personalities/kawari/share/vice/C64/'
PROMPT = re.compile(rb'\(C:\$[0-9a-f]{4}\) $')
READY = 0xA480                  # BASIC is about to read a line
HZ = 985248.0                   # PAL


class Mon:
    def __init__(self, port=6510):
        for _ in range(300):
            try:
                self.s = socket.create_connection(('127.0.0.1', port), 1)
                break
            except OSError:
                time.sleep(0.1)
        else:
            sys.exit('monitor did not come up')
        self.s.sendall(b'\n')
        self.wait()
        self.s.settimeout(1.0)          # and anything that trails the first prompt
        try:
            while self.s.recv(65536):
                pass
        except socket.timeout:
            pass

    def wait(self, timeout=300):
        self.s.settimeout(timeout)
        buf = b''
        while not PROMPT.search(buf):
            d = self.s.recv(65536)
            if not d:
                sys.exit('monitor closed')
            buf += d
        return buf.decode('latin1')

    def cmd(self, c):
        self.s.sendall(c.encode('latin1') + b'\n')
        return self.wait()

    def brk(self, addr):
        return int(re.search(r'BREAK: (\d+)', self.cmd('break %04x' % addr)).group(1))

    def until(self, addr):
        b = self.brk(addr)
        self.cmd('g')
        self.cmd('del %d' % b)

    def sw(self):
        return int(re.search(r'(\d+)', self.cmd('sw').split('\n')[0]).group(1))

    def mem(self, a, b):
        data = []
        while a <= b:
            e = min(a + 0x3ff, b)
            for line in self.cmd('m %04x %04x' % (a, e)).split('\n'):
                x = re.match(r'>C:([0-9a-f]{4})  ((?:[0-9a-f]{2} {1,2}){1,16})', line)
                if x:
                    data += [int(v, 16) for v in x.group(2).split()]
            a = e + 1
        return bytes(data)

    def type(self, text):
        """type one line at READY, come back when BASIC is at READY again"""
        self.cmd('keybuf %s\\x0d' % text)
        self.until(READY)

    def screen(self):
        return [l.strip().lower() for l in self.cmd('sc').split('\n')
                if l.strip() and not l.startswith('(C:') and 'Displaying' not in l]

ok = True


def check(what, good, note=''):
    global ok
    ok &= bool(good)
    print('%-52s %s %s' % (what, 'PASS' if good else 'FAIL', note), flush=True)


m = Mon()
b = m.brk(READY)                # first, then reset: reset resumes
m.cmd('reset 0')
if 'a480' not in m.cmd('r').lower():
    m.cmd('g')
m.cmd('del %d' % b)

fast = NAME == 'kawarifast'
import os
pair = 'kawari' if os.path.exists(ROMS + 'kernal-kawari.bin') else 'fast'
basic = open(ROMS + ('basic-%s.bin' % pair if fast else 'basic-901226-01.bin'), 'rb').read()
kernal = open(ROMS + ('kernal-%s.bin' % pair if fast else 'kernal-901227-03.bin'), 'rb').read()
check('%s: the BASIC ROM in the machine' % NAME, m.mem(0xA000, 0xBFFF) == basic)
check('%s: the KERNAL ROM in the machine' % NAME, m.mem(0xE000, 0xFFFF) == kernal)
ext = fast and pair == 'kawari' and os.path.exists(ROMS + 'kawari-ext.bin')
if ext:
    check('%s: the extension ROM at $8000' % NAME, m.mem(0x8000, 0x9FFF) == open(ROMS + 'kawari-ext.bin', 'rb').read())
    check('boots as C-64 KAWARI FAST, 30719 BASIC BYTES FREE',
          any('c-64 kawari fast' in l for l in m.screen()) and any('30719' in l for l in m.screen()))
    check('the 16 MB REU is found', m.mem(0x02A3, 0x02A3)[0] == 0xF0)
    check('yellow on blue', m.mem(0x0286, 0x0286)[0] == 7 and m.mem(0xD800, 0xD800 + 80)[45] & 15 == 7)
else:
    check('boots to 38911 BASIC BYTES FREE', any('38911' in l for l in m.screen()))

# the directory of the utility disk in drive 8, timed
b = m.brk(0xA7E1)
m.cmd('keybuf \\x93load"$",8\\x0d')
m.cmd('g')
m.cmd('del %d' % b)
t0 = m.sw()
m.until(READY)
t = ((m.sw() - t0) % 2**64) / HZ
m.type('list')
s = m.screen()
check('LOAD"$",8 and LIST show the utility disk', any('blocks free' in l.lower() for l in s),
      '%.2f s' % t)

# the Kawari's hardware multiply: 300 * 200, before and after "VIC2"
def mul():
    m.type('\\x93d=53295:poked,1:poked+1,44:poked+2,0:poked+3,200:poked+4,0')
    m.type('h=peek(d+2):l=peek(d+3):print"r=";h*256+l')   # read first: the Kawari pair's own * uses these registers
    for l in m.screen():
        x = re.match(r'r= *(\d+)', l)
        if x:
            return int(x.group(1))
before = mul()
m.type('poke53311,86:poke53311,73:poke53311,67:poke53311,50')
after = mul()
check('Kawari multiply 300*200 after "VIC2"', after == 60000, '(%s before it, %s after)' % (before, after))

if fast and pair == 'kawari':
    m.type('\\x93sys61145,3:sys61148,0:sys61154,300,150,7:sys61157,300,150:a=peek(780)')
    m.type('b=peek(53303):sys61145,0:print"g=";a;b;peek(53303)')
    check('Kawari routines: mode, clear, plot, point, back', any(l.startswith('g= 7  80  0') for l in m.screen()))
if ext:
    m.type('\\x93graphic3,0:line0,0,319,199,5:circle160,100,40,2:a=point(160,100)')
    m.type('b=point(200,100):fill10,10,20,20,3:text30,30,"hi",1:c=point(15,15)')
    m.type('graphic0:print"k=";a;b;c')
    check('keywords: GRAPHIC LINE CIRCLE FILL TEXT POINT', any(l.startswith('k= 5  2  3') for l in m.screen()))
    m.type('\\x93graphic1:print"eighty":poke780,peek(53303):graphic0')
    check('GRAPHIC 1: the 80-column mode, and back', m.mem(780, 780)[0] == 0x11 and not any('error' in l for l in m.screen()))
    m.type('\\x93stash 1000,1024,0,5:print"{clr}":fetch 1000,1024,0,5'.replace('{clr}', '\\x93'))
    check('STASH and FETCH: the screen comes back', any('stash 1000' in l for l in m.screen()))
    m.type('\\x9310 rem on the ram disk')
    m.type('save"t",1:new')
    m.type('load"t",1')
    m.type('\\x93list')
    check('RAM disk: SAVE"T",1, NEW, LOAD"T",1', any(l == '10 rem on the ram disk' for l in m.screen()))
    m.type('scratch"t":new')
    m.type('\\x93load"menu",10')
    check('the demo menu loads from drive 10', not any('error' in l for l in m.screen()))
    m.type('new')

m.type('\\x93a$="":fori=1to9:a$=a$+"ab":next:print"s=";a$;sqr(144)')
check('strings and SQR', any(l.startswith('s=' + 'ab' * 9 + ' 12') for l in m.screen()))
m.s.sendall(b'quit\n')
print('%s: %s' % (NAME, 'ALL PASS' if ok else 'FAILED'))
sys.exit(0 if ok else 1)
