; ============================================================
;  full-game.asm  -  main.asm with every .inc file pasted in.
;  Ifreet and Eshika together in one file. Paste it into EMU8086 to run the game.
;  THE TIME PARADOX. Open THIS file in EMU8086 and click "emulate".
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

; ============================================================
; screen.inc  -  Eshika  (E1 drawing, E2 menu, E6 bar/story/endings)
;
; Every procedure keeps the registers it uses, except its result.
; A BOX is four bytes:    left column, top row, right column, bottom row
; A BUTTON is a box followed by its text, ending in 0.
; A BUTTON LIST is a list of button addresses, ending in 0.
; A PAGE is a list of line addresses. The lines stand one after another in
; memory, the last address is the end of the last line, then comes a 0.
;
; EMU8086 runs slowly, so we save instructions: one interrupt fills a whole
; box or prints a whole text, instead of a loop for every letter.
; ============================================================

; ---------- colours (first digit = background, second = text) ----------
CLR_BACK   EQU 07h        ; grey on black     (normal text)
CLR_LINE   EQU 30h        ; cyan              (borders)
CLR_TITLE  EQU 0Eh        ; yellow on black   (titles)
CLR_INFO   EQU 0Bh        ; cyan on black     (instructions)
CLR_BAR    EQU 1Fh        ; white on blue     (top bar)
CLR_BTN    EQU 1Fh        ; white on blue     (buttons, tiles)
CLR_HOVER  EQU 30h        ; black on cyan     (button under the mouse)
CLR_GOOD   EQU 2Fh        ; white on green    (correct, used tile, ENTER)
CLR_BAD    EQU 4Fh        ; white on red      (wrong, EXIT)
CLR_HINT   EQU 5Fh        ; white on purple   (hint)

; ============================================================
; E1 - DRAWING MODULE
; ============================================================

; CELL_ADDR: find a screen cell in video memory.
; in:  DH = row, DL = column
; out: ES:DI = address of the cell.   DI = (row * 80 + column) * 2
CELL_ADDR PROC
    push ax
    push bx
    mov ax, 0B800h
    mov es, ax
    mov al, 80
    mul dh                ; AX = row * 80
    mov bl, dl
    mov bh, 0
    add ax, bx            ; + column
    shl ax, 1             ; * 2, because each cell is two bytes
    mov di, ax
    pop bx
    pop ax
    ret
CELL_ADDR ENDP

; DRAW_BOX: fill a rectangle with one colour.
; in: SI = address of box, BL = colour
; INT 10h service 06h clears a window: CH,CL = top row, left column,
; DH,DL = bottom row, right column, BH = colour.
DRAW_BOX PROC
    push ax
    push bx
    push cx
    push dx
    mov cl, [si]
    mov ch, [si+1]
    mov dl, [si+2]
    mov dh, [si+3]
    mov bh, bl
    mov ax, 0600h         ; AL = 0 means clear the whole window
    int 10h
    pop dx
    pop cx
    pop bx
    pop ax
    ret
DRAW_BOX ENDP

; DRAW_FRAME: draw a border around a box, black inside.
; It fills the box with the colour, then a smaller box with black.
; in: SI = address of box, BL = colour
DRAW_FRAME PROC
    push ax
    push bx
    push cx
    push dx
    call DRAW_BOX
    mov cl, [si]
    add cl, 2             ; two columns look as thick as one row
    mov ch, [si+1]
    inc ch
    mov dl, [si+2]
    sub dl, 2
    mov dh, [si+3]
    dec dh
    mov bh, CLR_BACK
    mov ax, 0600h
    int 10h
    pop dx
    pop cx
    pop bx
    pop ax
    ret
DRAW_FRAME ENDP

; PRINT_AT: print text at a position.
; in: DH = row, DL = column, SI = text ending in 0, BL = colour
PRINT_AT PROC
    push ax
    push cx
    call STR_LEN
    mov cl, al
    mov ch, 0
    call PRINT_LEN
    pop cx
    pop ax
    ret
PRINT_AT ENDP

; PRINT_LEN: print text when its length is already known.
; in: DH = row, DL = column, SI = text, CX = length, BL = colour
; INT 10h service 13h prints a whole text: ES:BP = text, BH = page 0.
PRINT_LEN PROC
    jcxz print_none       ; nothing to print
    push ax
    push bx
    push bp
    push es
    mov ax, ds
    mov es, ax
    mov bp, si
    mov bh, 0
    mov ax, 1301h
    int 10h
    pop es
    pop bp
    pop bx
    pop ax
print_none:
    ret
PRINT_LEN ENDP

; PRINT_PAGE: print the lines of a page, each in the middle of its row.
; The length of a line = next address - this address - 1 (for its 0).
; in: DI = page, DH = first row, AL = how many rows down for each line,
;     BL = colour
PRINT_PAGE PROC
    push cx
    push dx
    push si
    push di
page_next:
    mov si, [di]
    mov cx, [di+2]
    cmp cx, 0
    je page_end
    sub cx, si
    dec cx
    mov dl, 80
    sub dl, cl
    shr dl, 1             ; column = (80 - length) / 2
    call PRINT_LEN
    add dh, al
    add di, 2
    jmp page_next
page_end:
    pop di
    pop si
    pop dx
    pop cx
    ret
PRINT_PAGE ENDP

; PRINT_NUM: print a number (0 to 65535), then two spaces that wipe
; old digits when the number gets shorter (100 -> 99).
; in: AX = number, DH = row, DL = column, BL = colour
PRINT_NUM PROC
    push ax
    push bx
    push cx
    push dx
    push di
    push es
    cld
    call CELL_ADDR
    mov num_colour, bl
    mov cx, 0             ; CX counts the digits
    mov bx, 10
num_split:
    mov dx, 0
    div bx                ; DX = last digit, AX = the rest
    push dx               ; digits come out backwards, so stack them
    inc cx
    cmp ax, 0
    jne num_split
    mov ah, num_colour
num_print:
    pop dx
    mov al, dl
    add al, '0'           ; 5 becomes '5'
    stosw
    loop num_print
    mov al, ' '
    stosw
    stosw
    pop es
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret
PRINT_NUM ENDP
num_colour DB 0

; STR_LEN: count the letters of a text.
; in: SI = text ending in 0      out: AX = length
STR_LEN PROC
    push si
    mov ax, si
    dec si
len_next:
    inc si
    cmp byte ptr [si], 0
    jne len_next
    sub si, ax            ; length = address of the 0 - start
    mov ax, si
    pop si
    ret
STR_LEN ENDP

; PRINT_CENTER: print text in the middle of a row.
; in: DH = row, SI = text, BL = colour
PRINT_CENTER PROC
    push ax
    push cx
    push dx
    call STR_LEN
    mov cx, ax
    mov dl, 80
    sub dl, cl
    shr dl, 1             ; column = (80 - length) / 2
    call PRINT_LEN
    pop dx
    pop cx
    pop ax
    ret
PRINT_CENTER ENDP

; DRAW_LABEL: draw a box with a text in its middle.
; in: SI = address of box, DI = text, BL = colour
DRAW_LABEL PROC
    push ax
    push cx
    push dx
    push si
    call DRAW_BOX
    mov dh, [si+1]
    add dh, [si+3]
    shr dh, 1             ; row = (top + bottom) / 2
    mov dl, [si]
    add dl, [si+2]
    inc dl                ; left + right + 1
    mov si, di
    call STR_LEN
    mov cx, ax
    sub dl, cl
    shr dl, 1             ; column = (left + right + 1 - length) / 2
    call PRINT_LEN
    pop si
    pop dx
    pop cx
    pop ax
    ret
DRAW_LABEL ENDP

; DRAW_BUTTON: draw one button.   in: SI = button, BL = colour
DRAW_BUTTON PROC
    push di
    mov di, si
    add di, 4             ; the text starts after the four box bytes
    call DRAW_LABEL
    pop di
    ret
DRAW_BUTTON ENDP

; DRAW_LIST: draw every button of a list.   in: DI = list, BL = colour
DRAW_LIST PROC
    push si
    push di
