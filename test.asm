; ============================================================
; test.asm  -  plays all of Eshika's parts in order:
; menu, story, Room 2, Room 3, ending.
; Keep all the files in one folder, open this one and click "emulate".
; ============================================================

org 100h
jmp start

include 'ifreet_temp.inc'
include 'screen.inc'
include 'keypad.inc'
include 'room2.inc'
include 'room3.inc'

start:
    mov ax, 0003h         ; text mode, 80 x 25
    int 10h
    mov ah, 1             ; hide the blinking text cursor
    mov cx, 2000h
    int 10h
    mov ax, 0             ; start the mouse
    int 33h
    mov ax, 1             ; show the pointer
    int 33h

test_menu:
    call MENU_SCREEN
    cmp al, 2
    je test_quit

test_new:                 ; TEMPORARY: a new game resets everything
    mov score, 0
    mov timeleft, 300
    mov clue1, 0
    mov clue2, 0
    mov clue3, 0
    call STORY_SCREEN
    mov ah, 0
    int 1Ah
    mov tmp_tick, dx      ; the countdown starts now

    call ROOM2
    jc test_ending        ; time ran out
    cmp dl, 2
    je test_menu          ; EXIT was clicked
    call ROOM3
    jc test_ending
    cmp dl, 2
    je test_menu

    mov ax, 200           ; TEMPORARY: points for Ifreet's rooms 1 and 4
    call ADD_SCORE
    mov ax, timeleft      ; time bonus: +1 for each second left
    call ADD_SCORE

test_ending:
    call END_SCREEN
    inc setno             ; TEMPORARY: next set each game: A, B, C, A ...
    cmp setno, 3
    jb test_choice
    mov setno, 0
test_choice:
    cmp al, 0
    je test_new           ; PLAY AGAIN

test_quit:
    mov ax, 2             ; hide the pointer
    int 33h
    mov ax, 0003h         ; clear the screen
    int 10h
    int 20h               ; end the program
