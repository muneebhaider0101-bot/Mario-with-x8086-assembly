[org 0x0100]
                jmp start

; ---------------------------------------------------------------- constants
LW              equ 64                  ; level width in tiles
LH              equ 12                  ; level height in tiles
NE              equ 6                   ; number of enemies
PW              equ 12                  ; mario hitbox width
TMDIV           equ 39772               ; 1193182 / 30 timer ticks a second

SC_ESC          equ 0x01
SC_ENTER        equ 0x1c
SC_P            equ 0x19
SC_Z            equ 0x2c
SC_LSHIFT       equ 0x2a
SC_SPACE        equ 0x39
SC_UP           equ 0x48
SC_LEFT         equ 0x4b
SC_RIGHT        equ 0x4d
SC_DOWN         equ 0x50

; ---------------------------------------------------------------- game data
oldkb:          dd     0                ; saved keyboard vector
oldtm:          dd     0                ; saved timer vector
acc:            dw     0                ; decides when the bios timer is called
bufseg:         dw     0                ; segment of the off-screen buffer
tick:           db     0                ; frames still waiting to be processed
subt:           db     0                ; counts frames up to 30
secflag:        db     0                ; set once per second
frame:          db     0                ; free running frame counter
quit:           db     0
state:          db     0                ; 0 title, 1 play, 2 pause, 3 dying
                                        ; 4 life lost, 5 complete, 6 game over
menusel:        db     0
tscale:         dw     1                ; text scale, 1 or 2
mirror:         db     0                ; 1 = draw shapes mirrored left-right
tx:             dw     0                ; work position for sprites
ty:             dw     0
c0:             dw     0
coff:           dw     0
rr:             dw     0
ii:             dw     0
nlo:            dw     0
nhi:            dw     0

lives:          dw     3
coins:          dw     0
score:          dw     0, 0             ; 32 bit score (low word first)
timeleft:       dw     300
hp:             db     1                ; 1 = small, 2 = super
ph:             dw     16               ; mario height 16 or 32
px:             dw     32               ; position: pixels ...
pxf:            dw     0                ; ... and 1/256 pixels (must follow px)
py:             dw     144
pyf:            dw     0                ; (must follow py)
ppy:            dw     144              ; y of the previous frame
vx:             dw     0                ; velocity 8.8
vy:             dw     0
camx:           dw     0
face:           db     1
ongr:           db     0
jhold:          db     0
pinv:           db     0
chain:          dw     0                ; stomps since mario last touched the ground
dtimer:         dw     0
stimer:         dw     0

mtype:          db     0                ; mushroom present
mx:             dw     0
my:             dw     0
mvx:            dw     0

etype:          times NE dw 0           ; 0 none,1 goomba,2 koopa,3 shell,
                                        ; 4 moving shell,5 flat goomba
ex:             times NE dw 0
exf:            times NE dw 0
ey:             times NE dw 0
evx:            times NE dw 0           ; 8.8
ecool:          times NE dw 0

etype0:         dw     1, 1, 2, 1, 2, 1
ex0:            dw     224, 400, 496, 608, 704, 928
evx0:           dw     -256, -256, -256, -256, -256, -256
cloudx:         dw     40, 200, 360, 520
chaintab:       dw     100, 200, 400, 500, 800, 1000, 2000, 4000, 5000, 8000

dummy:          db     0
numbuf:         times 8 db 0
keys:           times 128 db 0          ; 1 while a key is held
kpress:         times 128 db 0          ; 1 after a key goes down, until used
font:           times 1024 db 0         ; copy of the 8x8 rom font
level0:         times LW*LH db 0        ; original map, never changed
level:          times LW*LH db 0        ; working map, restored from level0

updtab:         dw upd_title, upd_play, upd_pause, upd_dying
                dw upd_lifelost, upd_complete, upd_gameover
rndtab:         dw draw_title, draw_game, draw_game, draw_game
                dw draw_lifelost, draw_game, draw_gameover
tiletab:        dw 0, t_ground, t_brick, t_quest, t_used, t_pipetop
                dw t_pipebody, t_stair, t_coin, t_pole, t_poletop, t_quest

; strings
msg_nomem:      db 'Not enough memory', 13, 10, '$'
s_title:        db 'SUPER MARIO', 0
s_engine:       db 'E N G I N E', 0
s_start:        db 'START GAME', 0
s_exit:         db 'EXIT', 0
s_arrow:        db '>', 0
s_group:        db 'Group | M.Muneeb Haider, Hamza Kaleem', 0
s_score:        db 'SCORE', 0
s_coins:        db 'COINS', 0
s_world:        db 'WORLD', 0
s_w11:          db '1-1', 0
s_time:         db 'TIME', 0
s_lives:        db 'LIVES', 0
s_health:       db 'HEALTH', 0
s_x:            db 'x', 0
s_paused:       db 'PAUSED', 0
s_clear:        db 'LEVEL COMPLETE', 0
s_enter:        db 'PRESS ENTER', 0
s_over:         db 'GAME OVER', 0
s_worldl:       db 'WORLD 1-1', 0
s_livesl:       db 'LIVES  x', 0

; text tables: x, y, string, color  (ends with 0xffff)
tx_hud:         dw 8, 0, s_score, 15
                dw 70, 0, s_coins, 15
                dw 70, 8, s_x, 14
                dw 122, 0, s_world, 15
                dw 122, 8, s_w11, 14
                dw 172, 0, s_time, 15
                dw 212, 0, s_lives, 15
                dw 212, 8, s_x, 14
                dw 262, 0, s_health, 15
                dw 0xffff
tx_shadow:      dw 74, 34, s_title, 16
                dw 0xffff
tx_big:         dw 72, 32, s_title, 4
                dw 0xffff
tx_title:       dw 116, 60, s_engine, 15
                dw 16, 172, s_group, 15
                dw 0xffff
tx_pause:       dw 136, 90, s_paused, 15
                dw 0xffff
tx_clear:       dw 104, 70, s_clear, 14
                dw 0xffff
tx_enter:       dw 112, 96, s_enter, 15
                dw 0xffff
tx_lifelost:    dw 120, 70, s_worldl, 15
                dw 120, 100, s_livesl, 14
                dw 0xffff
tx_over:        dw 124, 70, s_over, 4
                dw 104, 96, s_score, 15
                dw 112, 130, s_enter, 15
                dw 0xffff

; number tables: x, y, address of variable, digits, color
nm_hud:         dw 8, 8, score, 6, 14
                dw 78, 8, coins, 2, 14
                dw 172, 8, timeleft, 3, 14
                dw 220, 8, lives, 2, 14
                dw 0xffff
nm_lifelost:    dw 184, 100, lives, 2, 14
                dw 0xffff
nm_over:        dw 152, 96, score, 6, 14
                dw 0xffff

; rectangle tables: x, y, w, h, color
rc_sky:         dw 0, 16, 320, 184, 9
                dw 0xffff
rc_hud:         dw 0, 0, 320, 16, 0
                dw 264, 9, 8, 7, 4
                dw 0xffff
rc_title:       dw 0, 0, 320, 200, 9
                dw 0, 160, 320, 40, 6
                dw 0, 160, 320, 6, 2
                dw 100, 84, 120, 56, 15
                dw 102, 86, 116, 52, 0
                dw 0xffff
rc_black:       dw 0, 0, 320, 200, 0
                dw 0xffff
rc_pause:       dw 112, 82, 96, 24, 0
                dw 0xffff
rc_clear:       dw 92, 60, 136, 60, 0
                dw 0xffff

; shape tables: dx, dy, width, height, color  (ends with 0xff)
; colour 0 is TRANSPARENT in shapes (nothing is drawn); intentional black
; details use palette index 16, which is also black.
t_ground:       db 0,0,16,16,6, 0,0,16,4,2, 0,4,16,1,16, 5,10,6,1,16, 0xff
t_brick:        db 0,0,16,16,6, 0,0,16,1,16, 0,5,16,1,16, 0,10,16,1,16
                db 0,15,16,1,16, 7,1,1,4,16, 3,6,1,4,16, 11,6,1,4,16
                db 7,11,1,4,16, 0xff
t_quest:        db 0,0,16,16,6, 1,1,14,14,14, 5,3,6,2,6, 9,5,2,2,6
                db 7,7,3,2,6, 7,9,2,2,6, 7,12,2,2,6, 0xff