list_next:
    mov si, [di]
    cmp si, 0
    je list_end
    call DRAW_BUTTON
    add di, 2             ; each address is two bytes
    jmp list_next
list_end:
    pop di
    pop si
    ret
DRAW_LIST ENDP

; FIND_BUTTON: which button of a list is under the mouse?
; in:  CL = column, CH = row, DI = list
; out: AL = 0 for the first button, 1 for the second ..., 0FFh = none
FIND_BUTTON PROC
    push si
    push di
    mov al, 0
find_next:
    mov si, [di]
    cmp si, 0
    je find_none
    cmp ch, [si+3]        ; most buttons are on another row, so check
    ja find_skip          ; the rows here first: it is faster
    cmp ch, [si+1]
    jb find_skip
    call IN_BOX           ; Ifreet: carry = 1 if inside
    jc find_end
find_skip:
    inc al
    add di, 2
    jmp find_next
find_none:
    mov al, 0FFh
find_end:
    pop di
    pop si
    ret
FIND_BUTTON ENDP

; CLEAR_SCREEN: empty the whole screen.
CLEAR_SCREEN PROC
    push bx
    push si
    mov si, offset box_screen
    mov bl, CLR_BACK
    call DRAW_BOX
    pop si
    pop bx
    ret
CLEAR_SCREEN ENDP

; HIDE_MOUSE and SHOW_MOUSE: hide the pointer before drawing and show it
; after, or it leaves marks. Always use them as a pair.
HIDE_MOUSE PROC
    push ax
    mov ax, 2
    int 33h
    pop ax
    ret
HIDE_MOUSE ENDP

SHOW_MOUSE PROC
    push ax
    mov ax, 1
    int 33h
    pop ax
    ret
SHOW_MOUSE ENDP

; WAIT_BUTTON: wait for a click on a button of a list. The button under
; the mouse changes colour. The timer does not run here, so use it only
; for the menu, story and ending screens.
; in: DI = list (already drawn in CLR_BTN)      out: AX = button number
WAIT_BUTTON PROC
    push bx
    push cx
    mov hot_button, 0FFh
wait_old:                 ; ignore a click left over from the last screen
    call MOUSE_READ
    cmp bl, 1
    je wait_old
wait_loop:
    call MOUSE_READ       ; Ifreet: CL = column, CH = row, BL = 1 if pressed
    call FIND_BUTTON
    cmp bl, 1
    jne wait_colour
    cmp al, 0FFh
    jne wait_up           ; clicked on a button: answer at once
wait_colour:
    cmp al, hot_button
    je wait_loop          ; still on the same button
    ; Paint only ONE button, then look at the mouse again. Painting is
    ; slow, and a click made during it would be missed.
    cmp hot_button, 0FFh
    je wait_light
    mov al, hot_button    ; the old button goes back to normal
    mov hot_button, 0FFh
    mov ah, CLR_BTN
    call PAINT_BUTTON
    jmp wait_loop
wait_light:
    mov hot_button, al
    mov ah, CLR_HOVER     ; the new one lights up
    call PAINT_BUTTON
    jmp wait_loop
wait_up:
    call MOUSE_READ       ; one press = one click: wait for the release
    cmp bl, 1
    je wait_up
    mov ah, 0
    pop cx
    pop bx
    ret
WAIT_BUTTON ENDP
hot_button DB 0FFh

; PAINT_BUTTON: redraw one button of a list.
; in: DI = list, AL = button number (0FFh = do nothing), AH = colour
PAINT_BUTTON PROC
    cmp al, 0FFh
    je paint_end
    push bx
    push si
    mov bl, al
    mov bh, 0
    shl bx, 1             ; each address in the list is two bytes
    mov si, [di+bx]
    mov bl, ah
    call HIDE_MOUSE
    call DRAW_BUTTON
    call SHOW_MOUSE
    pop si
    pop bx
paint_end:
    ret
PAINT_BUTTON ENDP

box_screen DB 0, 0, 79, 24

; ============================================================
; E2 - MAIN MENU AND HOW TO PLAY
; ============================================================

; MENU_SCREEN: show the menu until START GAME or EXIT is clicked.
; out: AX = 0 for START GAME, 2 for EXIT
MENU_SCREEN PROC
    push bx
    push dx
    push si
    push di
menu_draw:
    call HIDE_MOUSE
    mov si, offset box_screen
    mov bl, CLR_LINE
    call DRAW_FRAME
    mov dh, 5
    mov bl, CLR_TITLE
    mov si, offset txt_title
    call PRINT_CENTER
    mov dh, 7
    mov bl, CLR_INFO
    mov si, offset txt_sub
    call PRINT_CENTER
    mov dl, 7             ; an hourglass on each side
    call DRAW_GLASS
    mov dl, 66
    call DRAW_GLASS
    mov di, offset menu_list
    mov bl, CLR_BTN
    call DRAW_LIST
    call SHOW_MOUSE
    call WAIT_BUTTON
    cmp al, 1
    jne menu_end
    call HOW_SCREEN
    jmp menu_draw
menu_end:
    pop di
    pop si
    pop dx
    pop bx
    ret
MENU_SCREEN ENDP

; DRAW_GLASS: a small hourglass, rows 13 to 17.   in: DL = column
DRAW_GLASS PROC
    push bx
    push cx
    push dx
    push si
    mov bl, CLR_TITLE
    mov dh, 13
    mov si, offset txt_glass
    mov cx, 5
glass_row:
    push cx
    mov cx, 7             ; each line is 7 letters
    call PRINT_LEN
    pop cx
    add si, 7
    inc dh
    loop glass_row
    pop si
    pop dx
    pop cx
    pop bx
    ret
DRAW_GLASS ENDP

; HOW_SCREEN: show the rules until BACK is clicked.
HOW_SCREEN PROC
    push ax
    push si
    push di
    mov si, offset how_page
    mov di, offset how_list
    call TEXT_SCREEN
    pop di
    pop si
    pop ax
    ret
HOW_SCREEN ENDP

; TEXT_SCREEN: a page with a border: a title, some lines, then buttons.
; in:  SI = page (its first line is the title), DI = button list
; out: AX = button number
TEXT_SCREEN PROC
    push bx
    push dx
    call HIDE_MOUSE
    push si
    mov si, offset box_screen
    mov bl, CLR_LINE
    call DRAW_FRAME
    pop si
    push di
    mov di, si
    mov dh, 4
    mov al, 2
    mov bl, CLR_BACK
    call PRINT_PAGE
    pop di
    push si
    mov si, [si]          ; print the title again, in yellow
    mov bl, CLR_TITLE
    call PRINT_CENTER
    pop si
    mov bl, CLR_BTN
    call DRAW_LIST
    call SHOW_MOUSE
    call WAIT_BUTTON
    pop dx
    pop bx
    ret
TEXT_SCREEN ENDP

txt_title DB 'T H E   T I M E   P A R A D O X', 0
txt_sub   DB 'Escape Before Time Runs Out', 0
txt_glass DB '======='
          DB ' \***/ '
          DB '  \*/  '
          DB '  /*\  '
          DB '======='

btn_start DB 29, 12, 50, 14, 'START GAME', 0
btn_how   DB 29, 16, 50, 18, 'HOW TO PLAY', 0
btn_quit  DB 29, 20, 50, 22, 'EXIT', 0
menu_list DW offset btn_start
          DW offset btn_how
          DW offset btn_quit
          DW 0

how_1  DB 'HOW TO PLAY', 0
how_2  DB 'You are trapped in a time loop. Solve four rooms to escape.', 0
how_3  DB 'Every correct answer earns 100 points and a clue.', 0
how_4  DB 'Remember the clues! You need them in the last room.', 0
how_5  DB 'A wrong answer costs 10 points. A hint costs 20 points.', 0
how_6  DB 'You have 300 seconds to complete the game.', 0
how_7  DB 'Use mouse clicks for everything.', 0
how_z  DB 0
how_page DW offset how_1
         DW offset how_2
         DW offset how_3
         DW offset how_4
         DW offset how_5
         DW offset how_6
         DW offset how_7
         DW offset how_z
         DW 0
btn_back DB 32, 20, 47, 22, 'BACK', 0
how_list DW offset btn_back
         DW 0

