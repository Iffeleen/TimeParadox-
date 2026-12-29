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