t_used:         db 0,0,16,16,16, 1,1,14,14,8, 0xff
t_pipetop:      db 0,0,16,16,16, 1,1,14,14,2, 3,1,4,14,10, 0xff
t_pipebody:     db 1,0,14,16,16, 2,0,12,16,2, 4,0,4,16,10, 0xff
t_stair:        db 0,0,16,16,16, 1,1,13,13,7, 14,1,1,14,8, 0xff
t_coin:         db 5,2,6,12,14, 4,4,8,8,14, 7,4,2,8,6, 0xff
t_pole:         db 7,0,2,16,15, 0xff
t_poletop:      db 7,0,2,16,15, 5,0,6,4,14, 1,4,6,5,4, 0xff
s_goomba:       db 3,0,10,4,6, 0,4,16,6,6, 3,10,10,3,12, 4,5,3,3,15
                db 9,5,3,3,15, 5,6,1,2,16, 10,6,1,2,16, 1,12,5,4,16
                db 10,12,5,4,16, 0xff
s_flat:         db 0,0,16,4,6, 2,4,12,2,12, 4,1,3,1,15, 9,1,3,1,15, 0xff
s_koopa:        db 5,0,6,5,14, 2,5,12,8,2, 4,6,8,5,10, 2,13,5,3,6
                db 9,13,5,3,6, 0xff
s_shell:        db 1,6,14,10,2, 4,8,8,6,10, 1,6,14,1,15, 0xff
s_mush:         db 1,0,14,8,4, 3,2,3,3,15, 10,2,3,3,15, 4,8,8,8,15
                db 5,10,1,3,16, 10,10,1,3,16, 0xff
s_cloud:        db 4,8,40,8,15, 12,2,24,8,15, 0xff

; mario is drawn in a 16 pixel wide box, facing right (mirrored for left)
m_top:          db 3,0,10,3,4, 11,2,3,2,4, 3,3,10,5,12, 13,5,2,2,12
                db 3,8,10,4,4, 9,4,2,2,16, 0xff
p_stand:        db 4,0,3,2,1, 9,0,3,2,1, 3,2,4,2,6, 9,2,4,2,6, 0xff
p_walk1:        db 3,0,4,2,1, 9,0,4,2,1, 2,2,5,2,6, 10,2,5,2,6, 0xff
p_walk2:        db 4,0,3,1,1, 9,0,3,2,1, 3,1,4,2,6, 9,2,4,2,6, 0xff
p_run1:         db 2,0,4,2,1, 10,0,4,2,1, 1,2,5,2,6, 11,2,5,2,6, 0xff
p_run2:         db 5,0,6,2,1, 3,2,5,2,6, 8,2,5,2,6, 0xff
p_jump:         db 3,0,4,1,1, 10,0,3,2,1, 2,1,5,2,6, 11,2,4,2,6, 0xff
j_arm:          db 13,4,2,4,12, 12,8,2,2,4, 0xff

; level builder table: kind, a, b, c, tile   (ends with 0xff)
; kind 0 = horizontal: row a, columns b..c     kind 1 = vertical: column a, rows b..c
; tiles: 0 air,1 ground,2 brick,3 ?coin,4 used,5 pipe top,6 pipe body,7 stair,
;        8 coin,9 pole,10 pole top,11 ?mushroom
; rows: 10 and 11 are ground, mario starts on row 9
lvdata:         db 0,10,0,63,1,  0,11,0,63,1                ; ground
                db 0,10,18,19,0, 0,11,18,19,0               ; pit 1 (2 wide)
                db 0,10,33,34,0, 0,11,33,34,0               ; pit 2 (2 wide)
                db 0,10,48,50,0, 0,11,48,50,0               ; pit 3 (3 wide)
                db 0,7,8,10,2                               ; three bricks
                db 0,7,11,11,3,  0,7,12,12,11               ; ?coin, ?mushroom
                db 0,7,13,15,2                              ; three bricks
                db 0,7,17,20,8                              ; 4 coins over pit 1
                db 1,24,8,8,5,   1,24,9,9,6                 ; pipe 1
                db 1,30,7,7,5,   1,30,8,9,6                 ; pipe 2
                db 1,43,8,8,5,   1,43,9,9,6                 ; pipe 3
                db 0,6,26,28,8                              ; 3 coins
                db 0,7,33,34,8                              ; 2 coins over pit 2
                db 0,6,35,35,2,  0,6,36,36,2,  0,6,37,37,2  ; three bricks
                db 0,6,38,38,3,  0,6,39,39,11, 0,6,40,40,2  ; ?coin, ?mushroom, brick
                db 0,7,48,50,8                              ; 3 coins over pit 3
                db 1,53,9,9,7,   1,54,8,9,7                 ; stairs
                db 1,55,7,9,7,   1,56,6,9,7
                db 1,60,3,9,9,   1,60,2,2,10                ; flag pole
                db 0xff

; ------------------------------------------------------------------ keyboard isr
kbisr:          push ax
                push bx

                in     al, 0x60         ; read scan code from keyboard port
                cmp    al, 0xe0         ; extended prefix, ignore
                je     kbexit
                cmp    al, 0xe1
                je     kbexit
                mov    bl, al
                and    bl, 0x7f         ; strip the release bit
                xor    bh, bh
                test   al, 0x80         ; is it a key release
                jnz    kbrelease
                cmp    byte [cs:keys+bx], 0
                jne    kbexit           ; auto repeat, nothing new
                mov    byte [cs:keys+bx], 1
                mov    byte [cs:kpress+bx], 1
                jmp    kbexit
kbrelease:      mov    byte [cs:keys+bx], 0

kbexit:         mov    al, 0x20
                out    0x20, al         ; end of interrupt

                pop    bx
                pop    ax
                iret

; ------------------------------------------------------------------ timer isr
; runs 30 times a second.  every frame is counted in tick (none is lost).
; the original bios handler is chained 18.2 times a second so that the dos
; clock keeps correct time.
timerisr:       push ax

                inc    byte [cs:tick]   ; one more frame is due
                inc    byte [cs:subt]
                cmp    byte [cs:subt], 30
                jb     tmchain
                mov    byte [cs:subt], 0
                mov    byte [cs:secflag], 1 ; one second has passed
tmchain:        add    word [cs:acc], TMDIV
                jnc    tmeoi            ; not yet time for a bios tick
                pop    ax
                jmp    far [cs:oldtm]   ; bios handler sends the eoi and irets
tmeoi:          mov    al, 0x20
                out    0x20, al         ; end of interrupt

                pop    ax
                iret

; ------------------------------------------------------------------ frame helpers
vsync:          push ax
                push dx
                mov    dx, 0x3da
vswait1:        in     al, dx
                test   al, 8
                jnz    vswait1          ; wait until retrace is over
vswait2:        in     al, dx
                test   al, 8
                jz     vswait2          ; wait for the next retrace
                pop    dx
                pop    ax
                ret

blit:           push ds
                push es
                push ax
                push cx
                push si
                push di
                mov    ax, [bufseg]
                mov    ds, ax           ; source = off-screen buffer
                xor    si, si
                mov    ax, 0xa000
                mov    es, ax           ; destination = video memory
                xor    di, di
                mov    cx, 32000        ; 64000 bytes as words
                cld
                rep    movsw
                pop    di
                pop    si
                pop    cx
                pop    ax
                pop    es
                pop    ds
                ret

clearpress:     push es
                push ax
                push cx
                push di
                push ds
                pop    es
                mov    di, kpress
                mov    cx, 64
                xor    ax, ax
                cld
                rep    stosw
                pop    di
                pop    cx
                pop    ax
                pop    es
                ret

; ------------------------------------------------------------------ drawing
; subroutine to fill a rectangle in the off-screen buffer (clipped)
; takes x, y, width, height, color as parameters
fillrect:       push bp
                mov bp, sp
                push ax
                push bx
                push cx
                push dx
                push si
                push di

                mov    ax, [bp+12]      ; x
                mov    bx, [bp+10]      ; y
                mov    cx, [bp+8]       ; width
                mov    dx, [bp+6]       ; height
                cmp    ax, 0
                jge    frleft
                add    cx, ax           ; clip on the left
                xor    ax, ax