; ============================================================
; E6 - TOP BAR, STORY AND ENDINGS
; ============================================================

; TOP_BAR: draw the bar with the room, time and score.
TOP_BAR PROC
    push bx
    push dx
    push si
    mov si, offset box_bar
    mov bl, CLR_BAR
    call DRAW_BOX
    mov dh, 0
    mov dl, 1
    mov si, offset txt_bar
    push cx
    mov cx, offset name_1 - offset txt_bar - 1
    call PRINT_LEN
    pop cx
    mov dl, 28
    push bx
    mov bl, room          ; room 1 to 4, find its name in the table
    dec bl
    mov bh, 0
    shl bx, 1
    mov si, room_names[bx]
    pop bx
    call PRINT_AT
    call SHOW_TIME
    call SHOW_SCORE
    pop si
    pop dx
    pop bx
    ret
TOP_BAR ENDP

; SHOW_TIME: write only the time in the bar, as three digits. Ifreet's
; timer calls this each second. It must be fast, because a click made
; while we draw is missed, so it writes straight into video memory.
; Row 0, columns 55, 56, 57 = addresses 110, 112, 114 (column * 2).
SHOW_TIME PROC
    push ax
    push bx
    push es
    mov ax, 0B800h
    mov es, ax
    mov ax, timeleft
    mov bl, 100
    div bl                ; AL = first digit, AH = the rest
    add al, '0'           ; 2 becomes '2'
    mov es:[110], al
    mov al, ah
    mov ah, 0
    mov bl, 10
    div bl                ; AL = second digit, AH = third digit
    add al, '0'
    add ah, '0'
    mov es:[112], al
    mov es:[114], ah
    pop es
    pop bx
    pop ax
    ret
SHOW_TIME ENDP

; SHOW_SCORE: write only the score in the bar.
SHOW_SCORE PROC
    push ax
    push bx
    push dx
    mov ax, score
    mov bl, CLR_BAR
    mov dh, 0
    mov dl, 71
    call PRINT_NUM
    pop dx
    pop bx
    pop ax
    ret
SHOW_SCORE ENDP

; ROOM_TOP: start a room screen: empty screen, bar, title, two lines.
; in: DI = page with three lines
ROOM_TOP PROC
    push ax
    push bx
    push dx
    push si
    call CLEAR_SCREEN
    call TOP_BAR
    mov dh, 2
    mov al, 1
    mov bl, CLR_BACK
    call PRINT_PAGE
    mov si, [di]          ; print the title again, in yellow
    mov bl, CLR_TITLE
    call PRINT_CENTER
    pop si
    pop dx
    pop bx
    pop ax
    ret
ROOM_TOP ENDP

; SHOW_MSG: write a message on the bottom row and refresh the score.
; in: SI = text, BL = colour of the row
SHOW_MSG PROC
    push dx
    push si
    call HIDE_MOUSE
    push si
    mov si, offset box_msg
    call DRAW_BOX
    pop si
    mov dh, 24
    call PRINT_CENTER
    call SHOW_SCORE
    call SHOW_MOUSE
    pop si
    pop dx
    ret
SHOW_MSG ENDP

; ROOM_SOLVED: show the clue and wait for a click on CONTINUE.
; in: AL = clue digit      out: carry flag = 1 if time ran out
ROOM_SOLVED PROC
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    call HIDE_MOUSE
    push ax
    mov si, offset box_solved
    mov bl, CLR_BACK
    call DRAW_BOX
    mov si, offset box_clue
    mov bl, CLR_GOOD
    call DRAW_BOX
    mov dh, 12
    mov si, offset txt_solved
    call PRINT_CENTER
    mov dh, 14
    mov si, offset txt_clue
    call PRINT_CENTER
    pop ax
    mov ah, 0
    mov dl, 49
    call PRINT_NUM
    mov di, offset solved_list
    mov bl, CLR_BTN
    call DRAW_LIST
    call SHOW_SCORE
    call SHOW_MOUSE
solved_wait:
    call MOUSE_CLICK      ; Ifreet: carry = 1 if time ran out
    jc solved_end
    call FIND_BUTTON
    cmp al, 0
    jne solved_wait
    clc
solved_end:
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
ROOM_SOLVED ENDP

; STORY_SCREEN: the introduction, until BEGIN is clicked.
STORY_SCREEN PROC
    push ax
    push si
    push di
    mov si, offset story_page
    mov di, offset story_list
    call TEXT_SCREEN
    pop di
    pop si
    pop ax
    ret
STORY_SCREEN ENDP

; END_SCREEN: choose and show the ending.
; timeleft = 0: Trapped Forever.   score 500 or more: Time Master.
; anything else: Narrow Escape.
; out: AX = 0 for PLAY AGAIN, 1 for EXIT
END_SCREEN PROC
    push bx
    push dx
    push si
    push di
    mov bl, CLR_BAD
    mov di, offset trapped_page
    cmp timeleft, 0
    je end_draw
    mov bl, CLR_GOOD
    mov di, offset master_page
    cmp score, 500
    jae end_draw
    mov bl, CLR_HINT
    mov di, offset narrow_page
end_draw:
    call HIDE_MOUSE
    mov si, offset box_screen
    call DRAW_FRAME
    push bx
    mov dh, 5             ; title on row 5, story on rows 8 and 11
    mov al, 3
    mov bl, CLR_BACK
    call PRINT_PAGE
    pop bx
    mov si, offset box_end
    mov di, [di]
    call DRAW_LABEL       ; the title again, in a coloured box
    mov dh, 14
    mov bl, CLR_TITLE
    mov si, offset txt_final
    call PRINT_CENTER
    mov dl, 46
    mov ax, score
    call PRINT_NUM
    mov di, offset end_list
    mov bl, CLR_BTN
    call DRAW_LIST
    call SHOW_MOUSE
    call WAIT_BUTTON
    pop di
    pop si
    pop dx
    pop bx
    ret
END_SCREEN ENDP

box_bar    DB 0, 0, 79, 0
box_msg    DB 0, 24, 79, 24
box_solved DB 0, 9, 79, 24
box_clue   DB 22, 10, 57, 16
box_end    DB 20, 4, 59, 6

txt_bar   DB 'THE TIME PARADOX    ROOM:                       TIME:          SCORE:', 0
name_1    DB '1 FORGOTTEN CLOCK', 0
name_2    DB '2 BROKEN TIMELINE', 0
name_3    DB '3 WORD CHAIN', 0
name_4    DB '4 LAST LOOP', 0
room_names DW offset name_1
           DW offset name_2
           DW offset name_3
           DW offset name_4

txt_solved DB 'DOOR UNLOCKED!   +100 POINTS', 0
txt_clue   DB 'Remember this clue:    ', 0
btn_next   DB 30, 19, 49, 21, 'CONTINUE', 0
solved_list DW offset btn_next
            DW 0

story_1  DB 'THE LOOP BEGINS', 0
story_2  DB 'You wake up in a silent house. Every clock shows the same minute.', 0
story_3  DB 'You open the front door and walk back into the same room.', 0
story_4  DB 'A note says: four rooms hold this loop together.', 0
story_5  DB 'Solve each room, remember its clue, and open the last door.', 0
story_6  DB 'In 300 seconds the loop closes forever.', 0
story_z  DB 0
story_page DW offset story_1
           DW offset story_2
           DW offset story_3
           DW offset story_4
           DW offset story_5
           DW offset story_6
           DW offset story_z
           DW 0
btn_begin  DB 30, 20, 49, 22, 'BEGIN', 0
story_list DW offset btn_begin
           DW 0

master_1  DB 'T I M E   M A S T E R', 0
master_2  DB 'The clocks move again, and this time they obey you.', 0
master_3  DB 'You broke the loop and walked out into tomorrow.', 0
master_z  DB 0
master_page DW offset master_1
            DW offset master_2
            DW offset master_3
            DW offset master_z
            DW 0
