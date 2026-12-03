# CPE 2300 - RISC-V PWM LED Light Show
# Ripes RV32IM, LED Matrix: width 8, height 1
# SW1 SW0: 00 breathing, 01 chasing, 10 rainbow, 11 rainbow chase
# SW2: 0 = average brightness display; 1 = raw PWM on/off display
# Ripes LED Matrix 1 in the team's setup: 0xF0000000

.data
.align 2
rainbow_table:
    .word 0x00FF0000, 0x00FF8000, 0x00FFFF00, 0x0000FF00
    .word 0x0000FFFF, 0x000000FF, 0x008000FF, 0x00FF0080

.text
.globl main
main:
    li   s0, 0xF0000000       # LED_MATRIX_1_BASE (verify in I/O exports)
    li   s1, SWITCHES_0_BASE # Switches 0 register
    li   s2, 0               # PWM phase: 0..15
    li   s3, 0               # Animation position: 0..15
    li   s4, 1               # Animation direction: +1 or -1

main_loop:
    lw   s5, 0(s1)           # Read input switches
    andi s6, s5, 4           # SW2: binary PWM or visual brightness
    andi s5, s5, 3           # SW1:SW0 selects animation 0..3

    jal  ra, draw_leds

    li   t0, 3000            # Simulation speed adjustment
wait_loop:
    addi t0, t0, -1
    bnez t0, wait_loop

    addi s2, s2, 1
    andi s2, s2, 15          # Wrap phase at 16
    bnez s2, main_loop       # Move animation after one PWM period

    li   t0, 15
    beq  s3, t0, turn_back
    beqz s3, turn_forward
step_animation:
    add  s3, s3, s4
    j    main_loop
turn_back:
    li   s4, -1
    j    step_animation
turn_forward:
    li   s4, 1
    j    step_animation

# One pass over all 8 LEDs. s0=display, s2=phase, s3=frame.
draw_leds:
    li   t0, 0               # LED index
    mv   t5, s0             # LED output pointer
    li   t6, 8               # Number of LEDs
led_loop:
    li   t1, 15              # LED duty 0..15
    li   t2, 0x00FF4040     # RGB default: red

    beqz s5, effect_breath
    li   t3, 1
    beq  s5, t3, effect_chase
    li   t3, 2
    beq  s5, t3, effect_rainbow
    j    effect_rainbow_chase

effect_breath:
    mv   t1, s3             # All LEDs fade together
    j    display_led

effect_chase:
    li   t2, 0x0000FFFF     # Cyan chase
    j    chase_duty

effect_rainbow:
    j    rainbow_color      # Duty remains 15

effect_rainbow_chase:
    # Rainbow color plus the chasing brightness pattern
    j    rainbow_chase_color

rainbow_color:
    add  t3, t0, s3
    andi t3, t3, 7
    slli t3, t3, 2
    la   t4, rainbow_table
    add  t4, t4, t3
    lw   t2, 0(t4)
    j    display_led

rainbow_chase_color:
    add  t3, t0, s3
    andi t3, t3, 7
    slli t3, t3, 2
    la   t4, rainbow_table
    add  t4, t4, t3
    lw   t2, 0(t4)
    j    chase_duty

chase_duty:
    srli t3, s3, 1           # Moving head position: 0..7
    sub  t4, t3, t0
    bge  t4, zero, distance_ready
    sub  t4, zero, t4       # Absolute distance from head
distance_ready:
    beqz t4, head_brightness
    li   t3, 1
    beq  t4, t3, near_brightness
    li   t3, 2
    beq  t4, t3, far_brightness
    li   t1, 0
    j    display_led
head_brightness:
    li   t1, 15
    j    display_led
near_brightness:
    li   t1, 8
    j    display_led
far_brightness:
    li   t1, 3

display_led:
    # SW2 = 1: on/off PWM (each LED full RGB or off)
    beqz s6, average_brightness
    bge  s2, t1, led_off
    mv   a3, t2
    j    write_led
led_off:
    li   a3, 0
    j    write_led

average_brightness:
    # RGB channel scaling: channel * duty / 16
    srli a0, t2, 16
    andi a0, a0, 255
    mul  a0, a0, t1
    srli a0, a0, 4
    slli a0, a0, 16

    srli a1, t2, 8
    andi a1, a1, 255
    mul  a1, a1, t1
    srli a1, a1, 4
    slli a1, a1, 8

    andi a2, t2, 255
    mul  a2, a2, t1
    srli a2, a2, 4

    or   a3, a0, a1
    or   a3, a3, a2

write_led:
    sw   a3, 0(t5)
    addi t5, t5, 4
    addi t0, t0, 1
    blt  t0, t6, led_loop
    ret