frleft:         mov    si, ax
                add    si, cx
                cmp    si, 320
                jle    frright
                mov    cx, 320          ; clip on the right
                sub    cx, ax
frright:        cmp    cx, 0
                jg     lj1
                jmp    frdone
lj1:
                cmp    bx, 0
                jge    frtop
                add    dx, bx           ; clip on the top
                xor    bx, bx
frtop:          mov    si, bx
                add    si, dx
                cmp    si, 200
                jle    frbottom
                mov    dx, 200          ; clip on the bottom
                sub    dx, bx
frbottom:       cmp    dx, 0
                jg     lj2
                jmp    frdone
lj2:
                mov    di, bx           ; di = y*320 + x
                push cx
                mov    cl, 6
                shl    di, cl
                mov    cl, 8
                shl    bx, cl
                pop    cx
                add    di, bx
                add    di, ax
                mov    al, [bp+4]       ; color
                cld
frrow:          push di
                push cx
                rep    stosb            ; one row of the rectangle
                pop    cx
                pop    di
                add    di, 320
                dec    dx
                jnz    frrow

frdone:         pop    di
                pop    si
                pop    dx
                pop    cx
                pop    bx
                pop    ax
                pop    bp
                ret    10

; subroutine to draw one character with the rom font (scale in tscale)
; takes x, y, character, color as parameters
drawchar:       push bp
                mov bp, sp
                push ax
                push bx
                push cx
                push dx
                push si
                push di

                mov    al, [bp+6]       ; character
                xor    ah, ah
                mov    cl, 3
                shl    ax, cl           ; 8 bytes per character
                add    ax, font
                mov    si, ax
                mov    ax, [bp+8]       ; y
                mov    bx, ax
                mov    cl, 6
                shl    ax, cl
                mov    cl, 8
                shl    bx, cl
                add    ax, bx           ; y*320
                add    ax, [bp+10]      ; plus x
                mov    di, ax
                mov    dl, [bp+4]       ; color
                mov    dh, 8            ; eight rows

dcrow:          mov    al, [si]
                inc    si
                mov    bl, 0x80
                push di
dcbit:          test   al, bl
                jz     dcskip
                mov    [es:di], dl
                cmp    word [tscale], 2
                jne    dcskip
                mov    [es:di+1], dl    ; double size: four pixels
                mov    [es:di+320], dl
                mov    [es:di+321], dl
dcskip:         add    di, [tscale]
                shr    bl, 1
                jnz    dcbit
                pop    di
                add    di, 320
                cmp    word [tscale], 2
                jne    dcnext
                add    di, 320
dcnext:         dec    dh
                jz     lj3
                jmp    dcrow
lj3:

                pop    di
                pop    si
                pop    dx
                pop    cx
                pop    bx
                pop    ax
                pop    bp
                ret    8

; subroutine to print a zero terminated string
; takes x, y, address of string, color as parameters
drawtext:       push bp
                mov bp, sp
                push ax
                push bx
                push si

                mov    si, [bp+6]       ; string
                mov    bx, [bp+10]      ; x
                cld
dtloop:         lodsb                   ; next character
                or     al, al
                jz     dtdone
                push bx                 ; x
                push word [bp+8]        ; y
                xor    ah, ah
                push ax                 ; character
                push word [bp+4]        ; color
                call drawchar
                mov    ax, [tscale]
                shl    ax, 1
                shl    ax, 1
                shl    ax, 1            ; 8 * scale
                add    bx, ax
                jmp    dtloop

dtdone:         pop    si
                pop    bx
                pop    ax
                pop    bp
                ret    8

; subroutine to print a number with leading zeros (32 bit value)
; takes x, y, low word, high word, digit count, color as parameters
drawnum:        push bp
                mov bp, sp
                push ax
                push bx
                push cx
                push dx
                push di

                mov    ax, [bp+10]
                mov    [nlo], ax
                mov    ax, [bp+8]
                mov    [nhi], ax
                mov    cx, [bp+6]       ; number of digits
                mov    di, numbuf
                add    di, cx
                mov    byte [di], 0     ; terminator
                mov    bx, 10
dnnext:         dec    di
                mov    ax, [nhi]
                xor    dx, dx
                div    bx               ; divide the 32 bit value by 10
                mov    [nhi], ax
                mov    ax, [nlo]
                div    bx
                mov    [nlo], ax
                add    dl, 0x30         ; remainder to ascii
                mov    [di], dl
                loop   dnnext

                push word [bp+14]       ; x
                push word [bp+12]       ; y
                mov    ax, numbuf
                push ax
                push word [bp+4]        ; color
                call drawtext

                pop    di
                pop    dx
                pop    cx
                pop    bx
                pop    ax
                pop    bp
                ret    12

; subroutine to draw a shape table at a position.  colour 0 is transparent
; and is skipped.  if [mirror] is 1 the shape is flipped in a 16 pixel box.
; takes x, y, address of shape table as parameters
drawshape:      push bp
                mov bp, sp
                push ax
                push bx
                push cx

                mov    bx, [bp+4]       ; table
dsloop:         mov    al, [bx]         ; dx of this rectangle
                cmp    al, 0xff         ; end of table
                jne    lj4
                jmp    dsdone
lj4:
                cmp    byte [bx+4], 0   ; transparent colour: draw nothing
                jne    lj5
                jmp    dsskip
lj5:
                xor    ah, ah
                cmp    byte [mirror], 0
                je     dsnomir
                mov    cl, [bx+2]       ; mirrored dx = 16 - (dx + width)
                xor    ch, ch
                add    ax, cx
                neg    ax
                add    ax, 16
dsnomir:        add    ax, [bp+8]
                push ax                 ; x
                mov    al, [bx+1]
                xor    ah, ah
                add    ax, [bp+6]
                push ax                 ; y
                mov    al, [bx+2]
                xor    ah, ah
                push ax                 ; width
                mov    al, [bx+3]
                xor    ah, ah
                push ax                 ; height
                mov    al, [bx+4]
                xor    ah, ah
                push ax                 ; color
                call fillrect
dsskip:         add    bx, 5
                jmp    dsloop

dsdone:         pop    cx
                pop    bx
                pop    ax
                pop    bp
                ret    6

; subroutine to draw the shape whose address is in ax at [tx],[ty]
spriteat:       push word [tx]
                push word [ty]
                push ax
                call drawshape
                ret

; subroutines to draw a table of rectangles / texts / numbers
; each takes the address of its table as the only parameter
drawrects:      push bp
                mov bp, sp
                push si
                mov    si, [bp+4]
drloop:         cmp    word [si], 0xffff
                je     drdone
                push word [si]
                push word [si+2]
                push word [si+4]
                push word [si+6]
                push word [si+8]
                call fillrect
                add    si, 10
                jmp    drloop
drdone:         pop    si
                pop    bp
                ret    2

drawtexts:      push bp
                mov bp, sp
                push si
                mov    si, [bp+4]
dxloop:         cmp    word [si], 0xffff
                je     dxdone
                push word [si]
                push word [si+2]
                push word [si+4]
                push word [si+6]
                call drawtext
                add    si, 8
                jmp    dxloop
dxdone:         pop    si
                pop    bp
                ret    2

drawnums:       push bp
                mov bp, sp
                push ax
                push bx
                push si
                mov    si, [bp+4]
dnloop:         cmp    word [si], 0xffff
                jne    lj6
                jmp    dndone
lj6:
                push word [si]          ; x
                push word [si+2]        ; y
                mov    bx, [si+4]       ; address of the variable
                push word [bx]          ; low word
                xor    ax, ax
                cmp    bx, score
                jne    dnnohi
                mov    ax, [bx+2]       ; only the score has a high word
dnnohi:         push ax                 ; high word
                push word [si+6]        ; digits
                push word [si+8]        ; color
                call drawnum
                add    si, 10
                jmp    dnloop
dndone:         pop    si
                pop    bx
                pop    ax
                pop    bp
                ret    2

; ------------------------------------------------------------------ tiles
; subroutine to draw one level tile
; takes tile code, screen x, screen y as parameters
drawtile:       push bp
                mov bp, sp
                push ax
                push bx

                mov    bx, [bp+8]       ; tile code
                shl    bx, 1
                mov    ax, [tiletab+bx] ; shape table of that tile
                or     ax, ax
                jz     dtnone
                push word [bp+6]        ; x
                push word [bp+4]        ; y
                push ax
                call drawshape