narrow_1  DB 'N A R R O W   E S C A P E', 0
narrow_2  DB 'You jump through the door as the loop snaps shut behind you.', 0
narrow_3  DB 'You are free, but your watch still skips a second.', 0
narrow_z  DB 0
narrow_page DW offset narrow_1
            DW offset narrow_2
            DW offset narrow_3
            DW offset narrow_z
            DW 0
trapped_1  DB 'T R A P P E D   F O R E V E R', 0
trapped_2  DB 'The last second falls, and every clock starts again.', 0
trapped_3  DB 'You wake up in a silent house.', 0
trapped_z  DB 0
trapped_page DW offset trapped_1
             DW offset trapped_2
             DW offset trapped_3
             DW offset trapped_z
             DW 0
txt_final   DB 'FINAL SCORE:    ', 0
btn_again   DB 18, 18, 37, 20, 'PLAY AGAIN', 0
btn_leave   DB 42, 18, 61, 20, 'EXIT', 0
end_list    DW offset btn_again
            DW offset btn_leave
            DW 0

; ============================================================
; keypad.inc  -  Eshika  (E3 number pad)
; ============================================================

; KEYPAD: let the player click a number.
; in:  CL = how many digits are allowed (1 to 4)
; out: AX = the number,  DL = 0 for ENTER, 1 for HINT, 2 for EXIT
;      carry flag = 1 if time ran out
; It uses rows 10 to 22. Row 24 is free for messages.
KEYPAD PROC
    push bx
    push cx
    push si
    push di
    push dx
    mov kp_max, cl
    mov kp_len, 0
    mov kp_text, 0        ; empty text
    mov di, offset kp_list
    push di               ; is the pad still on the screen (after a wrong
    push es               ; answer)? Then do not draw it again.
    mov dh, 18            ; look at the E of ENTER in video memory
    mov dl, 47
    call CELL_ADDR
    cmp byte ptr es:[di], 'E'
    pop es
    pop di
    je kp_show

    call HIDE_MOUSE
    mov bl, CLR_BTN
    mov cx, 28            ; each row of keys is one text of 28 letters
    mov dl, 26
    mov dh, 12
    mov si, offset kp_rows
kp_row:
    call PRINT_LEN
    add si, cx
    add dh, 2
    cmp dh, 18
    jbe kp_row
    mov bl, CLR_BACK      ; two black gaps make the three columns
    mov si, offset kp_gap1
    call DRAW_BOX
    mov si, offset kp_gap2
    call DRAW_BOX
    mov bl, CLR_GOOD
    mov si, offset kp_enter
    call DRAW_BUTTON
    mov bl, CLR_HINT
    mov si, offset kp_hint
    call DRAW_BUTTON
    mov bl, CLR_BAD
    mov si, offset kp_exit
    call DRAW_BUTTON
    call SHOW_MOUSE
kp_show:                  ; an empty display
    mov si, offset kp_box
    mov bl, CLR_HOVER
    call DRAW_BOX
kp_wait:
    call MOUSE_CLICK      ; Ifreet: CL = column, CH = row, carry = time out
    jc kp_timeout
    call FIND_BUTTON      ; AL = button number
    cmp al, 9
    jbe kp_digit          ; buttons 0 to 9 are the digits 0 to 9
    cmp al, 10
    je kp_clear
    cmp al, 11
    je kp_done
    cmp al, 12
    je kp_ask_hint
    cmp al, 13
    je kp_leave
    jmp kp_wait           ; clicked on empty space

kp_digit:
    mov bl, kp_len
    cmp bl, kp_max
    jae kp_wait           ; already full: ignore the extra digit
    mov bh, 0
    add al, '0'           ; 5 becomes '5'
    mov kp_text[bx], al
    mov kp_text[bx+1], 0  ; the text must end in 0
    inc kp_len
    push di               ; put only this digit on the display, straight
    push es               ; into video memory: fast, so no click is missed
    mov dh, 10
    mov dl, 38
    add dl, bl            ; BL = how many digits were there before
    call CELL_ADDR
    mov es:[di], al
    pop es
    pop di
    jmp kp_wait

kp_clear:
    mov kp_len, 0
    mov kp_text, 0
    jmp kp_show

kp_ask_hint:
    mov cl, 1
    jmp kp_return
kp_leave:
    mov cl, 2
kp_return:
    mov ax, 0
    pop dx
    mov dl, cl
    clc
    jmp kp_end

kp_timeout:
    mov ax, 0
    pop dx
    mov dl, 2
    stc
    jmp kp_end

kp_done:
    cmp kp_len, 0
    jne kp_number
    jmp kp_wait           ; nothing typed yet
kp_number:
    mov ax, 0             ; build the number: number = number * 10 + digit
    mov si, offset kp_text
    mov bx, 10
kp_build:
    mov cl, [si]
    cmp cl, 0
    je kp_built
    mul bx                ; AX = AX * 10 (DX becomes 0)
    sub cl, '0'           ; '5' becomes 5
    mov ch, 0
    add ax, cx
    inc si
    jmp kp_build
kp_built:
    pop dx
    mov dl, 0
    clc
kp_end:
    pop di
    pop si
    pop cx
    pop bx
    ret
KEYPAD ENDP

kp_max  DB 0
kp_len  DB 0
kp_text DB 5 DUP(0)
kp_rows DB '   1         2         3    '
        DB '   4         5         6    '
        DB '   7         8         9    '
        DB ' CLEAR       0       ENTER  '
kp_gap1 DB 34, 12, 35, 18
kp_gap2 DB 44, 12, 45, 18
kp_box  DB 26, 10, 53, 10

kp_0     DB 36, 18, 43, 18, '0', 0
kp_1     DB 26, 12, 33, 12, '1', 0
kp_2     DB 36, 12, 43, 12, '2', 0
kp_3     DB 46, 12, 53, 12, '3', 0
kp_4     DB 26, 14, 33, 14, '4', 0
kp_5     DB 36, 14, 43, 14, '5', 0
kp_6     DB 46, 14, 53, 14, '6', 0
kp_7     DB 26, 16, 33, 16, '7', 0
kp_8     DB 36, 16, 43, 16, '8', 0
kp_9     DB 46, 16, 53, 16, '9', 0
kp_clr   DB 26, 18, 33, 18, 'CLEAR', 0
kp_enter DB 46, 18, 53, 18, 'ENTER', 0
kp_hint  DB 10, 20, 25, 22, 'HINT -20', 0
kp_exit  DB 54, 20, 69, 22, 'EXIT', 0

; The order matters: button number 5 must be the digit 5.
kp_list DW offset kp_0
        DW offset kp_1
        DW offset kp_2
        DW offset kp_3
        DW offset kp_4
        DW offset kp_5
        DW offset kp_6
        DW offset kp_7
        DW offset kp_8
        DW offset kp_9
        DW offset kp_clr
        DW offset kp_enter
        DW offset kp_hint
        DW offset kp_exit
        DW 0

; ============================================================
;  mouse.inc  -  Ifreet  (I1 mouse module)
;  HIDE_MOUSE and SHOW_MOUSE are in screen.inc.
; ============================================================

; ------------------------------------------------------------
; MOUSE_INIT : start the mouse and show the pointer
;   IN  : nothing
;   OUT : CF = 0 mouse is ready, CF = 1 no mouse
;   USES: AX = 0 reset mouse   -> AX = 0 back means no mouse
;         AX = 1 show pointer
;         BX = number of buttons (we do not need it)
; ------------------------------------------------------------
MOUSE_INIT proc
    push ax
    push bx
    mov ax, 0           ; AX = 0 reset
    int 33h             ; AX = 0FFFFh found, 0 = not found
    cmp ax, 0
    je  mi_none
    mov ax, 1           ; AX = 1 show pointer
    int 33h
    clc                 ; CF = 0 success
    jmp mi_done
mi_none:
    stc                 ; CF = 1 no mouse
mi_done:
    pop bx              ; POP does not change CF
    pop ax
    ret
MOUSE_INIT endp

