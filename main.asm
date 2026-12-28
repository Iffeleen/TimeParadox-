; ============================================================
;  main.asm  -  Ifreet  (I2 game flow, I7 joining)
;  THE TIME PARADOX. Open THIS file in EMU8086 and click "emulate".
;  All .inc files must be in the same folder.
; ============================================================
org 100h
jmp start

; ---------- shared variables (Ifreet and Eshika both use them) ----------
score    DW 0             ; points, never below 0
timeleft DW 300           ; seconds left
setno    DB 0             ; puzzle set: 0 = A, 1 = B, 2 = C
room     DB 1             ; room number, 1 to 4
clue1    DB 0             ; digit from room 1
clue2    DB 0             ; digit from room 2
clue3    DB 0             ; digit from room 3
hintused DB 0             ; 1 = hint already used in this room

include 'screen.inc'      ; Eshika (first, because it has the colours)
include 'keypad.inc'      ; Eshika
include 'mouse.inc'       ; Ifreet
include 'timer.inc'       ; Ifreet
include 'score.inc'       ; Ifreet
include 'room1.inc'       ; Ifreet
include 'room2.inc'       ; Eshika
include 'room3.inc'       ; Eshika
include 'room4.inc'       ; Ifreet

start:
    cli                   ; IF = 0. With IF = 1, EMU8086 reads the file
                          ; c:\emu8086.hw again and again, which is slow.
                          ; Remove this line to run in DOS or DOSBox.
    mov ax, 0003h         ; AH = 00h set video mode, AL = 03h text 80 x 25
    int 10h
    mov ah, 1             ; AH = 01h cursor shape
    mov cx, 2000h         ; CH = 20h hides the blinking text cursor
    int 10h
    call MOUSE_INIT       ; carry = 1 if there is no mouse
    jc no_mouse
    call PICK_SET         ; choose the first puzzle set

go_menu:
    call MENU_SCREEN      ; AX = 0 START GAME, 2 EXIT
    cmp ax, 2
    je quit

new_game:
    call RESET_GAME
    call STORY_SCREEN
    call TIMER_START      ; the countdown starts after the story

; Every room answers the same way:
;   carry = 1 time ran out.   DL = 0 solved, DL = 2 EXIT was clicked.
; Check the carry first, because CMP changes it.
    call ROOM1
    jc ending
    cmp dl, 2
    je go_menu
    call ROOM2
    jc ending
    cmp dl, 2
    je go_menu
    call ROOM3
    jc ending
    cmp dl, 2
    je go_menu
    call ROOM4
    jc ending
    cmp dl, 2
    je go_menu

    mov ax, timeleft      ; AX = bonus: 1 point for each second left
    call ADD_SCORE
ending:
    call END_SCREEN       ; looks at timeleft and score.  AX = 0 PLAY AGAIN
    cmp ax, 0
    je new_game

quit:
    call HIDE_MOUSE
    mov ax, 0003h         ; clear the screen
    int 10h
    mov ax, 4C00h         ; AH = 4Ch end the program
    int 21h

no_mouse:
    mov dx, offset txt_nomouse ; DX = address of the text
    mov ah, 9             ; AH = 09h print a text that ends in $
    int 21h
    mov ax, 4C00h
    int 21h
txt_nomouse DB 'Mouse not found. This game needs a mouse.$'

; ------------------------------------------------------------
; PICK_SET : choose set 0, 1 or 2 from the clock
;   IN  : nothing        OUT : setno
;   USES: AH = 0 asks INT 1Ah for the time, DX = ticks
;         AX = number to divide, BX = 3, DX = remainder 0 to 2
; ------------------------------------------------------------
PICK_SET PROC
    push ax
    push bx
    push cx
    push dx
    mov ah, 0
    int 1Ah               ; CX:DX = ticks since midnight
    mov ax, dx            ; AX = low part of the ticks
    mov dx, 0             ; DX must be 0 before a 16-bit DIV
    mov bx, 3
    div bx                ; AX = answer, DX = remainder
    mov setno, dl
    pop dx
    pop cx
    pop bx
    pop ax
    ret
PICK_SET ENDP

; ------------------------------------------------------------
; RESET_GAME : clear everything, go to the next puzzle set
;   IN : nothing    OUT : shared variables    no register changes
;   (the rooms reset room, hintused and the word tiles themselves)
; ------------------------------------------------------------
RESET_GAME PROC
    mov score, 0
    mov timeleft, 300
    mov clue1, 0
    mov clue2, 0
    mov clue3, 0
    inc setno             ; A, B, C, A ... so PLAY AGAIN is a new puzzle
    cmp setno, 3
    jb reset_end
    mov setno, 0
reset_end:
    ret
RESET_GAME ENDP