dtnone:         pop    bx
                pop    ax
                pop    bp
                ret    6

; subroutine to read a tile.  takes ax = x pixel, dx = y pixel
; returns al = tile code, si = address of the tile.  destroys ax
gettile:        push cx
                cmp    ax, 0
                jge    lj7
                jmp    gtsolid   ; left of the level counts as solid
lj7:
                cmp    ax, LW*16
                jl     lj8
                jmp    gtsolid   ; so does the right side
lj8:
                cmp    dx, 0
                jge    lj9
                jmp    gtair   ; above the level is empty
lj9:
                cmp    dx, LH*16
                jl     lj10
                jmp    gtair   ; below the level (pit) is empty
lj10:
                mov    si, dx
                and    si, 0xfff0       ; row * 16
                shl    si, 1
                shl    si, 1            ; row * 64
                mov    cl, 4
                shr    ax, cl           ; column
                add    si, ax
                add    si, level
                mov    al, [si]
                pop    cx
                ret
gtsolid:        mov    si, dummy
                mov    al, 1
                pop    cx
                ret
gtair:          mov    si, dummy
                xor    al, al
                pop    cx
                ret

; subroutine: ax = x, dx = y.  carry set if the tile is solid
solidat:        push ax
                push cx
                push si
                call gettile
                cmp    al, 1
                jb     sano             ; air
                cmp    al, 8
                jb     sayes            ; 1 to 7 are solid
                cmp    al, 11
                je     sayes            ; ?-block with mushroom
sano:           clc
                jmp    saout
sayes:          stc
saout:          pop    si
                pop    cx
                pop    ax
                ret

; subroutine: ax = x.  tests three heights of mario.  carry set if blocked
solid3:         push dx
                mov    dx, [py]
                add    dx, 2
                call solidat
                jc     s3yes
                mov    dx, [ph]
                shr    dx, 1
                add    dx, [py]
                call solidat
                jc     s3yes
                mov    dx, [py]
                add    dx, [ph]
                dec    dx
                call solidat
                jc     s3yes
                clc
s3yes:          pop    dx
                ret

; subroutine to add an 8.8 velocity to a 16.8 position
; takes ax = velocity, si = address of the pixel word, di = address of the
; fraction word (1/256 pixel)
movepos:        push ax
                push cx
                push dx
                mov    dx, ax
                mov    cl, 8
                sar    ax, cl           ; whole pixels (rounded down)
                and    dx, 0x00ff       ; fraction part
                add    dx, [di]
                cmp    dx, 256
                jb     mpkeep
                sub    dx, 256
                inc    ax               ; carry into the pixel word
mpkeep:         mov    [di], dx
                add    [si], ax
                pop    dx
                pop    cx
                pop    ax
                ret

; ------------------------------------------------------------------ rules
addscore:       add    [score], ax      ; ax = points
                adc    word [score+2], 0
                cmp    word [score+2], 0x0f
                jb     asdone
                ja     ascap
                cmp    word [score], 0x423f
                jbe    asdone
ascap:          mov    word [score+2], 0x0f ; limit is 999999
                mov    word [score], 0x423f
asdone:         ret

addlife:        cmp    word [lives], 99 ; at most 99 lives
                jae    aldone
                inc    word [lives]
aldone:         ret

addcoin:        push ax
                inc    word [coins]
                cmp    word [coins], 100
                jb     acscore
                mov    word [coins], 0  ; 100 coins give an extra life
                call addlife
acscore:        mov    ax, 200
                call addscore
                pop    ax
                ret

; subroutine for one stomp: points grow with every stomp in a row
stompscore:     push ax
                push bx
                mov    bx, [chain]
                cmp    bx, 10
                jae    ssextra
                shl    bx, 1
                mov    ax, [chaintab+bx]
                call addscore
                jmp    ssnext
ssextra:        call addlife            ; 11th stomp and later: extra life
ssnext:         inc    word [chain]
                pop    bx
                pop    ax
                ret

killplayer:     cmp    byte [state], 1
                jne    kpdone
                mov    byte [state], 3  ; start the dying screen
                mov    word [dtimer], 60
                mov    word [vy], -1920 ; little hop
                cmp    word [py], LH*16
                jl     kpdone
                mov    word [vy], 0     ; fell in a pit, no hop
kpdone:         ret

; subroutine: ax = x, dx = y of a tile touched for coins or the flag
touch:          call gettile
                cmp    al, 8
                jne    tcflag
                mov    byte [si], 0     ; take the coin
                call addcoin
                ret
tcflag:         cmp    al, 9
                je     tcwin
                cmp    al, 10
                je     lj11
                jmp    tcdone
lj11:
tcwin:          cmp    byte [state], 1
                je     lj12
                jmp    tcdone
lj12:
                mov    byte [state], 5  ; flag touched, level complete
                mov    cl, 4
                shr    dx, cl           ; row where mario grabbed the pole
                mov    ax, 5000         ; rows 2-3
                cmp    dx, 3
                jbe    tcpts
                mov    ax, 2000         ; row 4
                cmp    dx, 4
                je     tcpts
                mov    ax, 800          ; row 5
                cmp    dx, 5
                je     tcpts
                mov    ax, 400          ; rows 6-7
                cmp    dx, 7
                jbe    tcpts
                mov    ax, 100          ; row 8 and below
tcpts:          call addscore
                mov    ax, [timeleft]   ; 50 points for every second left
                mov    cx, 50
                mul    cx
                call addscore
                mov    word [timeleft], 0
tcdone:         ret

; subroutine: ax = x, dx = y of a tile hit from below
bumpblock:      call gettile
                cmp    al, 3
                je     bbcoin
                cmp    al, 11
                je     bbmush
                cmp    al, 2
                jne    lj13
                jmp    bbbrick
lj13:
                ret
bbcoin:         mov    byte [si], 4
                call addcoin
                ret
bbmush:         mov    byte [si], 4     ; block becomes used
                mov    ax, si
                sub    ax, level        ; offset inside the level
                mov    dx, ax
                and    ax, 63           ; column
                mov    cl, 4
                shl    ax, cl
                mov    [mx], ax
                mov    cl, 6
                shr    dx, cl           ; row
                dec    dx               ; one row above the block
                mov    cl, 4
                shl    dx, cl
                mov    [my], dx
                mov    word [mvx], 1
                mov    byte [mtype], 1
                ret
bbbrick:        cmp    byte [hp], 2
                jne    bbdone           ; only super mario breaks bricks
                mov    byte [si], 0
                mov    ax, 50
                call addscore
bbdone:         ret

; ------------------------------------------------------------------ update
update:         mov    bl, [state]
                xor    bh, bh
                shl    bx, 1
                jmp    word [updtab+bx]

upd_title:      cmp    byte [kpress+SC_UP], 0
                je     ut1
                mov    byte [menusel], 0
ut1:            cmp    byte [kpress+SC_DOWN], 0
                je     ut2
                mov    byte [menusel], 1
ut2:            cmp    byte [kpress+SC_ESC], 0
                je     ut3
                mov    byte [quit], 1
                ret
ut3:            cmp    byte [kpress+SC_ENTER], 0
                je     utdone
                cmp    byte [menusel], 0
                jne    utexit
                call newgame
                ret
utexit:         mov    byte [quit], 1
utdone:         ret

newgame:        mov    word [lives], 3
                mov    word [score], 0
                mov    word [score+2], 0
                mov    word [coins], 0
                call resetlevel
                mov    byte [state], 1
                ret

; restores the working map from the original map and puts mario at the start
resetlevel:     call initlevel
                mov    word [timeleft], 300
                mov    byte [hp], 1
                mov    word [ph], 16
                mov    word [px], 32
                mov    word [pxf], 0
                mov    word [py], 144   ; standing on row 9
                mov    word [pyf], 0
                mov    word [ppy], 144
                mov    word [vx], 0
                mov    word [vy], 0
                mov    word [camx], 0
                mov    word [chain], 0
                mov    byte [pinv], 0
                mov    byte [mtype], 0
                mov    byte [secflag], 0
                mov    byte [subt], 0
                mov    byte [jhold], 1
                mov    byte [face], 1
                ret