; ------------------------------------------------------------
; TO_CELL : change pixels into column and row
;   IN  : CX = x in pixels, DX = y in pixels
;   OUT : CL = column 0 to 79, CH = row 0 to 24
;   One letter is 8 pixels, so divide by 8 = three SHR by 1.
; ------------------------------------------------------------
TO_CELL proc
    push dx
    shr cx, 1
    shr cx, 1
    shr cx, 1           ; CX = x / 8 = column (CL)
    shr dx, 1
    shr dx, 1
    shr dx, 1           ; DX = y / 8 = row
    mov ch, dl          ; CH = row
    pop dx
    ret
TO_CELL endp

; ------------------------------------------------------------
; MOUSE_READ : where is the mouse now?
;   IN  : nothing
;   OUT : CL = column, CH = row
;         BL = 1 left button is down, 0 = not down
;   USES: AX = 3 asks for position and buttons
;         CX = x, DX = y, BX = buttons (from INT 33h)
;         SI = counts up to 20 quick looks
;         AL = holds the button while BX is restored
;   If nothing has changed it looks again, up to 20 times, so
;   the menu does not miss a short click while it is busy.
; ------------------------------------------------------------
MOUSE_READ proc
    push ax
    push dx
    push si
    push bx
    mov si, 20
mr_look:
    mov ax, 3
    int 33h             ; CX = x, DX = y, BX = buttons
    test bl, 1
    jnz mr_down         ; the button is down: answer now
    cmp cx, old_x
    jne mr_ready        ; the mouse moved: answer now
    cmp dx, old_y
    jne mr_ready
    dec si
    jnz mr_look
mr_ready:
    mov old_x, cx
    mov old_y, dx
    jmp mr_answer
mr_down:
    mov old_x, 0FFFFh   ; no real x, so the release is noticed at once
mr_answer:
    call TO_CELL        ; CL = column, CH = row
    mov al, bl
    and al, 1           ; keep bit 0 only = left button
    pop bx              ; BH gets its old value back
    mov bl, al          ; BL = left button
    pop si
    pop dx
    pop ax
    ret
MOUSE_READ endp
old_x DW 0              ; mouse position at the last look, in pixels
old_y DW 0

; ------------------------------------------------------------
; MOUSE_CLICK : wait for one new left click
;   IN  : nothing
;   OUT : CF = 0 clicked: CL = column, CH = row
;         CF = 1 time is over
;   USES: AX = 3 for INT 33h
;         BL = buttons, bit 0 = left button
;         CX = x, DX = y at the moment of the click
;         SI = counts 20 mouse checks between two timer checks
;   First it waits until the button is UP, then until it is
;   DOWN. So holding the button is still only one click.
;   EMU8086 is slow and a click is short, so the waiting loop
;   has only a few instructions. A long loop misses clicks.
; ------------------------------------------------------------
MOUSE_CLICK proc
    push ax
    push bx
    push dx
    push si
mc_wait_up:
    mov ax, 3
    int 33h             ; BX = buttons
    test bl, 1          ; is the left button down?
    jz  mc_ready        ; no, it is up: wait for a new press
    call TIMER_TICK     ; CF = 1 time is over
    jc  mc_done
    jmp mc_wait_up
mc_timer:
    call TIMER_TICK
    jc  mc_done
mc_ready:
    mov si, 20          ; SI = mouse checks before the next timer check
mc_wait_down:
    mov ax, 3
    int 33h             ; CX = x, DX = y, BX = buttons
    test bl, 1
    jnz mc_pressed
    dec si
    jnz mc_wait_down
    jmp mc_timer
mc_pressed:
    call TO_CELL        ; CL = column, CH = row
    clc                 ; CF = 0 real click
mc_done:
    pop si              ; POP does not change CF
    pop dx
    pop bx
    pop ax
    ret
MOUSE_CLICK endp

; ------------------------------------------------------------
; IN_BOX : is the click inside this box?
;   IN  : CL = column, CH = row
;         SI = address of 4 bytes: left, top, right, bottom
;   OUT : CF = 1 inside, CF = 0 outside
;   USES: only compares, no register changes
; ------------------------------------------------------------
IN_BOX proc
    cmp ch, [si+3]      ; [SI+3] = bottom row
    ja  ib_out          ; rows first: most buttons fail here at once
    cmp ch, [si+1]      ; [SI+1] = top row
    jb  ib_out
    cmp cl, [si]        ; [SI]   = left column
    jb  ib_out
    cmp cl, [si+2]      ; [SI+2] = right column
    ja  ib_out
    stc                 ; passed all four tests
    ret
ib_out:
    clc
    ret
IN_BOX endp

; ============================================================
;  timer.inc  -  Ifreet  (I3 countdown)
;  The PC counts about 18.2 ticks every second.
;  seconds = ticks / 18.2 = ticks * 10 / 182
; ============================================================
starttick DW 0          ; tick number when the game started

; ------------------------------------------------------------
; TIMER_START : begin the 300 second countdown
;   IN  : nothing      OUT : nothing
;   USES: AH = 00h read ticks, CX:DX = ticks (we keep DX)
; ------------------------------------------------------------
TIMER_START proc
    push ax
    push cx
    push dx
    mov ah, 00h
    int 1Ah             ; CX:DX = ticks since midnight
    mov starttick, dx
    mov timeleft, 300
    pop dx
    pop cx
    pop ax
    ret
TIMER_START endp

; ------------------------------------------------------------
; TIMER_TICK : update timeleft. MOUSE_CLICK calls it all the time.
;   IN  : nothing
;   OUT : CF = 1 time is over, CF = 0 still time
;   USES: DX = ticks now
;         AX = ticks passed, then seconds passed
;         BX = 10, then 182, then seconds left
;         DX:AX = 32-bit answer of MUL, used by DIV
;   shortcut: a game that runs across midnight shows a wrong
;   time, because the tick count restarts. Play before 23:55.
; ------------------------------------------------------------
TIMER_TICK proc
    push ax
    push bx
    push cx
    push dx

    mov ah, 00h
    int 1Ah             ; DX = ticks now (low part)
    mov ax, dx
    sub ax, starttick   ; AX = ticks passed
    mov bx, 10
    mul bx              ; DX:AX = ticks * 10
    mov bx, 182
    div bx              ; AX = seconds passed

    cmp ax, 300
    jae tt_over
    mov bx, 300
    sub bx, ax          ; BX = seconds left
    cmp bx, timeleft
    je  tt_same         ; same second, nothing to draw
    mov timeleft, bx
    call HIDE_MOUSE
    call SHOW_TIME      ; Eshika: writes timeleft in the bar
    call SHOW_MOUSE
tt_same:
    clc                 ; CF = 0 still time
    jmp tt_done
tt_over:
    mov timeleft, 0     ; END_SCREEN shows Trapped Forever for 0
    stc                 ; CF = 1 time is over
tt_done:
    pop dx
    pop cx
    pop bx
    pop ax
    ret
TIMER_TICK endp

; ============================================================
;  score.inc  -  Ifreet  (I4 score)
;  USE_HINT is in room2.inc and ROOM_SOLVED is in screen.inc.
; ============================================================

; ------------------------------------------------------------
; ADD_SCORE : add or take away points, never below 0
;   IN  : AX = points (100, or -10, or -20)
;   OUT : score (variable)
;   USES: AX = new score
; ------------------------------------------------------------
ADD_SCORE PROC
    push ax
    add ax, score         ; AX = old score + points
    cmp ax, 0
    jge as_save           ; JGE is a signed compare, so -10 works
    mov ax, 0             ; below 0 becomes 0
as_save:
    mov score, ax
    pop ax
    ret
ADD_SCORE ENDP

; ------------------------------------------------------------
; WRONG_ANSWER : take 10 points and show a red message
;   IN  : SI = address of the message
;   OUT : nothing
;   USES: AX = -10 for ADD_SCORE, BL = colour for SHOW_MSG
; ------------------------------------------------------------
WRONG_ANSWER PROC
    push ax
    push bx
    mov ax, -10
    call ADD_SCORE
    mov bl, CLR_BAD
    call SHOW_MSG         ; Eshika: message on row 24, new score in the bar
    pop bx
    pop ax
    ret
WRONG_ANSWER ENDP

; ============================================================
;  room1.inc  -  Ifreet  (I5 Room 1: The Forgotten Clock)
;  start time + minutes = new time. The answer is calculated.
; ============================================================

