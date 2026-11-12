# CPE 2300 - Software PWM LED Dimmer
# Week 2 - polling PWM with optional perceived-brightness display
# Ripes: RV32I, I/O -> LED Matrix, Width=8, Height=1
# display_mode: 1 = stable average-brightness visualization (default)
#               0 = actual on/off PWM samples (may appear to flicker)
# Note: this is polling PWM, not a timer-interrupt implementation.

.data
duty:         .byte 0, 2, 4, 6, 8, 10, 12, 15
              .align 2
display_mode: .word 1
pwm_phase:    .word 0
led_pattern:  .word 0

.text
.globl main
main:
    la   s0, duty
    li   s1, LED_MATRIX_0_BASE
    la   s3, pwm_phase
    la   s4, led_pattern
    la   s5, display_mode
    li   s2, 0                    # PWM phase 0..15

    lw   t0, 0(s5)
    beqz t0, main_loop
    jal  ra, show_brightness      # Draw average brightness once

main_loop:
    jal  ra, pwm_tick            # Always calculate actual PWM pattern

    lw   t0, 0(s5)
    bnez t0, pause_tick          # Preserve stable intensity display
    jal  ra, show_pwm            # Show real on/off phase if mode=0

pause_tick:
    li   t6, 150                 # Adjust for simulated tick speed
wait_loop:
    addi t6, t6, -1
    bnez t6, wait_loop
    j    main_loop

# Calculate the 8-bit PWM pattern from duty[i] > phase.
# led_pattern retains the current PWM sample for inspection.
pwm_tick:
    li   t0, 0                   # LED index
    li   t1, 0                   # Output bit pattern
    li   t2, 1                   # Current LED mask
    mv   t3, s0                  # Duty pointer
pwm_led_loop:
    lbu  t4, 0(t3)
    bge  s2, t4, pwm_skip
    or   t1, t1, t2
pwm_skip:
    addi t3, t3, 1
    slli t2, t2, 1
    addi t0, t0, 1
    li   t5, 8
    blt  t0, t5, pwm_led_loop

    sw   t1, 0(s4)
    sw   s2, 0(s3)
    addi s2, s2, 1
    andi s2, s2, 15
    ret

# Stable visualization: translate duty 0..15 into red 0..239.
# Uses red = floor(duty * 255 / 16) without multiplication.
show_brightness:
    mv   t0, s0                  # Duty pointer
    mv   t1, s1                  # LED pixel pointer
    li   t2, 8
brightness_loop:
    lbu  t3, 0(t0)               # duty
    slli t4, t3, 8               # duty * 256
    sub  t4, t4, t3              # duty * 255
    srli t4, t4, 4               # / 16 -> red 0..239
    slli t4, t4, 16              # RGB 0x00RR0000
    sw   t4, 0(t1)
    addi t0, t0, 1
    addi t1, t1, 4
    addi t2, t2, -1
    bnez t2, brightness_loop
    ret

# Actual PWM visualization: on LEDs are full red; off LEDs black.
# This is raw switching, not a stable brightness preview.
show_pwm:
    lw   t0, 0(s4)               # Sampled 8-bit pattern
    mv   t1, s1                  # LED pixel pointer
    li   t2, 8
    li   t3, 0x00FF0000
show_pwm_loop:
    andi t4, t0, 1
    beqz t4, pwm_pixel_off
    sw   t3, 0(t1)
    j    pwm_pixel_next
pwm_pixel_off:
    sw   zero, 0(t1)
pwm_pixel_next:
    srli t0, t0, 1
    addi t1, t1, 4
    addi t2, t2, -1
    bnez t2, show_pwm_loop
    ret