upd_play:       cmp    byte [kpress+SC_P], 0
                je     up1
                mov    byte [state], 2  ; pause
                ret
up1:            cmp    byte [kpress+SC_ESC], 0
                je     up2
                mov    byte [state], 0  ; back to the title
                ret
up2:            cmp    byte [secflag], 0
                je     up3
                mov    byte [secflag], 0
                dec    word [timeleft]  ; one second less
                jnz    up3
                call killplayer          ; clock reached zero
                ret
up3:            call upd_player
                cmp    byte [state], 1
                jne    updone
                call upd_enemies
                call upd_mush
                call player_vs_enemies
                cmp    byte [state], 1
                jne    updone
                cmp    byte [pinv], 0   ; protection counts down only after
                je     up4              ; this frame's enemy checks, so the
                dec    byte [pinv]      ; last protected frame is a full one
up4:            call upd_camera
updone:         ret

upd_pause:      mov    byte [secflag], 0
                cmp    byte [kpress+SC_P], 0
                je     upsdone
                mov    byte [state], 1
upsdone:        ret

upd_dying:      add    word [vy], 128
                mov    ax, [vy]
                mov    si, py
                mov    di, pyf
                call movepos
                dec    word [dtimer]
                jnz    uddone
                dec    word [lives]
                jz     udover
                mov    byte [state], 4
                mov    word [stimer], 60
                ret
udover:         mov    byte [state], 6
uddone:         ret

upd_lifelost:   dec    word [stimer]
                jnz    ullost
                call resetlevel
                mov    byte [state], 1
ullost:         ret

upd_complete:   mov    byte [secflag], 0
                cmp    byte [kpress+SC_ENTER], 0
                je     ucdone
                mov    byte [state], 0
ucdone:         ret

upd_gameover:   cmp    byte [kpress+SC_ENTER], 0
                je     ugdone
                mov    byte [state], 0
ugdone:         ret

upd_camera:     mov    ax, [px]
                sub    ax, 160          ; keep mario about 160 pixels in
                cmp    ax, [camx]
                jle    ucam1
                mov    [camx], ax       ; scroll right only, never back
ucam1:          cmp    word [camx], LW*16-320
                jle    ucam2
                mov    word [camx], LW*16-320 ; stop at the end of the level
ucam2:          ret

; ------------------------------------------------------------------ player
upd_player:     mov    ax, [py]
                mov    [ppy], ax        ; remember y of the previous frame
                mov    byte [ongr], 0
                mov    dx, [py]
                add    dx, [ph]         ; just below the feet
                mov    ax, [px]
                inc    ax
                call solidat
                jc     pl_og
                mov    ax, [px]
                add    ax, PW-2
                call solidat
                jnc    pl_noog
pl_og:          mov    byte [ongr], 1
                mov    word [chain], 0  ; landing ends the stomp chain
pl_noog:        mov    al, [keys+SC_SPACE]
                or     al, [keys+SC_UP]
                or     al, [keys+SC_Z]
                jz     pl_jrel          ; no jump key held
                cmp    byte [jhold], 0
                jne    pl_jdone
                cmp    byte [ongr], 0
                je     pl_jdone
                mov    word [vy], -2176 ; jump (8.5 pixels a frame)
                mov    byte [jhold], 1
                jmp    pl_jdone
pl_jrel:        mov    byte [jhold], 0
                cmp    word [vy], -768
                jge    pl_jdone
                mov    word [vy], -768  ; key released, cut the jump short
pl_jdone:       mov    bx, 768          ; walking limit: 3 pixels a frame
                cmp    byte [keys+SC_LSHIFT], 0
                je     pl_walk
                mov    bx, 1280         ; running limit: 5 pixels a frame
pl_walk:        mov    ax, [vx]
                cmp    byte [keys+SC_LEFT], 0
                je     pl_noleft
                mov    byte [face], 0
                sub    ax, 128          ; acceleration
                mov    cx, bx
                neg    cx
                cmp    ax, cx
                jl     lj14
                jmp    pl_svx
lj14:
                mov    ax, cx
                jmp    pl_svx
pl_noleft:      cmp    byte [keys+SC_RIGHT], 0
                je     pl_fric
                mov    byte [face], 1
                add    ax, 128
                cmp    ax, bx
                jg     lj15
                jmp    pl_svx
lj15:
                mov    ax, bx
                jmp    pl_svx
pl_fric:        cmp    ax, 0            ; no key: friction slows mario down
                je     pl_svx
                jg     pl_fricp
                add    ax, 64
                cmp    ax, 0
                jle    pl_svx
                xor    ax, ax
                jmp    pl_svx
pl_fricp:       sub    ax, 64
                cmp    ax, 0
                jge    pl_svx
                xor    ax, ax
pl_svx:         mov    [vx], ax

                mov    ax, [vx]         ; horizontal move
                mov    si, px
                mov    di, pxf
                call movepos
                mov    ax, [camx]       ; cannot leave the left of the screen
                cmp    [px], ax
                jge    pl_lok
                mov    [px], ax
                mov    word [pxf], 0
                mov    word [vx], 0
pl_lok:         mov    ax, [vx]
                or     ax, ax
                jnz    lj16
                jmp    pl_vert
lj16:
                jl     pl_goleft
                mov    ax, [px]         ; moving right: test the right edge
                add    ax, PW-1
                call solid3
                jc     lj17
                jmp    pl_vert
lj17:
                and    ax, 0xfff0       ; start of that tile
                sub    ax, PW
                mov    [px], ax
                mov    word [pxf], 0
                mov    word [vx], 0
                jmp    pl_vert
pl_goleft:      mov    ax, [px]         ; moving left: test the left edge
                call solid3
                jnc    pl_vert
                and    ax, 0xfff0
                add    ax, 16
                mov    [px], ax
                mov    word [pxf], 0
                mov    word [vx], 0

pl_vert:        mov    ax, [vy]         ; gravity: half a pixel per frame squared
                add    ax, 128
                cmp    ax, 3072         ; fastest fall: 12 pixels a frame
                jle    pl_g1
                mov    ax, 3072
pl_g1:          mov    [vy], ax
                mov    si, py
                mov    di, pyf
                call movepos
                cmp    word [vy], 0
                jge    lj18
                jmp    pl_up
lj18:
                mov    dx, [py]         ; falling: test the feet
                add    dx, [ph]
                dec    dx
                mov    ax, [px]
                inc    ax
                call solidat
                jc     pl_land
                mov    ax, [px]
                add    ax, PW-2
                call solidat
                jc     lj19
                jmp    pl_vdone
lj19:
pl_land:        mov    ax, dx
                and    ax, 0xfff0       ; top of the tile we landed on
                sub    ax, [ph]
                mov    [py], ax
                mov    word [pyf], 0
                mov    word [vy], 0
                jmp    pl_vdone
pl_up:          mov    dx, [py]         ; rising: test the head
                mov    ax, [px]
                add    ax, 6
                call solidat
                jc     pl_bump
                mov    ax, [px]
                inc    ax
                call solidat
                jc     pl_bump
                mov    ax, [px]
                add    ax, PW-2
                call solidat
                jnc    pl_vdone
pl_bump:        call bumpblock
                mov    ax, [py]
                and    ax, 0xfff0
                add    ax, 16           ; just below the block
                mov    [py], ax
                mov    word [pyf], 0
                mov    word [vy], 0
pl_vdone:       cmp    word [py], LH*16 ; below the map: fell into a pit
                jl     pl_nopit
                call killplayer
                ret
pl_nopit:       mov    ax, [px]         ; coins and flag at three heights
                add    ax, 6
                mov    dx, [py]
                add    dx, 3
                call touch
                mov    ax, [px]
                add    ax, 6
                mov    dx, [ph]
                shr    dx, 1
                add    dx, [py]
                call touch
                mov    ax, [px]
                add    ax, 6
                mov    dx, [py]
                add    dx, [ph]
                sub    dx, 2
                call touch
                ret

; ------------------------------------------------------------------ enemies
upd_enemies:    xor    bx, bx
ue_loop:        cmp    bx, NE*2
                jb     ue_go
                call enemy_bump
                ret
ue_go:          cmp    word [etype+bx], 0
                jne    lj20
                jmp    ue_next