; ------------------------------------------------------------
; ROOM1 : play the room
;   IN  : setno (variable)
;   OUT : DL = 0 solved, DL = 2 EXIT was clicked
;         carry = 1 time ran out
;         clue1 = last digit of the minutes
; ------------------------------------------------------------
ROOM1 PROC
    push ax
    push bx
    push cx
    push si
    push di
    push dx
    mov room, 1
    mov hintused, 0

; --- part 1: calculate the answer ---
;   BX = puzzle set, picks one value from each list
;   AX = total minutes, then the answer
;   CL = number to multiply or divide by (60, 100, 10)
;   DX = minutes to add
    mov bl, setno
    mov bh, 0             ; BX = 0, 1 or 2
    mov al, r1_hour[bx]   ; AL = start hour
    mov cl, 60
    mul cl                ; AX = AL * CL = the hour in minutes
    mov dl, r1_min[bx]
    mov dh, 0             ; DX = start minutes
    add ax, dx
    mov dl, r1_add[bx]    ; DX = minutes to add
    add ax, dx            ; AX = total minutes

    mov cl, 60
    div cl                ; AL = hour, AH = minutes
    cmp al, 12
    jbe r1_hour_ok
    sub al, 12            ; 13 becomes 1
r1_hour_ok:
    mov dl, ah            ; DX = minutes (keep them, MUL changes AH)
    mov cl, 100
    mul cl                ; AX = hour * 100
    add ax, dx            ; AX = hour * 100 + minutes
    mov r1_answer, ax

    mov ax, dx            ; AX = minutes
    mov cl, 10
    div cl                ; AL = first digit, AH = last digit
    mov clue1, ah

; --- part 2: put the numbers into the text ---
;   AL = number, DI = where its two digits go
    mov al, r1_hour[bx]
    mov di, offset r1_text
    call TWO_DIGITS
    mov al, r1_min[bx]
    mov di, offset r1_text + 3
    call TWO_DIGITS
    mov al, r1_add[bx]
    mov di, offset r1_text + 10
    call TWO_DIGITS

; --- part 3: draw the room ---
;   DI = page of three lines, SI = box or text, BL = colour, DH = row
    call HIDE_MOUSE
    mov di, offset r1_page
    call ROOM_TOP
    mov si, offset r1_panel
    mov bl, CLR_LINE
    call DRAW_FRAME
    mov si, offset r1_text
    mov dh, 6
    mov bl, CLR_TITLE
    call PRINT_CENTER
    call SHOW_MOUSE

; --- part 4: ask until it is right ---
r1_loop:
    mov cl, 4             ; CL = four digits allowed
    call KEYPAD           ; AX = number, DL = button, carry = time out
    jc r1_timeout
    cmp dl, 1
    je r1_ask             ; DL = 1 HINT
    cmp dl, 2
    je r1_leave           ; DL = 2 EXIT
    cmp ax, r1_answer     ; DL = 0 ENTER
    je r1_right
    mov si, offset r1_wrong
    call WRONG_ANSWER
    jmp r1_loop
r1_ask:
    mov si, offset r1_hint ; SI = hint text
    call USE_HINT
    jmp r1_loop

r1_right:
    mov ax, 100           ; AX = points
    call ADD_SCORE
    mov al, clue1         ; AL = clue digit to show
    call ROOM_SOLVED      ; carry = 1 time ran out
    jc r1_timeout
    pop dx
    mov dl, 0
    clc
    jmp r1_end
r1_leave:
    pop dx
    mov dl, 2
    clc
    jmp r1_end
r1_timeout:
    pop dx
    mov dl, 2
    stc
r1_end:
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret
ROOM1 ENDP

; ------------------------------------------------------------
; TWO_DIGITS : write a number as two letters, 8 becomes '08'
;   IN  : AL = number 0 to 99, DI = address to write to
;   OUT : two letters at [DI]
;   USES: AH = 0, CL = 10, then AL = first digit, AH = last digit
; ------------------------------------------------------------
TWO_DIGITS PROC
    push ax
    push cx
    mov ah, 0
    mov cl, 10
    div cl                ; AL = first digit, AH = last digit
    add al, '0'           ; 5 becomes '5'
    add ah, '0'
    mov [di], al
    mov [di+1], ah
    pop cx
    pop ax
    ret
TWO_DIGITS ENDP

;            set A  B   C
r1_hour   DB 10, 8, 11    ; start hour
r1_min    DB 45, 50, 50   ; start minutes
r1_add    DB 50, 77, 98   ; minutes to add
r1_answer DW 0            ; 11:35 is kept as 1135

r1_1  DB 'THE FORGOTTEN CLOCK', 0
r1_2  DB 'An old clock stopped long ago. Move it forward to open the door.', 0
r1_3  DB 'What time will it show? Click four digits: for 01:05 click 0 1 0 5.', 0
r1_z  DB 0
r1_page DW offset r1_1
        DW offset r1_2
        DW offset r1_3
        DW offset r1_z
        DW 0
r1_panel DB 20, 5, 59, 7
r1_text  DB '00:00  +  00 minutes  =  ? ? : ? ?', 0
r1_hint  DB 'Hint: 60 minutes make 1 hour. After 12 comes 1.', 0
r1_wrong DB 'The clock does not move. -10 points. Try again.', 0

; ============================================================
; room2.inc  -  Eshika  (E4 Room 2: Broken Timeline)
; ============================================================

; ROOM2: play the room.
; out: DL = 0 if solved, 2 if EXIT was clicked
;      carry flag = 1 if time ran out
ROOM2 PROC
    push ax
    push bx
    push cx
    push si
    push di
    push dx
    mov room, 2
    mov hintused, 0       ; one hint for each room
    call HIDE_MOUSE
    mov di, offset r2_page
    call ROOM_TOP
    mov si, offset r2_panel
    mov bl, CLR_LINE
    call DRAW_FRAME
    mov bl, setno         ; BX = setno * 2, for the word tables
    mov bh, 0
    shl bx, 1
    mov si, r2_lines[bx]
    mov ax, r2_answers[bx]
    mov r2_answer, ax
    mov ax, r2_hints[bx]
    mov r2_hint, ax
    mov dh, 6
    mov bl, CLR_TITLE
    call PRINT_CENTER     ; the sequence
    call SHOW_MOUSE
r2_loop:
    mov cl, 3             ; up to three digits, so the length gives no clue
    call KEYPAD
    jc r2_timeout
    cmp dl, 1
    je r2_ask
    cmp dl, 2
    je r2_leave
    cmp ax, r2_answer
    je r2_right

    mov ax, -10           ; wrong answer
    call ADD_SCORE
    mov si, offset r2_wrong
    mov bl, CLR_BAD
    call SHOW_MSG
    jmp r2_loop

r2_ask:
    mov si, r2_hint
    call USE_HINT
    jmp r2_loop

r2_right:
    mov bl, 10            ; clue = last digit = remainder of answer / 10
    div bl                ; AH = remainder
    mov clue2, ah
    mov ax, 100
    call ADD_SCORE
    mov al, clue2
    call ROOM_SOLVED
    jc r2_timeout
    pop dx
    mov dl, 0
    clc
    jmp r2_end
r2_leave:
    pop dx
    mov dl, 2
    clc
    jmp r2_end
r2_timeout:
    pop dx
    mov dl, 2
    stc
r2_end:
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret
ROOM2 ENDP

; USE_HINT: show a hint and take 20 points, but only once in a room.
; in: SI = hint text
USE_HINT PROC
    push ax
    push bx
    push si
    mov bl, CLR_HINT
    cmp hintused, 0
    je hint_ok
    mov si, offset txt_nohint
    jmp hint_show
hint_ok:
    mov hintused, 1
    mov ax, -20
    call ADD_SCORE
hint_show:
    call SHOW_MSG
    pop si
    pop bx
    pop ax
    ret
USE_HINT ENDP
txt_nohint DB 'You already used the hint for this room.', 0

r2_1  DB 'THE BROKEN TIMELINE', 0
r2_2  DB 'The years on the wall are out of order, and one of them is missing.', 0
r2_3  DB 'Find the missing number to repair the timeline.', 0
r2_z  DB 0
r2_page DW offset r2_1
        DW offset r2_2
        DW offset r2_3
        DW offset r2_z
        DW 0