lj20:
                mov    ax, [ex+bx]
                sub    ax, [camx]
                cmp    ax, -48          ; only enemies near the screen move
                jge    lj21
                jmp    ue_next
lj21:
                cmp    ax, 360
                jle    lj22
                jmp    ue_next
lj22:
                cmp    word [ecool+bx], 0
                je     ue_nc
                dec    word [ecool+bx]
ue_nc:          cmp    word [etype+bx], 5
                jne    ue_grav
                cmp    word [ecool+bx], 0 ; flat goomba: wait, then vanish
                je     lj23
                jmp    ue_next
lj23:
                mov    word [etype+bx], 0
                jmp    ue_next
ue_grav:        mov    ax, [ex+bx]      ; gravity: anything under the feet
                add    ax, 8
                mov    dx, [ey+bx]
                add    dx, 16
                call solidat
                jc     ue_walk
                add    word [ey+bx], 4
                cmp    word [ey+bx], LH*16
                jge    lj24
                jmp    ue_next
lj24:
                mov    word [etype+bx], 0 ; fell below the map
                jmp    ue_next
ue_walk:        cmp    word [etype+bx], 3 ; idle shell does not move
                jne    lj25
                jmp    ue_next
lj25:
                mov    ax, [evx+bx]
                mov    cl, 8
                sar    ax, cl
                mov    cx, ax           ; whole pixels per frame, with sign
                mov    ax, [ex+bx]
                or     cx, cx
                jl     ue_lft
                add    ax, 15           ; looking right: right edge
ue_lft:         add    ax, cx
                mov    dx, [ey+bx]
                add    dx, 8
                call solidat
                jnc    lj26
                jmp    ue_turn   ; wall ahead, turn around
lj26:
                cmp    word [etype+bx], 1
                je     ue_go2           ; goombas walk off edges
                mov    dx, [ey+bx]
                add    dx, 16           ; koopas and shells check the ground
                call solidat             ; under the front edge
                jnc    ue_turn          ; ledge: turn around
ue_go2:         mov    ax, [evx+bx]
                mov    si, ex
                add    si, bx
                mov    di, exf
                add    di, bx
                call movepos
                cmp    word [etype+bx], 4
                jne    ue_next
                call shellhit            ; a moving shell kills what it touches
                jmp    ue_next
ue_turn:        neg    word [evx+bx]
ue_next:        add    bx, 2
                jmp    ue_loop

; subroutine: walking enemies (and idle shells) that touch each other change
; direction: the one on the left goes left, the one on the right goes right
enemy_bump:     push ax
                push bx
                push cx
                push dx
                push di
                xor    bx, bx
eb_i:           cmp    bx, NE*2-2
                jb     lj27
                jmp    eb_done
lj27:
                mov    ax, [etype+bx]
                cmp    ax, 1
                jae    lj28
                jmp    eb_inext
lj28:
                cmp    ax, 3
                jbe    lj29
                jmp    eb_inext
lj29:
                mov    di, bx
                add    di, 2
eb_j:           cmp    di, NE*2
                jb     lj30
                jmp    eb_inext
lj30:
                mov    ax, [etype+di]
                cmp    ax, 1
                jae    lj31
                jmp    eb_jnext
lj31:
                cmp    ax, 3
                jbe    lj32
                jmp    eb_jnext
lj32:
                mov    ax, [ex+bx]
                sub    ax, [ex+di]
                cmp    ax, -14
                jg     lj33
                jmp    eb_jnext
lj33:
                cmp    ax, 14
                jl     lj34
                jmp    eb_jnext
lj34:
                mov    cx, ax           ; sign tells who is on the left
                mov    ax, [ey+bx]
                sub    ax, [ey+di]
                cmp    ax, -12
                jg     lj35
                jmp    eb_jnext
lj35:
                cmp    ax, 12
                jge    eb_jnext
                mov    ax, -256         ; first one goes left ...
                mov    dx, 256          ; ... second one goes right
                cmp    cx, 0
                jle    eb_set
                mov    ax, 256          ; first one is on the right
                mov    dx, -256
eb_set:         cmp    word [etype+bx], 3
                je     eb_skip1         ; idle shells stay where they are
                mov    [evx+bx], ax
eb_skip1:       cmp    word [etype+di], 3
                je     eb_jnext
                mov    [evx+di], dx
eb_jnext:       add    di, 2
                jmp    eb_j
eb_inext:       add    bx, 2
                jmp    eb_i
eb_done:        pop    di
                pop    dx
                pop    cx
                pop    bx
                pop    ax
                ret

; subroutine: bx = index of a moving shell.  kills walkers it overlaps
shellhit:       push ax
                push di
                xor    di, di
sh_loop:        cmp    di, NE*2
                jb     lj36
                jmp    sh_done
lj36:
                cmp    di, bx
                jne    lj37
                jmp    sh_next
lj37:
                cmp    word [etype+di], 1
                je     sh_chk
                cmp    word [etype+di], 2
                je     lj38
                jmp    sh_next
lj38:
sh_chk:         mov    ax, [ex+bx]
                sub    ax, [ex+di]
                cmp    ax, -14
                jle    sh_next
                cmp    ax, 14
                jge    sh_next
                mov    ax, [ey+bx]
                sub    ax, [ey+di]
                cmp    ax, -10
                jle    sh_next
                cmp    ax, 10
                jge    sh_next
                mov    word [etype+di], 0
                mov    ax, 500          ; a shell kill is worth 500
                call addscore
sh_next:        add    di, 2
                jmp    sh_loop
sh_done:        pop    di
                pop    ax
                ret

upd_mush:       cmp    byte [mtype], 0
                jne    lj39
                jmp    um_done
lj39:
                mov    ax, [mx]
                add    ax, 8
                mov    dx, [my]
                add    dx, 16
                call solidat
                jc     um_walk
                add    word [my], 4     ; falling
                cmp    word [my], LH*16
                jge    lj40
                jmp    um_done
lj40:
                mov    byte [mtype], 0
                ret
um_walk:        mov    cx, [mvx]
                mov    ax, [mx]
                or     cx, cx
                jl     um_l
                add    ax, 15
um_l:           add    ax, cx
                mov    dx, [my]
                add    dx, 8
                call solidat
                jc     um_turn
                add    [mx], cx
                jmp    um_ov
um_turn:        neg    word [mvx]
um_ov:          mov    ax, [px]         ; does mario touch it
                mov    cx, [mx]
                add    cx, 16
                cmp    ax, cx
                jl     lj41
                jmp    um_done
lj41:
                add    ax, PW
                cmp    ax, [mx]
                jg     lj42
                jmp    um_done
lj42:
                mov    ax, [py]
                mov    cx, [my]
                add    cx, 16
                cmp    ax, cx
                jge    um_done
                add    ax, [ph]
                cmp    ax, [my]
                jle    um_done
                mov    byte [mtype], 0  ; collected
                mov    ax, 1000
                call addscore
                cmp    byte [hp], 2
                je     um_done
                mov    byte [hp], 2     ; small mario becomes super mario
                mov    word [ph], 32
                sub    word [py], 16
                mov    word [pyf], 0
um_done:        ret

player_vs_enemies:
                xor    bx, bx
pe_loop:        cmp    bx, NE*2
                jb     pe_go
                ret
pe_go:          cmp    word [etype+bx], 0
                jne    lj43
                jmp    pe_next
lj43:
                cmp    word [etype+bx], 5 ; flat goombas are harmless
                jne    lj44
                jmp    pe_next
lj44:
                cmp    word [ecool+bx], 0
                je     lj45
                jmp    pe_next
lj45:
                mov    ax, [px]         ; rectangle overlap test
                mov    cx, [ex+bx]
                add    cx, 16
                cmp    ax, cx
                jl     lj46
                jmp    pe_next
lj46:
                add    ax, PW
                cmp    ax, [ex+bx]
                jg     lj47
                jmp    pe_next
lj47:
                mov    ax, [py]
                mov    cx, [ey+bx]
                add    cx, 16
                cmp    ax, cx
                jl     lj48
                jmp    pe_next
lj48:
                add    ax, [ph]
                cmp    ax, [ey+bx]
                jg     lj49
                jmp    pe_next
lj49:
                cmp    word [etype+bx], 3 ; touching an idle shell kicks it
                jne    lj50
                jmp    pe_kick