r2_panel DB 20, 5, 59, 7

; the three puzzle sets (setno = 0, 1, 2)
r2_answers DW 40, 13, 54
r2_lines   DW offset r2_line_a
           DW offset r2_line_b
           DW offset r2_line_c
r2_hints   DW offset r2_hint_a
           DW offset r2_hint_b
           DW offset r2_hint_c
r2_line_a  DB '5    10    20    ?    80', 0
r2_line_b  DB '2    3    5    8    ?    21', 0
r2_line_c  DB '2    6    18    ?    162', 0
r2_hint_a  DB 'Hint: how do you get from 5 to 10, and from 10 to 20?', 0
r2_hint_b  DB 'Hint: look at two neighbours together, then at the next number.', 0
r2_hint_c  DB 'Hint: every number is the one before it, multiplied. By what?', 0
r2_wrong   DB 'That does not fit the timeline. -10 points. Try again.', 0

r2_answer DW 0            ; answer of the set in play
r2_hint   DW 0            ; hint of the set in play

; ============================================================
; room3.inc  -  Eshika  (E5 Room 3: Word Chain)
; ============================================================

; ROOM3: play the room.
; out: DL = 0 if solved, 2 if EXIT was clicked
;      carry flag = 1 if time ran out
ROOM3 PROC
    push ax
    push bx
    push cx
    push si
    push di
    push dx
    mov room, 3
    mov hintused, 0
    mov bl, setno
    mov bh, 0
    shl bx, 1
    mov ax, r3_sets[bx]   ; address of the seven words of this set
    mov r3_words, ax
    call R3_RESET
    call HIDE_MOUSE
    mov di, offset r3_page
    call ROOM_TOP
    mov si, offset r3_panel
    mov bl, CLR_LINE
    call DRAW_FRAME
    mov si, offset r3_hint
    mov bl, CLR_HINT
    call DRAW_BUTTON
    mov si, offset r3_clear
    mov bl, CLR_BTN
    call DRAW_BUTTON
    mov si, offset r3_exit
    mov bl, CLR_BAD
    call DRAW_BUTTON
    call R3_DRAW
    call SHOW_MOUSE
r3_loop:
    call MOUSE_CLICK      ; Ifreet: CL = column, CH = row, carry = time out
    jnc r3_in_time
    jmp r3_timeout        ; a JC cannot jump this far (127 bytes at most)
r3_in_time:
    mov di, offset r3_list
    call FIND_BUTTON      ; 0 to 5 = word tiles, 6 hint, 7 clear, 8 exit
    cmp al, 5
    jbe r3_tile
    cmp al, 6
    je r3_ask
    cmp al, 7
    je r3_restart
    cmp al, 8
    jne r3_loop           ; clicked on empty space
    jmp r3_leave

r3_tile:
    mov cl, al            ; keep the tile number in CX
    mov ch, 0
    call R3_PICK          ; AL = 0 good, 1 wrong word, 2 already used
    cmp al, 1
    je r3_bad
    cmp al, 2
    je r3_again
    call HIDE_MOUSE
    call R3_SHOW_TILE     ; only this tile and the chain have changed
    call R3_ADD_WORD
    call SHOW_MOUSE
    cmp r3_count, 4
    je r3_right
    mov si, offset box_msg ; wipe an old message
    mov bl, CLR_BACK
    call DRAW_BOX
    jmp r3_loop
r3_bad:
    mov ax, -10
    call ADD_SCORE
    mov si, offset r3_wrong
    mov bl, CLR_BAD
    call SHOW_MSG
    jmp r3_loop
r3_again:
    mov si, offset r3_used_msg
    mov bl, CLR_HINT
    call SHOW_MSG
    jmp r3_loop

r3_ask:
    call R3_LAST          ; AL = last letter of the chain
    mov r3_hint_letter, al
    mov si, offset r3_hint_msg
    call USE_HINT
    jmp r3_loop

r3_restart:
    call R3_RESET
    call HIDE_MOUSE
    call R3_DRAW
    call SHOW_MOUSE
    mov si, offset r3_cleared
    mov bl, CLR_BACK
    call SHOW_MSG
    jmp r3_loop

r3_right:
    mov si, r3_chain[8]   ; the fifth word of the chain
    call STR_LEN          ; clue = number of letters in it
    mov clue3, al
    mov ax, 100
    call ADD_SCORE
    mov al, clue3
    call ROOM_SOLVED
    jc r3_timeout
    pop dx
    mov dl, 0
    clc
    jmp r3_end
r3_leave:
    pop dx
    mov dl, 2
    clc
    jmp r3_end
r3_timeout:
    pop dx
    mov dl, 2
    stc
r3_end:
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret
ROOM3 ENDP

; R3_RESET: empty the chain (only the first word stays) and free all tiles.
R3_RESET PROC
    push ax
    push bx
    mov r3_count, 0
    mov bx, r3_words
    mov ax, [bx]          ; the first word of the set
    mov r3_chain[0], ax
    mov bx, 0
r3_free:
    mov r3_used[bx], 0
    inc bx
    cmp bx, 6
    jb r3_free
    pop bx
    pop ax
    ret
R3_RESET ENDP

; R3_LAST: last letter of the last word in the chain.   out: AL = letter
R3_LAST PROC
    push bx
    push si
    mov bl, r3_count
    mov bh, 0
    shl bx, 1
    mov si, r3_chain[bx]  ; address of the last word
r3_seek:
    inc si
    cmp byte ptr [si], 0
    jne r3_seek
    mov al, [si-1]        ; the letter just before the 0
    pop si
    pop bx
    ret
R3_LAST ENDP

; R3_PICK: try to add a tile to the chain.
; in:  AL = tile number (0 to 5)
; out: AL = 0 added, 1 wrong word, 2 already used
R3_PICK PROC
    push bx
    push cx
    push si
    mov bl, al
    mov bh, 0
    cmp r3_used[bx], 1
    je r3_pick_used
    mov cx, bx            ; keep the tile number
    shl bx, 1
    add bx, 2             ; skip the first word of the set
    add bx, r3_words
    mov si, [bx]          ; SI = the clicked word
    call R3_LAST          ; AL = last letter of the previous word
    cmp al, [si]          ; same as the first letter of this word?
    jne r3_pick_wrong
    mov bx, cx
    mov r3_used[bx], 1
    inc r3_count
    mov bl, r3_count
    mov bh, 0
    shl bx, 1
    mov r3_chain[bx], si  ; add the word to the chain
    mov al, 0
    jmp r3_pick_end
r3_pick_wrong:
    mov al, 1
    jmp r3_pick_end
r3_pick_used:
    mov al, 2
r3_pick_end:
    pop si
    pop cx
    pop bx
    ret
R3_PICK ENDP

; R3_DRAW: draw the chain and the six tiles.
R3_DRAW PROC
    push cx
    call R3_SHOW_CHAIN
    mov cx, 0             ; CX = tile number, 0 to 5
r3_each_tile:
    call R3_SHOW_TILE
    inc cx
    cmp cx, 6
    jb r3_each_tile
    pop cx
    ret
R3_DRAW ENDP

; R3_SHOW_TILE: draw one tile, green if it is used.   in: CX = tile number
R3_SHOW_TILE PROC
    push ax
    push bx
    push si
    push di
    mov bx, cx
    mov al, r3_used[bx]
    shl bx, 1
    mov si, r3_list[bx]   ; the box of the tile
    add bx, 2
    add bx, r3_words
    mov di, [bx]          ; the word of the tile
    mov bl, CLR_BTN
    cmp al, 0
    je r3_paint
    mov bl, CLR_GOOD
r3_paint:
    call DRAW_LABEL
    pop di
    pop si
    pop bx
    pop ax
    ret
R3_SHOW_TILE ENDP

; R3_SHOW_CHAIN: draw an empty chain: the first word and four blanks.
R3_SHOW_CHAIN PROC
    push bx
    push si
    mov si, offset r3_inside
    mov bl, CLR_BACK
    call DRAW_BOX         ; wipe the old chain
    mov r3_col, 16
    mov si, r3_chain[0]
    call R3_PUT_WORD
    pop si
    pop bx
    ret