lj50:
                cmp    word [vy], 0
                jg     lj51
                jmp    pe_hurt   ; not falling, cannot stomp
lj51:
                mov    ax, [ppy]        ; were the feet above its head
                add    ax, [ph]         ; in the previous frame?
                sub    ax, [ey+bx]
                cmp    ax, 8
                jle    lj52
                jmp    pe_hurt
lj52:
                mov    word [vy], -1280 ; stomp and bounce
                mov    word [ecool+bx], 8
                cmp    word [etype+bx], 1
                jne    pe_koopa
                mov    word [etype+bx], 5 ; goomba stays flat for a second
                mov    word [ecool+bx], 30
                jmp    pe_score
pe_koopa:       mov    word [etype+bx], 3 ; koopa or moving shell: idle shell
pe_score:       call stompscore
                jmp    pe_next
pe_kick:        mov    word [etype+bx], 4
                mov    word [ecool+bx], 8 ; grace period of 8 frames
                mov    word [evx+bx], 1024 ; sliding shell: 4 pixels a frame
                mov    ax, [px]
                add    ax, 6
                mov    cx, [ex+bx]
                add    cx, 8
                cmp    ax, cx
                jl     pe_kr
                mov    word [evx+bx], -1024 ; mario is on the right: kick left
pe_kr:          mov    ax, 400
                call addscore
                jmp    pe_next
pe_hurt:        cmp    byte [pinv], 0
                jne    pe_next          ; still protected
                cmp    byte [hp], 2
                je     pe_shrink
                call killplayer          ; small mario dies
                ret
pe_shrink:      mov    byte [hp], 1     ; super mario becomes small
                mov    word [ph], 16
                add    word [py], 16
                mov    word [pyf], 0
                mov    byte [pinv], 120 ; protected for about 120 frames
pe_next:        add    bx, 2
                jmp    pe_loop

; ------------------------------------------------------------------ level
; subroutine to build the original map (level0) from the lvdata table.
; it is called once when the program starts.
buildlevel:     push ax
                push bx
                push cx
                push dx
                push si
                push di
                mov    si, lvdata
blnext:         mov    al, [si]
                cmp    al, 0xff
                jne    lj53
                jmp    bldone
lj53:
                mov    bl, [si+1]       ; a
                xor    bh, bh
                mov    dl, [si+2]       ; b
                xor    dh, dh
                mov    cl, 6
                cmp    al, 0
                jne    blvert
                shl    bx, cl           ; horizontal: row*64 + first column
                add    bx, dx
                mov    dx, 1            ; step of one tile
                jmp    blfill
blvert:         shl    dx, cl           ; vertical: first row*64 + column
                add    bx, dx
                mov    dx, 64           ; step of one row
blfill:         mov    di, bx
                add    di, level0
                mov    al, [si+3]
                sub    al, [si+2]
                inc    al
                xor    ah, ah
                mov    cx, ax           ; number of tiles
                mov    al, [si+4]
blput:          mov    [di], al
                add    di, dx
                loop   blput
                add    si, 5
                jmp    blnext
bldone:         pop    di
                pop    si
                pop    dx
                pop    cx
                pop    bx
                pop    ax
                ret

; subroutine to restore the working map from the original map and reset
; the enemies (called at every game or life start)
initlevel:      push es
                push ax
                push cx
                push si
                push di
                push ds
                pop    es               ; string instructions need es = ds
                cld
                mov    si, level0
                mov    di, level
                mov    cx, LW*LH/2
                rep    movsw            ; working map = original map
                mov    si, etype0
                mov    di, etype
                mov    cx, NE
                rep    movsw
                mov    si, ex0
                mov    di, ex
                mov    cx, NE
                rep    movsw
                mov    si, evx0
                mov    di, evx
                mov    cx, NE
                rep    movsw
                mov    di, ey
                mov    cx, NE
                mov    ax, 144          ; all enemies start on the ground
                rep    stosw
                xor    ax, ax
                mov    di, exf
                mov    cx, NE
                rep    stosw
                mov    di, ecool
                mov    cx, NE
                rep    stosw
                pop    di
                pop    si
                pop    cx
                pop    ax
                pop    es
                ret

; ------------------------------------------------------------------ render
render:         mov    es, [bufseg]
                mov    bl, [state]
                xor    bh, bh
                shl    bx, 1
                jmp    word [rndtab+bx]

draw_game:      call draw_world
                call draw_actors
                call draw_hud
                cmp    byte [state], 2
                je     dg_pause
                cmp    byte [state], 5
                je     dg_clear
                ret
dg_pause:       mov    ax, rc_pause
                push ax
                call drawrects
                mov    ax, tx_pause
                push ax
                call drawtexts
                ret
dg_clear:       mov    ax, rc_clear
                push ax
                call drawrects
                mov    ax, tx_clear
                push ax
                call drawtexts
                mov    ax, tx_enter
                push ax
                call drawtexts
                ret

draw_world:     mov    ax, rc_sky
                push ax
                call drawrects
                xor    bx, bx           ; parallax clouds
dw_cloud:       cmp    bx, 8
                jb     lj54
                jmp    dw_tiles
lj54:
                mov    ax, [cloudx+bx]
                mov    dx, [camx]
                shr    dx, 1
                sub    ax, dx
                cmp    ax, -48
                jl     dw_cnext
                cmp    ax, 320
                jg     dw_cnext
                mov    [tx], ax
                mov    word [ty], 34
                test   bl, 2
                jz     dw_cy
                mov    word [ty], 54
dw_cy:          mov    ax, s_cloud
                call spriteat
dw_cnext:       add    bx, 2
                jmp    dw_cloud

dw_tiles:       mov    ax, [camx]
                mov    cl, 4
                shr    ax, cl
                mov    [c0], ax         ; first visible column
                mov    ax, [camx]
                and    ax, 15
                mov    [coff], ax       ; pixels scrolled inside that column
                mov    word [rr], 0
dw_row:         mov    word [ii], 0
dw_col:         mov    ax, [c0]
                add    ax, [ii]
                cmp    ax, LW
                jb     lj55
                jmp    dw_skip
lj55:
                mov    bx, [rr]
                mov    cl, 6
                shl    bx, cl
                add    bx, ax
                mov    al, [level+bx]
                or     al, al
                jz     dw_skip
                xor    ah, ah
                push ax                 ; tile code
                mov    ax, [ii]
                mov    cl, 4
                shl    ax, cl
                sub    ax, [coff]
                push ax                 ; screen x
                mov    ax, [rr]
                mov    cl, 4
                shl    ax, cl
                add    ax, 16           ; below the hud
                push ax                 ; screen y (last row is clipped)
                call drawtile
dw_skip:        inc    word [ii]
                cmp    word [ii], 21
                jae    lj56
                jmp    dw_col
lj56:
                inc    word [rr]
                cmp    word [rr], LH
                jae    lj57
                jmp    dw_row
lj57:
                ret

draw_actors:    cmp    byte [mtype], 0
                je     da_enemies
                mov    ax, [mx]
                sub    ax, [camx]
                mov    [tx], ax
                mov    ax, [my]
                add    ax, 16
                mov    [ty], ax
                mov    ax, s_mush
                call spriteat
da_enemies:     xor    bx, bx
da_loop:        cmp    bx, NE*2
                jb     lj58
                jmp    da_player
lj58:
                mov    ax, [etype+bx]
                or     ax, ax
                jnz    lj59
                jmp    da_next
lj59:
                mov    dx, [ex+bx]
                sub    dx, [camx]
                cmp    dx, -16
                jge    lj60
                jmp    da_next
lj60:
                cmp    dx, 320
                jle    lj61
                jmp    da_next
lj61:
                mov    [tx], dx
                mov    dx, [ey+bx]
                add    dx, 16
                mov    [ty], dx
                cmp    ax, 1
                je     da_goomba
                cmp    ax, 2
                je     da_koopa
                cmp    ax, 5
                je     da_flat
                mov    ax, s_shell
                jmp    da_draw
da_goomba:      mov    ax, s_goomba
                jmp    da_draw
da_koopa:       mov    ax, s_koopa
                jmp    da_draw
da_flat:        add    word [ty], 10    ; squashed goomba sits on the ground
                mov    ax, s_flat