R3_SHOW_CHAIN ENDP

; R3_ADD_WORD: draw only the newest word of the chain. Faster than
; drawing the whole chain again.
R3_ADD_WORD PROC
    push bx
    push dx
    push si
    mov dh, 7
    mov dl, r3_col
    mov si, offset r3_arrow
    mov bl, CLR_INFO
    call PRINT_AT
    add r3_col, 3
    mov bl, r3_count
    mov bh, 0
    shl bx, 1
    mov si, r3_chain[bx]
    call R3_PUT_WORD
    pop si
    pop dx
    pop bx
    ret
R3_ADD_WORD ENDP

; R3_PUT_WORD: print a word at column r3_col, then the blanks that are left.
; in: SI = word
R3_PUT_WORD PROC
    push ax
    push bx
    push cx
    push dx
    push si
    mov dh, 7
    mov dl, r3_col
    mov bl, CLR_TITLE
    call STR_LEN
    mov cx, ax
    call PRINT_LEN
    add dl, cl            ; move past the word
    mov r3_col, dl
    mov al, 7             ; one text holds all the blanks. Each ' > ____'
    mul r3_count          ; is 7 letters, so skip 7 for each word found
    mov cx, 30            ; 28 letters and 2 spaces that wipe old blanks
    sub cx, ax
    mov si, offset r3_blanks
    add si, ax
    mov bl, CLR_BACK
    call PRINT_LEN
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
R3_PUT_WORD ENDP
r3_col DB 16              ; column where the chain ends

r3_1  DB 'THE WORD CHAIN', 0
r3_2  DB 'Words from different timelines are scattered here. Click them in order.', 0
r3_3  DB 'The last letter of a word is the first letter of the next. Two are traps!', 0
r3_z  DB 0
r3_page DW offset r3_1
        DW offset r3_2
        DW offset r3_3
        DW offset r3_z
        DW 0
r3_panel  DB 12, 6, 67, 8
r3_inside DB 14, 7, 65, 7
r3_arrow  DB ' > ', 0
r3_blanks DB ' > ____ > ____ > ____ > ____  '

r3_wrong    DB 'That word does not connect. -10 points. Try again.', 0
r3_used_msg DB 'That word is already in the chain.', 0
r3_cleared  DB 'The chain is empty again.', 0
r3_hint_msg DB 'Hint: the next word starts with the letter '
r3_hint_letter DB 'X', 0

; the six tiles (their words come from the set) and the three buttons
r3_t0    DB 10, 10, 27, 12
r3_t1    DB 31, 10, 48, 12
r3_t2    DB 52, 10, 69, 12
r3_t3    DB 10, 14, 27, 16
r3_t4    DB 31, 14, 48, 16
r3_t5    DB 52, 14, 69, 16
r3_hint  DB 10, 20, 25, 22, 'HINT -20', 0
r3_clear DB 32, 20, 47, 22, 'CLEAR', 0
r3_exit  DB 54, 20, 69, 22, 'EXIT', 0
r3_list  DW offset r3_t0
         DW offset r3_t1
         DW offset r3_t2
         DW offset r3_t3
         DW offset r3_t4
         DW offset r3_t5
         DW offset r3_hint
         DW offset r3_clear
         DW offset r3_exit
         DW 0

; the three puzzle sets: the first word, then the six tiles, mixed
r3_sets  DW offset r3_set_a
         DW offset r3_set_b
         DW offset r3_set_c
r3_set_a DW offset w_clock
         DW offset w_reset
         DW offset w_moon
         DW offset w_year
         DW offset w_lamp
         DW offset w_time
         DW offset w_key
r3_set_b DW offset w_past
         DW offset w_round
         DW offset w_clock
         DW offset w_today
         DW offset w_dream
         DW offset w_hour
         DW offset w_year
r3_set_c DW offset w_hour
         DW offset w_key
         DW offset w_dawn
         DW offset w_yesterday
         DW offset w_relic
         DW offset w_moon
         DW offset w_clock

w_clock     DB 'CLOCK', 0
w_key       DB 'KEY', 0
w_year      DB 'YEAR', 0
w_reset     DB 'RESET', 0
w_time      DB 'TIME', 0
w_moon      DB 'MOON', 0
w_lamp      DB 'LAMP', 0
w_past      DB 'PAST', 0
w_today     DB 'TODAY', 0
w_round     DB 'ROUND', 0
w_dream     DB 'DREAM', 0
w_hour      DB 'HOUR', 0
w_relic     DB 'RELIC', 0
w_yesterday DB 'YESTERDAY', 0
w_dawn      DB 'DAWN', 0

r3_words DW 0             ; address of the set in play
r3_count DB 0             ; words added so far, 0 to 4
r3_used  DB 6 DUP(0)      ; 1 = this tile is in the chain
r3_chain DW 5 DUP(0)      ; addresses of the words in the chain

; ============================================================
;  room4.inc  -  Ifreet  (I6 Room 4: The Last Loop)
;  code = clue3, clue1, clue2 as one 3-digit number
; ============================================================

; ------------------------------------------------------------
; ROOM4 : play the room
;   IN  : clue1, clue2, clue3 (variables)
;   OUT : DL = 0 escaped, DL = 2 EXIT was clicked
;         carry = 1 time ran out
; ------------------------------------------------------------
ROOM4 PROC
    push ax
    push bx
    push cx
    push si
    push di
    push dx
    mov room, 4
    mov hintused, 0

; --- part 1: build the code ---
;   AL = clue digit, CL = 100 or 10, AX = answer of MUL
;   DX = the code, growing step by step
    mov al, clue3
    mov cl, 100
    mul cl                ; AX = clue3 * 100
    mov dx, ax            ; DX = code so far
    mov al, clue1
    mov cl, 10
    mul cl                ; AX = clue1 * 10
    add dx, ax
    mov al, clue2
    mov ah, 0             ; AX = clue2
    add dx, ax            ; DX = full code
    mov r4_answer, dx

; --- part 2: draw the room ---
;   DI = page of three lines, SI = box or text, BL = colour, DH = row
    call HIDE_MOUSE
    mov di, offset r4_page
    call ROOM_TOP
    mov si, offset r4_panel
    mov bl, CLR_LINE
    call DRAW_FRAME
    mov si, offset r4_text
    mov dh, 6
    mov bl, CLR_TITLE
    call PRINT_CENTER
    call SHOW_MOUSE

; --- part 3: ask until it is right ---
r4_loop:
    mov cl, 3             ; CL = three digits allowed
    call KEYPAD           ; AX = number, DL = button, carry = time out
    jc r4_timeout
    cmp dl, 1
    je r4_ask
    cmp dl, 2
    je r4_leave
    cmp ax, r4_answer
    je r4_right
    mov si, offset r4_wrong
    call WRONG_ANSWER
    jmp r4_loop
r4_ask:
    mov si, offset r4_hint
    call USE_HINT
    jmp r4_loop

r4_right:
    mov ax, 100           ; no clue here, only the points
    call ADD_SCORE
    pop dx
    mov dl, 0
    clc
    jmp r4_end
r4_leave:
    pop dx
    mov dl, 2
    clc
    jmp r4_end
r4_timeout:
    pop dx
    mov dl, 2
    stc
r4_end:
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret
ROOM4 ENDP

r4_answer DW 0            ; the correct code

r4_1  DB 'THE LAST LOOP', 0
r4_2  DB 'The last door has a three-digit lock. You already have every digit.', 0
r4_3  DB 'Enter your clues in this order:', 0
r4_z  DB 0
r4_page DW offset r4_1
        DW offset r4_2
        DW offset r4_3
        DW offset r4_z
        DW 0
r4_panel DB 20, 5, 59, 7
r4_text  DB 'ROOM 3   >   ROOM 1   >   ROOM 2', 0
r4_hint  DB 'Hint: first the word chain, then the clock, then the timeline.', 0
r4_wrong DB 'The lock stays shut. -10 points. Try again.', 0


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