da_draw:        call spriteat
da_next:        add    bx, 2
                jmp    da_loop

da_player:      test   byte [pinv], 4   ; blink while protected
                jnz    da_done
                mov    ax, [px]
                sub    ax, [camx]
                sub    ax, 2            ; mario's 16 pixel box
                mov    [tx], ax
                mov    ax, [py]
                add    ax, 16
                mov    [ty], ax
                call drawmario
da_done:        ret

; subroutine to draw mario at [tx],[ty] with a pose: standing, walking,
; running or jumping, mirrored when he looks left
drawmario:      push ax
                push bx
                push cx
                mov    byte [mirror], 0
                cmp    byte [face], 1
                je     dm_ok
                mov    byte [mirror], 1 ; looking left
dm_ok:          mov    ax, m_top        ; cap, face and shirt
                call spriteat
                cmp    word [ph], 16
                ja     lj62
                jmp    dm_pose   ; super mario has a longer body
lj62:
                mov    ax, [tx]
                add    ax, 3
                push ax
                mov    ax, [ty]
                add    ax, 12
                push ax
                mov    ax, 10
                push ax
                mov    ax, [ph]
                sub    ax, 16
                push ax
                mov    ax, 1
                push ax
                call fillrect
dm_pose:        xor    cx, cx           ; cx = 1 when jumping
                cmp    byte [state], 3
                jne    lj63
                jmp    dm_jump
lj63:
                cmp    byte [ongr], 0
                jne    lj64
                jmp    dm_jump
lj64:
                mov    ax, [vx]
                or     ax, ax
                jnz    dm_moving
                mov    ax, p_stand
                jmp    dm_legs
dm_moving:      jns    dm_abs
                neg    ax
dm_abs:         cmp    ax, 770          ; faster than walking speed: running
                ja     dm_run
                mov    ax, p_walk1
                test   byte [frame], 4
                jz     dm_legs
                mov    ax, p_walk2
                jmp    dm_legs
dm_run:         mov    ax, p_run1
                test   byte [frame], 2
                jz     dm_legs
                mov    ax, p_run2
                jmp    dm_legs
dm_jump:        mov    ax, p_jump
                mov    cx, 1
dm_legs:        mov    bx, ax
                push word [tx]
                mov    ax, [ty]
                add    ax, [ph]
                sub    ax, 4            ; legs are the bottom four rows
                push ax
                push bx
                call drawshape
                or     cx, cx
                jz     dm_done
                mov    ax, j_arm        ; arm up while jumping
                call spriteat
dm_done:        mov    byte [mirror], 0
                pop    cx
                pop    bx
                pop    ax
                ret

draw_hud:       mov    ax, rc_hud
                push ax
                call drawrects
                mov    ax, tx_hud
                push ax
                call drawtexts
                mov    ax, nm_hud
                push ax
                call drawnums
                mov    bx, 8            ; second heart: grey when small
                cmp    byte [hp], 2
                jne    dh_heart
                mov    bx, 4
dh_heart:       mov    ax, 276
                push ax
                mov    ax, 9
                push ax
                mov    ax, 8
                push ax
                mov    ax, 7
                push ax
                push bx
                call fillrect
                ret

draw_title:     mov    ax, rc_title
                push ax
                call drawrects
                mov    word [tscale], 2
                mov    ax, tx_shadow
                push ax
                call drawtexts
                mov    ax, tx_big
                push ax
                call drawtexts
                mov    word [tscale], 1
                mov    ax, tx_title
                push ax
                call drawtexts

                mov    bx, 7            ; menu entries: yellow when selected
                cmp    byte [menusel], 0
                jne    dt_m1
                mov    bx, 14
dt_m1:          mov    ax, 124
                push ax
                mov    ax, 98
                push ax
                mov    ax, s_start
                push ax
                push bx
                call drawtext
                mov    bx, 7
                cmp    byte [menusel], 1
                jne    dt_m2
                mov    bx, 14
dt_m2:          mov    ax, 124
                push ax
                mov    ax, 118
                push ax
                mov    ax, s_exit
                push ax
                push bx
                call drawtext
                mov    bx, 98           ; arrow beside the selection
                cmp    byte [menusel], 0
                je     dt_arrow
                mov    bx, 118
dt_arrow:       mov    ax, 110
                push ax
                push bx
                mov    ax, s_arrow
                push ax
                mov    ax, 14
                push ax
                call drawtext

                mov    word [ph], 16    ; decoration on the ground strip
                mov    byte [face], 1
                mov    byte [ongr], 1
                mov    word [vx], 0
                mov    word [tx], 38
                mov    word [ty], 144
                call drawmario
                mov    word [tx], 260
                mov    word [ty], 144
                mov    ax, s_goomba
                call spriteat
                ret

draw_lifelost:  mov    ax, rc_black
                push ax
                call drawrects
                mov    ax, tx_lifelost
                push ax
                call drawtexts
                mov    ax, nm_lifelost
                push ax
                call drawnums
                ret

draw_gameover:  mov    ax, rc_black
                push ax
                call drawrects
                mov    ax, tx_over
                push ax
                call drawtexts
                mov    ax, nm_over
                push ax
                call drawnums
                ret

; ------------------------------------------------------------------ main program
start:          mov    bx, 0x1000       ; keep 64k for the program (es = psp)
                mov    ah, 0x4a
                int    0x21             ; give the rest of memory back to dos
                jnc    lj65
                jmp    nomem
lj65:
                mov    bx, 0x0fa0       ; 64000 bytes = 4000 paragraphs
                mov    ah, 0x48
                int    0x21             ; ask dos for the off-screen buffer
                jnc    lj66
                jmp    nomem
lj66:
                mov    [bufseg], ax

                mov    ax, 0x1130       ; ask bios for the 8x8 rom font
                mov    bh, 3
                int    0x10             ; returns es:bp -> font
                push ds
                push es
                pop    ds
                mov    si, bp
                push cs
                pop    es
                mov    di, font
                mov    cx, 512
                cld
                rep    movsw            ; keep a private copy of the font
                pop    ds

                call buildlevel         ; original map, built once

                mov    ax, 0x0013       ; 320x200 with 256 colors
                int    0x10

                xor    ax, ax
                mov    es, ax           ; point es to the IVT
                mov    ax, [es:9*4]
                mov    [oldkb], ax
                mov    ax, [es:9*4+2]
                mov    [oldkb+2], ax
                mov    ax, [es:8*4]
                mov    [oldtm], ax
                mov    ax, [es:8*4+2]
                mov    [oldtm+2], ax
                cli                      ; hook keyboard and timer
                mov    word [es:9*4], kbisr
                mov    [es:9*4+2], cs
                mov    word [es:8*4], timerisr
                mov    [es:8*4+2], cs
                mov    al, 0x36          ; timer channel 0, 30 ticks a second
                out    0x43, al
                mov    ax, TMDIV
                out    0x40, al
                mov    al, ah
                out    0x40, al
                sti

mainloop:       cmp    byte [tick], 0   ; wait until a frame is due
                je     mainloop
                cli
                dec    byte [tick]      ; take one frame (no tick is thrown away)
                sti
                inc    byte [frame]
                cmp    byte [quit], 0
                jne    shutdown
                call update
                call clearpress         ; forget key presses we have just used
                cmp    byte [tick], 0
                jne    mainloop         ; behind schedule: skip drawing, catch up
                call render
                call vsync
                call blit
                jmp    mainloop

shutdown:       xor    ax, ax
                mov    es, ax
                cli
                mov    ax, [oldkb]
                mov    [es:9*4], ax     ; restore keyboard vector
                mov    ax, [oldkb+2]
                mov    [es:9*4+2], ax
                mov    ax, [oldtm]
                mov    [es:8*4], ax     ; restore timer vector
                mov    ax, [oldtm+2]
                mov    [es:8*4+2], ax
                mov    al, 0x36          ; timer back to 18.2 ticks a second
                out    0x43, al
                xor    al, al
                out    0x40, al
                out    0x40, al
                sti
                mov    ax, 0x0003       ; back to text mode
                int    0x10

                mov    ax, 0x4c00       ; terminate program
                int    0x21

nomem:          mov    dx, msg_nomem    ; could not get memory for the buffer
                mov    ah, 9
                int    0x21
                mov    ax, 0x4c01
                int    0x21
